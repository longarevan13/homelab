# homelab

A three-node Proxmox homelab that runs a small business's production websites alongside a household's services, built and operated like a small company's infrastructure: tiered, documented, backed up with proof, monitored, and changed through a written process.

This repo is the public overview. The working repos (stack files, infrastructure snapshots, the automation server) are private because they are a map of a real network.

**Evan Longar.** Associate SysAdmin by day (Windows Server, Hyper-V, Active Directory, Fortinet, Ubiquiti, Wazuh, CMMC Level 2). This lab is where I practice the same disciplines on Linux and open-source tooling.

**Deep dives:** [Backups and disaster recovery](docs/backups-and-disaster-recovery.md) · [Self-hosted password vault](docs/password-vault.md) · [App delivery pipeline](docs/app-delivery-pipeline.md)

---

## At a glance

| | |
|---|---|
| Hypervisors | 3-node Proxmox VE cluster (Intel i5, AMD Ryzen 5 with two passthrough GPUs, Intel Xeon) |
| Storage | TrueNAS SCALE VM with six passed-through SSDs (raidz1 plus mirror), ZFS snapshots |
| Backups | Proxmox Backup Server, client-side encryption, per-tier namespaces, weekly off-site copy to object storage, tested restores from the cloud |
| Identity | Self-hosted Vaultwarden password vault behind Cloudflare, an origin lock and a host firewall |
| Workloads | About 55 Docker containers and 14 VMs/LXCs across three tiers, with a dedicated business Docker host |
| Edge | Nginx Proxy Manager, Cloudflare (DNS, Tunnels, Access), Tailscale |
| DNS | Pi-hole with Unbound, split-horizon internal zone |
| Network | OpenWrt router VM routing one VLAN per tier over a single 802.1Q trunk, zone firewall isolating business, home and IoT |
| Monitoring | Prometheus, Alertmanager, Grafana, Uptime Kuma, push alerts to phone and email |
| Cloud | Backblaze B2 for encrypted off-site backups (the one cloud server was brought home and retired in December 2026) |
| Operations | Every change explained, backed up, verified and logged; AI-assisted through a self-built MCP server with guardrails |

## Architecture

```mermaid
flowchart LR
  internet((Internet)) --> cf["Cloudflare<br/>DNS, WAF, Tunnels, Access"]
  cf --> npm["core-proxy-01<br/>Nginx Proxy Manager"]
  cf --> droplet["Cloud droplet<br/>public web app"]
  ts((Tailscale)) --> vpn["core-vpn-01<br/>subnet router"]

  subgraph lab[Home lab, one Proxmox cluster]
    npm --> lll["lll tier<br/>business sites and backends"]
    npm --> home["home tier<br/>media, Home Assistant, dashboards"]
    npm --> vault["core-vault-01<br/>password vault"]
    vpn --> admin["admin interfaces<br/>LAN and VPN only"]
    dns["core-dns-01<br/>Pi-hole + Unbound"]
    nas["core-nas-01<br/>TrueNAS / ZFS"]
    pbs["core-bk-01<br/>Proxmox Backup Server"]
    mon["monitoring<br/>Prometheus, Grafana, Alertmanager"]
    lll & home & vault --> pbs
    pbs --> nas
    mon -.-> lll & home & nas & pbs
  end

  pbs -->|"encrypted, verified,<br/>weekly"| offsite[("Object storage<br/>off-site")]
  droplet -.->|"metrics over Tailscale,<br/>inbound blocked"| mon
```

## Design decisions

### Four tiers, one number each

Everything (every VM, container, backup and DNS name) belongs to one tier, and the tier number drives the rest so it is easy to remember.

| # | Tier | Rule of thumb | VLAN | VMID range |
|---|---|---|---|---|
| 1 | core | Both the business and the house break if it dies | 10 | 1xx |
| 2 | lll | A customer or the business site breaks | 20 | 2xx |
| 3 | home | Only the house notices | 30 | 3xx |
| 4 | iot | Untrusted devices, nothing of mine runs here | 40 | n/a |

Hostnames are `<tier>-<role>-<nn>` (`core-dns-01`, `home-ha-01`). Compose stacks live at `/opt/stacks/<tier>-<app>/` with `tier` and `env` labels. Backups use the tier as their namespace. Repos are split by product and tier. The rule for ambiguous cases is one question: *who breaks if this dies?*

### One VLAN per tier, on one cable

The tier number is also the VLAN (core 10, business 20, home 30, IoT 40). A small OpenWrt VM is the router for all four: a "router on a stick" that shares the trunk port of the hypervisor that already runs DNS, the reverse proxy and the VPN, so no new cabling or hardware was needed. The ISP router stays the internet edge.

- **Bridge change with a dead man's switch:** the hypervisor's bridge was made VLAN-aware with a timer armed to restore the old network config after three minutes unless I cancelled it after checking DNS, proxy and VPN.
- **Zone firewall:** every tier can reach the internet; core can manage the others; business and home cannot see each other; IoT gets internet and DNS only.
- **Moved host by host:** business hosts onto VLAN 20, then the game server and the local AI VM onto VLAN 30, each with a backup first, a static lease, least-privilege rules per real client (SSH from admin hosts only, metrics from the monitoring server only), and every consumer of the old address found and repointed before calling it done.
- **Proved, not assumed:** a throwaway container on each VLAN got an address, reached the internet and resolved names, and on the IoT VLAN was refused by the rest of the network.
- **Dedicated business host:** the shared Docker host was right-sized from measured use, which freed the memory for a separate, hardened business host (key-only SSH, host firewall plus a guard for Docker-published ports, automatic security updates, monitoring from day one).

### Backups with proof, not just backups

Full write-up with diagrams: **[docs/backups-and-disaster-recovery.md](docs/backups-and-disaster-recovery.md)**.

- **One system:** Proxmox Backup Server holds every VM and LXC image, every application file set and live database copy, and every host config, in one namespace per tier.
- **Encrypted at the source:** one client-side key on every job, so the NAS and the cloud only ever store ciphertext. A printed paper key kept outside the house breaks the circular dependency of storing the key in a vault that is itself backed up with that key.
- **Off-site, current:** PBS copies only encrypted, already-verified snapshots to S3-compatible object storage every week, with its own retention, a monthly verify and failure alerts. Cost: under a dollar a month.
- **Immutability layers:** backup clients can add but not delete; daily ZFS snapshots sit under the backup datastore; the bucket keeps deleted versions for 30 days.
- **Alerting on absence:** every job writes a success timestamp; Prometheus alerts when one is stale *or zero*.
- **Failures reach a phone:** an audit found that backup-job and cloud-sync failures only went to local mail, which never left the house. Both now route through Alertmanager to push and email, tested by forcing a failure, plus alerts for off-site age and for any guest with no backup at all.
- **Quarterly restore test:** the password vault restored from the cloud copy and the home automation VM from local backups, each to a scratch ID, data integrity checked, then removed.
- **Restore tests, including from the cloud:** a container restored from the bucket to a throwaway ID, and the business database restored from the bucket byte for byte against its source checksum.
- **Full-destruction runbook:** a written, decision-tree plan for rebuilding from nothing but a phone, a sheet of paper and the bucket.

### Nothing admin-facing on the internet

- Only ports 80 and 443 are forwarded, to the reverse proxy. Admin interfaces (hypervisor, NAS, proxy, Docker UI, monitoring, backup server) answer only the LAN and the VPN, enforced by an access list and split-horizon DNS so they also work from inside.
- Business sites and the password vault accept traffic only from Cloudflare's ranges and the LAN, so the origin cannot be reached around the CDN.
- The VPN uses a least-privilege policy with built-in tests that must pass before it saves. When the cloud server was retired, its tag, policy tests, NAT rule, static route, deploy scripts and keys were all found and removed so nothing points at an address someone else may own next.
- Services that never needed the network were closed (an unauthenticated Docker remote API, an MQTT broker now reachable only by its one real client, unused listeners on the backup server).
- Secrets never go in git. Repos are secret-scanned, and one dead token found in history was proven inactive and scrubbed from every commit.

### Self-hosted passwords, defended in depth

Write-up: **[docs/password-vault.md](docs/password-vault.md)**. The household moved off a commercial password manager onto Vaultwarden in an unprivileged LXC: Cloudflare in front, an origin lock at the proxy, a host firewall that only lets the proxy reach the app, rate limiting, signups and the admin page disabled, TOTP, and a nightly integrity-checked database copy into the encrypted backup chain.

### Change management

Every change follows the same steps, whether it is a firewall rule or a container update:

1. **Explain first:** what, why, what could break, how to roll back, in one plain paragraph.
2. **Back up first,** and name the backup in the change record.
3. **Dev before prod** for anything in the business tier, through pull requests.
4. **Verify after,** with evidence (a port scan, a log line, a Grafana panel, a browser check), not "the command ran".
5. **Record it:** a dated changelog with every backup file name and rollback command.

Application changes go through pull requests with CI and path-based PR gates; outside contributors work from forks with read-only access. See **[docs/app-delivery-pipeline.md](docs/app-delivery-pipeline.md)**. Production deploys of the business site go through a server-side two-person gate: **[two-person-deploy-gate](https://github.com/longarevan13/two-person-deploy-gate)**. It refuses any release that is not a reviewed, approved merge into `main` by someone other than the author, verifies checksums, health-checks and rolls back automatically, with a 27-check test suite against a mock GitHub API.

### AI-assisted operations, with guardrails

I run the lab with Claude as an operator through **proxmox-mcp**, a Node.js [Model Context Protocol](https://modelcontextprotocol.io) server I maintain (about 90 tools across Proxmox, Docker, TrueNAS, Pi-hole, Home Assistant, backups and GitHub). The guardrails are the interesting part:

- A written rulebook: explain before changing, back up first, ask before anything in production, DNS, firewall or anything irreversible, verify after.
- The server only answers an allow-list of clients, its self-backup can only write one repo after a secret scan, and the household dashboard's own "fix it" button goes through a separate least-privilege service with four allow-listed actions and unit tests.
- Credentials are always entered by me, never by the assistant. When a key appeared in a tool log once, it was discarded unused and regenerated.
- Every completed task is logged with the evidence and mapped to the equivalent work in my day job.

## Lessons learned (selected incidents)

| What happened | Root cause | Fix |
|---|---|---|
| Business backups "failed" for 39 nights with no alert | A stale rollback container exposed a known-bad dev database under a second name, flipping the run's verdict; the alert rule filtered out zero timestamps | Documented exception, wrapper that logs its real verdict and exits non-zero, alert rule fixed and proven with a forced failure |
| Weekly file backup silently skipped two tiers | `gzip -l` printed a size in scientific notation and bash arithmetic aborted the function, which still exited 0 | Size estimated from the archive instead, and every tier must now end with a written result or the run fails |
| Backups landed on the host they protect for 7 weeks | NFS mount timed out at boot; the backup folder silently became a local directory | Mount hardened, Docker ordered after remote filesystems, "metrics missing" alert added |
| Off-site images froze when the backup system changed | Old image jobs retired before the new system had its own off-site path | Encrypted PBS-to-object-storage sync, restores from the bucket tested before retiring the old path |
| Every admin panel answered from the internet | Reverse proxy matched on Host header, no access list | LAN-and-VPN access list on every admin host, split-horizon DNS, verified from outside |
| Backup and cloud-sync failures went unnoticed | Job notifications went to local root mail; the ISP blocks outbound mail, so they never left the house | Routed to Alertmanager (push and email), tested with a forced failure, off-site age alert added |
| Business dev site and its tunnel quietly down for a week | DHCP started handing out a DNS server that the dev VM's own firewall blocked | Found during its VLAN move; firewall rewritten for the new network, DNS and tunnel verified |
| Cloud drive cleanup nearly deleted unique files | Zero-byte files matched each other by hash and size | Content-hash comparison with zero-byte files excluded, sign-off per delete list, 6,925 proven duplicates removed; the gap it exposed (business files had no other off-site copy) closed first with snapshots and an encrypted, restore-tested cloud copy |
| Emulated game froze at the same point every time | A 30-second in-game watchdog fired while it streamed data over SMB from the NAS | Moved the title to local SSD with a hash check, then regression-tested the whole library |
| Docker host disk at 97% during a build night | Image tags from frequent dashboard builds, unbounded logs | Cleanup with a keep-list, log caps, journal cap, weekly prune timer with its own metric |

## Mapping to the day job

| Lab practice | Work equivalent | Framework |
|---|---|---|
| Per-tier PBS jobs, retention by data class, restore tests | Backup job design and restore testing | NIST 800-171 3.8.9 |
| Client-side encrypted off-site copy, key escrow on paper | Protecting backup CUI at storage locations | 3.8.9, 3.13.11, 3.13.16 |
| VLAN per tier with zone firewall, change with auto-rollback | Network segmentation of servers, users and IoT | 3.13.1, 3.13.5, 3.4.3 |
| Admin interfaces LAN/VPN only, CDN-only origins | Restricting management interfaces to admin networks | 3.13.1, 3.4.7 |
| Self-hosted vault with MFA and rate limits | Credential management, MFA, lockout | 3.5.3, 3.1.8 |
| Least-privilege VPN policy with tests | VPN and firewall policy changes with a test plan | 3.1.5 |
| Dated changelog with backups and rollback | Change control for production servers | 3.4.3 |
| Disaster recovery runbook with drills | Contingency planning and testing | 3.8.9 (and CP family in 800-53) |
| Live inventory reconciled against docs | Asset inventory and SSP evidence | 3.4.1 |
| Security report from live checks, ranked with fix steps | Periodic security assessment and plan of action (POA&M) | 3.12.1, 3.12.2 |

## Roadmap

- ~~Off-site copy of current VM images from the backup server.~~ Done (encrypted weekly sync to object storage, December 2026).
- ~~Replace the commercial password manager.~~ Done (self-hosted vault, December 2026).
- ~~Retire the old file-based cloud copy.~~ Sync retired; 6,925 duplicate files removed after a content-hash check (December 2026). Last step: the desktop folder backup.
- ~~Give the business tier its own Docker host and a VLAN per tier.~~ Host built, VLAN router live, business and three home hosts (game server, local AI, remote desktop) on their VLANs (December 2026). Next: move the business apps onto the new host, then IoT and client ports.
- ~~Documentation as real documents.~~ Done (December 2026): a versioned, US Letter documentation set built from code in the private infra repo, with a cover, document control, contents, diagrams and a page-numbered layout: an infrastructure and network guide, an operations runbook handbook (24 runbooks) and a security report scored against live checks.
- Login hardening across every admin interface (key-only SSH, 2FA, fail2ban). The December security report ranks this first, with step-by-step fixes for each host.
- Self-hosted CI runner for automatic dev deploys of the web app.
- A home Wazuh deployment mirroring the one I run at work.

## Contact

GitHub: [@longarevan13](https://github.com/longarevan13). Business: [litlittlelab.com](https://litlittlelab.com).
