//! No matchmaking backend. The short code locates a temporary signed
//! Iroh endpoint record. The long code contains that address directly.
use anyhow::{Context, Result, anyhow, ensure};
use data_encoding::{Encoding, Specification};
use iroh::{
    Endpoint, EndpointAddr, EndpointId, RelayUrl, SecretKey,
    address_lookup::{EndpointInfo, N0_DNS_PKARR_RELAY_PROD, PkarrRelayClient},
    defaults::prod,
};
use std::time::Duration;
use tokio::time::timeout;

const CHARS: &str = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const SECRET_BYTES: usize = 10;
const FULL_BYTES: usize = SECRET_BYTES + 32 + 1;
const LOOKUP: Duration = Duration::from_secs(5);

pub struct Invite {
    secret: [u8; SECRET_BYTES],
    pub address: Option<EndpointAddr>,
}

fn alphabet() -> Encoding {
    let mut spec = Specification::new();
    spec.symbols.push_str(CHARS);
    spec.encoding().expect("fixed room alphabet")
}

fn regions() -> [RelayUrl; 4] {
    [
        prod::default_ap_relay().url,
        prod::default_eu_relay().url,
        prod::default_na_east_relay().url,
        prod::default_na_west_relay().url,
    ]
}

fn lookup_client(ep: &Endpoint) -> Result<PkarrRelayClient> {
    Ok(PkarrRelayClient::new(
        N0_DNS_PKARR_RELAY_PROD.parse()?,
        ep.tls_config().clone(),
        ep.dns_resolver()?.clone(),
    ))
}

impl Invite {
    pub fn generate() -> Result<Self> {
        let mut secret = [0; SECRET_BYTES];
        getrandom::fill(&mut secret).map_err(|_| anyhow!("Random source unavailable"))?;
        Ok(Self {
            secret,
            address: None,
        })
    }

    pub fn parse(text: &str) -> Result<Self> {
        ensure!(text.is_ascii() && text.len() <= 120, "Invalid characters");
        let cleaned: String = text
            .chars()
            .filter(|c| !c.is_ascii_whitespace() && *c != '-')
            .map(|c| c.to_ascii_uppercase())
            .collect();
        let raw = alphabet().decode(cleaned.as_bytes())?;
        let address = match raw.len() {
            SECRET_BYTES => None,
            FULL_BYTES => {
                let id = EndpointId::from_bytes(raw[SECRET_BYTES..SECRET_BYTES + 32].try_into()?)?;
                let region = *raw.last().context("No region")? as usize;
                let relay = regions().get(region).cloned().context("Bad relay")?;
                Some(EndpointAddr::new(id).with_relay_url(relay))
            }
            _ => anyhow::bail!("Wrong size"),
        };
        Ok(Self {
            secret: raw[..SECRET_BYTES].try_into()?,
            address,
        })
    }

    pub fn short(&self) -> String {
        let text = alphabet().encode(&self.secret);
        format!(
            "{}-{}-{}-{}",
            &text[..4],
            &text[4..8],
            &text[8..12],
            &text[12..]
        )
    }

    pub fn full(&self, ep: &Endpoint, relay: &RelayUrl) -> Result<String> {
        let region = regions()
            .iter()
            .position(|r| r == relay)
            .context("Unknown relay")?;
        let mut raw = self.secret.to_vec();
        raw.extend_from_slice(ep.id().as_bytes());
        raw.push(region as u8);
        Ok(alphabet().encode(&raw))
    }

    // Session admission is independent of the short-lived address record.
    // Iroh generates its own, separate private endpoint key on every host.
    pub fn pass(&self) -> [u8; 32] {
        blake3::derive_key("THENGA online admission 2026-12 v1", &self.secret)
    }
    fn alias(&self) -> SecretKey {
        SecretKey::from_bytes(&blake3::derive_key(
            "THENGA online alias 2026-12 v1",
            &self.secret,
        ))
    }

    pub async fn publish(&self, ep: &Endpoint, relay: &RelayUrl) -> Result<()> {
        let key = self.alias();
        let info = EndpointInfo::new(key.public())
            .with_relay_url(relay.clone())
            .with_user_data(Some(ep.id().to_string().parse()?));
        let packet = info.to_pkarr_signed_packet(&key, 60)?;
        let client = lookup_client(ep)?;
        timeout(LOOKUP, client.publish(&packet)).await??;
        Ok(())
    }

    pub async fn resolve(&self, ep: &Endpoint) -> Result<EndpointAddr> {
        if let Some(addr) = &self.address {
            return Ok(addr.clone());
        }
        let alias = self.alias().public();
        let client = lookup_client(ep)?;
        let packet = timeout(LOOKUP, client.resolve(alias)).await??;
        let info = EndpointInfo::from_pkarr_signed_packet(&packet)?;
        ensure!(info.endpoint_id == alias, "Wrong room record");
        let id: EndpointId = info.user_data().context("No host")?.to_string().parse()?;
        let relay = info
            .relay_urls()
            .find(|r| regions().contains(r))
            .cloned()
            .context("Unrecognized region")?;
        // Never use a raw address or arbitrary URL supplied in a room record.
        Ok(EndpointAddr::new(id).with_relay_url(relay))
    }
}
