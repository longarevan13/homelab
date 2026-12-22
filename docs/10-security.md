# 10 Security

The lab is run against the same ideas as a small regulated business: a closed perimeter, segmentation, least privilege, encrypted and tested backups, and a security report built from live checks with a ranked plan of action.

## Controls by area

| Area | Control |
|---|---|
| Perimeter | Only ports 80 and 443 forwarded, only to the reverse proxy; admin interfaces answer the LAN and VPN only; business sites and the vault accept traffic only through the CDN |
| Web | HTTPS forced, HSTS and security headers on the public sites; TLS 1.2 and up |
| Segmentation | One VLAN per tier with a zone firewall; business, home and IoT cannot reach each other |
| Hosts | Default-drop host firewall in front of Docker-published ports; hardened business host (key-only SSH, fail2ban, automatic security updates) |
| Storage | NAS reachable over HTTPS only with key-only SSH; NFSv4 only with per-host exports and root squash on backups; SMB1 off |
| Backups | Client-side encryption, snapshots under the backup datastore, encrypted off-site copy, quarterly restore tests |
| Secrets | Self-hosted password vault; no secrets in git; repositories secret-scanned |
| Assessment | A security report built from live checks each pass, every finding ranked with its fix steps and tracked to closure |

## Self-hosted passwords, defended in depth

The household moved off a commercial password manager onto Vaultwarden in an unprivileged LXC: Cloudflare in front, an origin lock at the proxy, a host firewall that only lets the proxy reach the app, rate limiting, signups and the admin page disabled, TOTP, and a nightly integrity-checked database copy into the encrypted backup chain.

Full write-up: [10-password-vault.md](10-password-vault.md).
