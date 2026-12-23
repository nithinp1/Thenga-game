//! Transport only. A single Godot room owns one runtime and one Iroh endpoint.
//! Nothing listens for connections until the user chooses to host online.
use crate::code::Invite;
use anyhow::{Context, Result, ensure};
use bytes::Bytes;
use iroh::{
    Endpoint, RelayMode,
    endpoint::{Connection, RecvStream, SendStream, presets},
};
use std::{collections::HashMap, sync::mpsc::{SyncSender, TrySendError}, time::Duration};
use subtle::ConstantTimeEq;
use tokio::{
    sync::mpsc,
    task::JoinSet,
    time::{MissedTickBehavior, interval, sleep, timeout},
};

const ALPN: &[u8] = b"thenga/private-crew/1";
const MAX_PACKET: usize = 8192;
const OPEN: Duration = Duration::from_secs(16);
const AUTH: Duration = Duration::from_secs(7);
const REACH: Duration = Duration::from_secs(20);
type Events = SyncSender<Event>;
type Frames = mpsc::Receiver<(u8, Vec<u8>)>;
const OUTBOX: usize = 96;
const LIVE_BACKLOG: usize = 12;

pub enum Command {
    Send(i64, u8, Vec<u8>),
    Kick(i64),
}

pub enum Event {
    Ready(String, String),
    Connected(i64),
    Data(i64, u8, Vec<u8>),
    Left(i64),
    Status(&'static str),
    Failed(&'static str),
}

// The main thread builds a new 3D yard between jobs. Its event queue can
// briefly fill. Hold reliable frames in order while Godot catches up.
async fn deliver(out: &Events, mut event: Event) -> Result<()> {
    loop {
        match out.try_send(event) {
            Ok(()) => return Ok(()),
            Err(TrySendError::Full(pending)) => {
                event = pending;
                sleep(Duration::from_millis(4)).await;
            }
            Err(TrySendError::Disconnected(_)) => anyhow::bail!("Room closed"),
        }
    }
}

// Drop stale movement or voice before it crowds out a reliable level
// change. Only reliable data can wait for space on the sending side.
async fn enqueue(tx: &mpsc::Sender<(u8, Vec<u8>)>, lane: u8, data: Vec<u8>) {
    if lane == 0 {
        let _ = tx.send((lane, data)).await;
    } else if tx.capacity() > OUTBOX - LIVE_BACKLOG {
        let _ = tx.try_send((lane, data));
    }
}

async fn authenticate(
    conn: &Connection,
    server: bool,
    pass: [u8; 32],
) -> Result<(SendStream, RecvStream)> {
    if server {
        let (mut send, mut recv) = conn.accept_bi().await?;
        let mut supplied = [0u8; 32];
        recv.read_exact(&mut supplied).await?;
        ensure!(bool::from(pass.ct_eq(&supplied)), "Room mismatch");
        send.write_all(&[1]).await?;
        Ok((send, recv))
    } else {
        let (mut send, mut recv) = conn.open_bi().await?;
        send.write_all(&pass).await?;
        let mut accepted = [0u8; 1];
        recv.read_exact(&mut accepted).await?;
        ensure!(accepted == [1], "Room mismatch");
        Ok((send, recv))
    }
}

// Game actions and chat must arrive in order. Voice and movement favour
// freshness. Large state updates use the stream if the path MTU is small.
async fn write_frames(conn: &Connection, mut stream: SendStream, mut input: Frames) -> Result<()> {
    let mut sequence = [0u64; 3];
    while let Some((lane, bytes)) = input.recv().await {
        if lane != 0 && bytes.len() + 9 <= conn.max_datagram_size().unwrap_or(0) {
            let counter = &mut sequence[lane as usize];
            *counter += 1;
            let mut datagram = Vec::with_capacity(bytes.len() + 9);
            datagram.push(lane);
            datagram.extend_from_slice(&counter.to_be_bytes());
            datagram.extend_from_slice(&bytes);
            if conn.send_datagram(Bytes::from(datagram)).is_ok() {
                continue;
            }
        }
        let len = (bytes.len() as u16).to_be_bytes();
        let mut frame = Vec::with_capacity(bytes.len() + 3);
        frame.extend_from_slice(&[lane, len[0], len[1]]);
        frame.extend_from_slice(&bytes);
        stream.write_all(&frame).await?;
    }
    let _ = stream.finish();
    let _ = timeout(Duration::from_millis(300), stream.stopped()).await;
    Ok(())
}

async fn read_frames(mut stream: RecvStream, id: i64, out: &Events) -> Result<()> {
    loop {
        let mut head = [0u8; 3];
        stream.read_exact(&mut head).await?;
        let len = u16::from_be_bytes([head[1], head[2]]) as usize;
        ensure!(
            head[0] <= 2 && (1..=MAX_PACKET).contains(&len),
            "Frame bounds"
        );
        let mut body = vec![0u8; len];
        stream.read_exact(&mut body).await?;
        let event = Event::Data(id, head[0], body);
        if head[0] == 0 {
            deliver(out, event).await?;
        } else {
            let _ = out.try_send(event);
        }
    }
}

async fn read_live(conn: &Connection, id: i64, out: &Events) -> Result<()> {
    let mut seen = [0u64; 3];
    loop {
        let data = conn.read_datagram().await?;
        if data.len() <= 9 || data.len() > MAX_PACKET + 9 || !(1..=2).contains(&data[0]) {
            continue;
        }
        let lane = data[0] as usize;
        let seq = u64::from_be_bytes(data[1..9].try_into()?);
        if seq <= seen[lane] {
            continue;
        }
        seen[lane] = seq;
        let _ = out.try_send(Event::Data(id, lane as u8, data[9..].to_vec()));
    }
}

async fn play(
    conn: Connection,
    id: i64,
    server: bool,
    pass: [u8; 32],
    input: Frames,
    out: Events,
) -> Result<()> {
    let (send, recv) = timeout(AUTH, authenticate(&conn, server, pass)).await??;
    deliver(&out, Event::Connected(id)).await?;
    tokio::select! {
        _ = write_frames(&conn,send,input) => (),
        _ = read_frames(recv,id,&out) => (),
        _ = read_live(&conn,id,&out) => (),
        _ = conn.closed() => (),
    };
    conn.close(0u32.into(), b"room closed");
    let _ = deliver(&out, Event::Left(id)).await;
    Ok(())
}

async fn update_invite(endpoint: &Endpoint, invite: &Invite, out: &Events) -> Result<()> {
    let mut last: Option<(_, bool)> = None;
    let mut retry_at = tokio::time::Instant::now();
    let mut timer = interval(Duration::from_secs(4));
    timer.set_missed_tick_behavior(MissedTickBehavior::Skip);
    loop {
        timer.tick().await;
        let addr = endpoint.addr();
        let Some(relay) = addr.relay_urls().next().cloned() else {
            continue;
        };
        if let Some((old, _)) = &last {
            if *old == relay && tokio::time::Instant::now() < retry_at {
                continue;
            }
        }
        let full = invite.full(endpoint, &relay)?;
        let ok = invite.publish(endpoint, &relay).await.is_ok();
        // A failed refresh never revokes a previously issued code.
        let available = ok
            || last
                .as_ref()
                .is_some_and(|(old, published)| *old == relay && *published);
        let next = (relay, available);
        if last.as_ref() != Some(&next) {
            let short = if available {
                invite.short()
            } else {
                String::new()
            };
            deliver(out, Event::Ready(short, full)).await?;
            last = Some(next);
        }
        retry_at = tokio::time::Instant::now() + Duration::from_secs(if ok { 240 } else { 32 });
    }
}

async fn host(
    ep: &Endpoint,
    invite: Invite,
    mut rx: mpsc::Receiver<Command>,
    out: Events,
) -> Result<()> {
    let _ = out.try_send(Event::Status("Creating a private room code…"));
    let mut peers = HashMap::<i64, mpsc::Sender<(u8, Vec<u8>)>>::new();
    let mut tasks = JoinSet::new();
    let mut serial = 0i64;
    let pass = invite.pass();
    let updates = update_invite(ep, &invite, &out);
    tokio::pin!(updates);
    loop {
        tokio::select! {
            result = &mut updates => return result,
            next = ep.accept() => {
                let guest = next.context("Endpoint closed")?;
                if tasks.len()>=8 { guest.refuse(); continue; }
                serial += 1;
                let id = serial;
                let (tx, input) = mpsc::channel(OUTBOX);
                peers.insert(id,tx);
                let events = out.clone();
                tasks.spawn(async move {
                    if let Ok(Ok(conn)) = timeout(AUTH,async { guest.await }).await {
                        let _ = play(conn,id,true,pass,input,events).await;
                    }
                    id
                });
            }
            Some(result) = tasks.join_next(), if !tasks.is_empty() => {
                if let Ok(id) = result { peers.remove(&id); }
            }
            cmd = rx.recv() => match cmd {
                Some(Command::Kick(id)) => { peers.remove(&id); }
                Some(Command::Send(id,lane,data)) => {
                    if let Some(tx) = peers.get(&id) {
                        enqueue(tx,lane,data).await;
                    }
                }
                None => break,
            }
        }
    }
    peers.clear();
    let _ = timeout(Duration::from_millis(180), async {
        while tasks.join_next().await.is_some() {}
    })
    .await;
    Ok(())
}

async fn guest(
    ep: &Endpoint,
    invite: Invite,
    mut rx: mpsc::Receiver<Command>,
    out: Events,
) -> Result<()> {
    let _ = out.try_send(Event::Status("Looking up the room…"));
    let Ok(address) = invite.resolve(ep).await else {
        let _ = out.try_send(Event::Failed(
            "Room not found. Check the code or ask for the full code.",
        ));
        return Ok(());
    };
    let _ = out.try_send(Event::Status("Connecting to your friend's game…"));
    let Ok(Ok(conn)) = timeout(REACH, ep.connect(address, ALPN)).await else {
        let _ = out.try_send(Event::Failed(
            "Host unreachable. Ask them to copy a fresh full code.",
        ));
        return Ok(());
    };
    let (tx, input) = mpsc::channel(OUTBOX);
    let playing = play(conn, 1, false, invite.pass(), input, out.clone());
    tokio::pin!(playing);
    loop {
        tokio::select! {
            result = &mut playing => {
                if result.is_err() {
                    let _ = out.try_send(Event::Failed("The host couldn't accept that code. Check both builds."));
                }
                return Ok(());
            }
            next = rx.recv() => match next {
                Some(Command::Send(1,lane,data)) => {
                    // Keep polling the connection while waiting for a free slot.
                    tokio::select! {
                        result = &mut playing => return result,
                        _ = enqueue(&tx,lane,data) => (),
                    }
                }
                _ => break,
            }
        }
    }
    drop(tx);
    let _ = timeout(Duration::from_millis(180), &mut playing).await;
    Ok(())
}

pub async fn run(
    server: bool,
    code: String,
    rx: mpsc::Receiver<Command>,
    out: Events,
) -> Result<()> {
    let invite = if server {
        Invite::generate()?
    } else {
        match Invite::parse(&code) {
            Ok(valid) => valid,
            Err(_) => {
                let _ = out.try_send(Event::Failed(
                    "Enter the 16-character code or paste the full code.",
                ));
                return Ok(());
            }
        }
    };
    // There is no port-mapping feature in this build. No raw IP records
    // are published. The guest resolves one signed, relay-only alias.
    let mut builder = Endpoint::builder(presets::Minimal).relay_mode(RelayMode::Default);
    if server {
        builder = builder.alpns(vec![ALPN.to_vec()]);
    }
    let ep = builder.bind().await?;
    if timeout(OPEN, ep.online()).await.is_err() {
        let _ = out.try_send(Event::Failed(
            "Can't reach the online relays. Try again or use LAN.",
        ));
        return Ok(());
    }
    let result = if server {
        host(&ep, invite, rx, out).await
    } else {
        guest(&ep, invite, rx, out).await
    };
    let _ = timeout(Duration::from_millis(220), ep.close()).await;
    result
}

pub fn spawn(
    server: bool,
    code: String,
    rx: mpsc::Receiver<Command>,
    out: Events,
    quit: tokio::sync::oneshot::Receiver<()>,
) -> std::io::Result<std::thread::JoinHandle<()>> {
    std::thread::Builder::new().name("THENGA online".into()).spawn(move || {
        let Ok(runtime) = tokio::runtime::Builder::new_current_thread().enable_all().build() else {
            let _ = out.try_send(Event::Failed("Could not start online play."));
            return;
        };
        runtime.block_on(async {
            let active = run(server,code,rx,out.clone());
            tokio::pin!(active);
            tokio::select! {
                result = &mut active => {
                    if result.is_err() { let _ = out.try_send(Event::Failed("Online connection interrupted. Please try again.")); }
                }
                _ = quit => {
                    // Let the final reliable leave/end packet reach the other PC.
                    tokio::select! {
                        _ = &mut active => (),
                        _ = sleep(Duration::from_millis(270)) => (),
                    }
                },
            }
        });
        runtime.shutdown_timeout(Duration::from_millis(200));
    })
}
