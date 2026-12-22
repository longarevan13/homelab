# Proxmox Homelab Portfolio

A three-node Proxmox homelab that runs a small business's production websites alongside a household's services, built and operated like a small company's infrastructure: tiered, documented, backed up with proof, monitored, and changed through a written process.

This repo is the public overview. The working repos (stack files, infrastructure snapshots, the automation server) are private because they are a map of a real network.

**Evan Longar.** Associate SysAdmin by day (Windows Server, Hyper-V, Active Directory, Fortinet, Ubiquiti, Wazuh, CMMC Level 2). This lab is where I practice the same disciplines on Linux and open-source tooling.

## Documentation

This repository follows the chapter layout of the lab's private documentation set, keeping only what shows how it is designed and run.

| Chapter | What it shows |
|---|---|
| [01 Architecture overview](docs/01-architecture.md) | Four tiers, one number each; naming; where workloads run |
| [03 Network and edge](docs/03-network-and-edge.md) | One VLAN per tier on one cable, zone firewall, nothing admin-facing on the internet |
| [06 App delivery pipeline](docs/06-app-delivery-pipeline.md) | Branch to production for the business apps, with PR gates and a two-person release gate |
| [08 Monitoring and alerting](docs/08-monitoring.md) | Metrics, alert rules, alert routing, alerting on absence |
| [09 Backups and disaster recovery](docs/09-backups-and-disaster-recovery.md) | 3-2-1 with client-side encryption, immutability layers, tested restores, full-loss runbook |
| [10 Security](docs/10-security.md) and [the password vault](docs/10-password-vault.md) | Controls by area, live-check security reports, a self-hosted vault defended in depth |
| [11 Automation and documentation](docs/11-automation-and-documentation.md) | AI-assisted operations with guardrails, change management, documentation as code |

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
| Cloud | Backblaze B2 for encrypted off-site backups only; all production runs at home behind the CDN |
| Operations | Every change explained, backed up, verified and logged; AI-assisted through a self-built MCP server with guardrails |
| Documentation | One documentation set built from code and live state every week (chapter layout below) |

## Architecture

```mermaid
flowchart LR
  internet((Internet)) --> cf["Cloudflare<br/>DNS, WAF, Tunnels, Access"]
  cf --> npm["Reverse proxy<br/>Nginx Proxy Manager"]
  ts((Tailscale)) --> vpn["VPN subnet router"]

  subgraph lab[Home lab, one Proxmox cluster]
    npm --> lll["lll tier<br/>business sites and back ends"]
    npm --> home["home tier<br/>media, home automation, dashboards"]
    npm --> vault["Password vault"]
    vpn --> admin["admin interfaces<br/>LAN and VPN only"]
    dns["DNS<br/>Pi-hole + Unbound"]
    nas["NAS<br/>TrueNAS / ZFS"]
    pbs["Proxmox Backup Server"]
    mon["Monitoring<br/>Prometheus, Grafana, Alertmanager"]
    lll & home & vault --> pbs
    pbs --> nas
    mon -.-> lll & home & nas & pbs
  end

  pbs -->|"encrypted, verified,<br/>weekly"| offsite[("Object storage<br/>off-site")]
```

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

- Move the business apps onto their dedicated host, then IoT and client devices onto their own VLAN.
- Key-only SSH and two-factor on every remaining admin interface.
- Self-hosted CI runner for automatic dev deploys of the web app.
- A home Wazuh deployment mirroring the one I run at work.

Done in December 2026: encrypted off-site copies of every VM image, a self-hosted password vault, the old cloud server and cloud-drive backups retired, a VLAN per tier with a dedicated business host, and one documentation set rebuilt weekly from live state.

## Contact

GitHub: [@longarevan13](https://github.com/longarevan13). Business: [litlittlelab.com](https://litlittlelab.com).
