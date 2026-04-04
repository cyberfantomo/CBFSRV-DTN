## 04.04.2026 | [Русский](/README.md) | [English](/README.en_EN.md)
## Version: v1.0.0

### DTN (Double Transit Node) is a lightweight utility for deploying an isolated entry point that performs transparent, pass-through traffic forwarding to a primary node.

It operates as a transparent tunnel without inspection, modification, or decryption, separating the entry point from the core infrastructure.

#### DTN Overview:

🔁 Transparent Pass-Through

- Traffic is forwarded “as is” without modification
- No inspection or packet interference
- Fully compatible with any protocols and encryption

🔒 Isolation

- The DTN node does not store keys, credentials, or sensitive data related to the primary server
- The DTN node does not participate in cryptographic processes of the primary server
- Compromise of the DTN does not lead to compromise of the core infrastructure

⚡ Performance

- Near-zero CPU usage
- Instant packet forwarding
- Minimal latency and high throughput

🌐 Flexibility

- Works with almost any VPN / Proxy solutions
- Can be used in multi-hop architectures
- Technology agnostic

---

#### ⚙️ How It Works

- The node receives incoming traffic
- Immediately forwards it to the primary server
- Performs no decryption, inspection, or modification

#### Client → ISP → DTN → VPN/Proxy → Internet

---

#### ✅ Requirements

- Linux server (Debian 10–13, Ubuntu 20–24)
- Root or sudo access
- iptables support

---

## DTN Installation

#### 💾 Install and run on the server

```bash
wget -O dtn_install.sh https://raw.githubusercontent.com/cyberfantomo/CBFSRV-DTN/refs/heads/main/dtn_install.sh && chmod +x dtn_install.sh && ./dtn_install.sh
```
## Usage

#### ▶️ After installation, the utility is available via:

```bash
dtn
```
---

## ⚠️ IMPORTANT:
After installation, you must replace the IP address of your primary node in your VPN/Proxy settings with the IP address of the DTN server.

## ℹ️ Note:
DTN does not provide encryption. Security depends on the protocol and configuration of the primary node.

---
