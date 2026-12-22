# 10 Security: self-hosted password vault

In December 2026 the household moved off a commercial password manager and the browser's built-in one onto **Vaultwarden**, a lightweight server compatible with the official Bitwarden apps. Addresses and hostnames are left out of this public version.

## Why self-host

- One vault for every device, using well-audited client apps.
- The vault data is end-to-end encrypted by the client with the master password, so the server (and its backups) only ever hold ciphertext.
- It is a good exercise in exposing exactly one sensitive service to the internet safely.

## Layout

| Item | Choice |
|---|---|
| Guest | Unprivileged Debian 12 LXC (core tier), 1 vCPU, 1 GB RAM |
| App | Vaultwarden in Docker, image pinned to a release tag, upgraded monthly after a fresh backup |
| Clients | Bitwarden for Android, the Chrome extension and the web vault, set to a self-hosted server |
| Settings | Signups off after the one account, invitations off, password hints off, admin page disabled (no admin token), login rate limit, real client IP taken from Cloudflare's header |
| Access | Key-only SSH, root has no password |

## Defense in depth

```mermaid
flowchart LR
  user([Phone / browser]) -->|TLS| cf["1. Cloudflare proxy<br/>WAF, hides the home IP"]
  cf --> npm["2. Reverse proxy origin lock<br/>only Cloudflare ranges + LAN<br/>HSTS, admin path LAN/VPN only"]
  lan([At home / on VPN]) -->|split-horizon DNS| npm
  direct([Direct hit on home IP]) -.->|403| npm
  npm --> fw{"3. Host firewall in the LXC<br/>only the proxy may connect"}
  other([Any other LAN device]) -.->|TCP reset| fw
  fw --> app["4. Vaultwarden<br/>rate limits, no signups,<br/>no admin page"]
  app --> mfa["5. Master password + TOTP"]
  mfa --> data[("Client-side encrypted<br/>vault data")]
```

Every layer was verified after the build: a request through Cloudflare returns 200, the admin path through Cloudflare returns 403, a request straight to the home IP returns 403, and a connection from a LAN host other than the proxy is reset.

## Backups

```mermaid
flowchart LR
  db[("Vault database<br/>+ keys and attachments")] -->|"nightly: SQLite online backup<br/>+ integrity check"| copy[Dated copy in the LXC, 14 days]
  copy -->|"encrypted"| pbs[("Backup server<br/>config namespace")]
  lxc[Whole LXC image] -->|weekly, encrypted| pbs
  pbs -->|weekly| cloud[("Off-site object storage")]
  export[Monthly encrypted export<br/>by the owner] --> usb[("Offline media")]
```

The vault is step 1 of the [disaster recovery restore order](09-backups-and-disaster-recovery.md#restore-order), because every other credential lives in it. The backup encryption key is stored in the vault **and** on paper, so restoring the vault never depends on the vault.

## Migration

1. Build and harden the server, reachable only on the LAN and VPN.
2. Create the single account, turn signups off.
3. Enable TOTP, store the recovery code on paper.
4. Import from the old manager's CSV export, saved to a folder that is not cloud-synced, then securely deleted.
5. Publish through Cloudflare only after signups were off.
6. Point every device's autofill at Bitwarden; disable the old managers; delete the old data after a week of normal use.

## Still to do

- Alert on a failed nightly vault backup (logged today, not alerted).
- A scheduled restore drill of the vault on its own.
- A Cloudflare rate-limit rule on the token endpoint.
