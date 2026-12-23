//! This extension is loaded by the game. Only a player choosing Internet
//! starts a network runtime. Gameplay and all room decisions are in GDScript.
mod code;
mod transport;

use godot::prelude::*;
use std::{
    sync::mpsc::{Receiver, TryRecvError, sync_channel},
    thread::JoinHandle,
};
use tokio::sync::{mpsc, oneshot};
use transport::{Command, Event};

struct ThengaExtension;

#[gdextension]
unsafe impl ExtensionLibrary for ThengaExtension {}

struct Worker {
    tx: Option<mpsc::Sender<Command>>,
    shutdown: Option<oneshot::Sender<()>>,
    rx: Receiver<Event>,
    thread: Option<JoinHandle<()>>,
}

impl Drop for Worker {
    fn drop(&mut self) {
        drop(self.tx.take());
        if let Some(quit) = self.shutdown.take() {
            let _ = quit.send(());
        }
        if let Some(handle) = self.thread.take() {
            let _ = handle.join();
        }
    }
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct ThengaLink {
    worker: Option<Worker>,
}

#[godot_api]
impl ThengaLink {
    #[func]
    fn open_room(&mut self, server: bool, code: GString) -> bool {
        if self.worker.is_some() {
            return false;
        }
        let (tx, commands) = mpsc::channel(384);
        let (events, rx) = sync_channel(512);
        let (shutdown, stop) = oneshot::channel();
        let Ok(thread) = transport::spawn(server, code.to_string(), commands, events, stop) else {
            return false;
        };
        self.worker = Some(Worker {
            tx: Some(tx),
            shutdown: Some(shutdown),
            rx,
            thread: Some(thread),
        });
        true
    }

    #[func]
    fn next_event(&mut self) -> VarArray {
        let Some(w) = &self.worker else {
            return varray![];
        };
        match w.rx.try_recv() {
            Ok(Event::Ready(code, full)) => varray!["ready", code.as_str(), full.as_str()],
            Ok(Event::Connected(id)) => varray!["connect", id],
            Ok(Event::Data(id, lane, bytes)) => varray![
                "data",
                id,
                lane as i64,
                &PackedByteArray::from(bytes.as_slice())
            ],
            Ok(Event::Left(id)) => varray!["left", id],
            Ok(Event::Status(message)) => varray!["status", message],
            Ok(Event::Failed(message)) => varray!["failed", message],
            Err(TryRecvError::Empty) => varray![],
            Err(TryRecvError::Disconnected) => {
                varray!["failed", "Online room closed. You can join again."]
            }
        }
    }

    #[func]
    fn send_frame(&self, id: i64, lane: i64, data: PackedByteArray) -> bool {
        if !(0..=2).contains(&lane) || data.is_empty() || data.len() > 8192 {
            return false;
        }
        let Some(tx) = self.worker.as_ref().and_then(|w| w.tx.as_ref()) else {
            return false;
        };
        // Reserve command slots for begin, loaded, go and other room data.
        if lane != 0 && tx.capacity() < 96 {
            return false;
        }
        tx.try_send(Command::Send(id, lane as u8, data.as_slice().to_vec()))
            .is_ok()
    }

    #[func]
    fn close_peer(&self, id: i64) {
        if let Some(tx) = self.worker.as_ref().and_then(|w| w.tx.as_ref()) {
            let _ = tx.try_send(Command::Kick(id));
        }
    }

    #[func]
    fn close_room(&mut self) {
        drop(self.worker.take());
    }
}
