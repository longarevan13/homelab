# Architecture

## Design goals

1. **Separation by blast radius.** Every workload belongs to one of four tiers (core, business, home, IoT), and the tier decides its name, VMID range, tag, storage path, backup job and future VLAN. See [Tiers and naming](tiers-and-naming.md).
2. **One way in.** The router forwards only HTTP and HTTPS, and only to the reverse proxy. Everything else is reached over the VPN.
3. **Backups you can prove.** Image backups, file backups and snapshots are verified on a schedule and restored on a schedule. See [Backups](backups.md).
4. **RAM headroom over density.** Each node keeps at least 10% free so one node can absorb a failed guest.
5. **Everything as code.** Compose stacks, guest definitions and monitoring config are in git, with secrets kept out.

## Physical layout

| Node | Hardware class | Role |
|---|---|---|
| core-pve-01 | Low-power mini PC, 4 cores, 8 GB | Network services: DNS and DHCP, reverse proxy, VPN gateway (all LXCs) |
| core-pve-03 | Desktop-class Ryzen, 56 GB, two GPUs and a Coral TPU | GPU host: Home Assistant with Frigate (TPU passthrough), local LLM VM (GPU passthrough), Linux desktop VM, game server VM |
| core-pve-04 | Server-class Xeon, 64 GB, ZFS mirror boot, HBA-attached SSDs | Storage and containers: TrueNAS VM, Proxmox Backup Server VM, main Docker host VM, isolated dev runner VM |

Hostnames above follow the scheme `<tier>-<role>-<nn>` and are examples of the pattern.

## Logical view

```mermaid
flowchart LR
  internet((Internet)) --> cdn[CDN / WAF]
  cdn --> router[Router: 80/443 only]
  router --> proxy[Reverse proxy LXC]
  vpn[VPN gateway LXC] --> lan
  subgraph lan[LAN]
    proxy --> dock[Docker host VM]
    proxy --> ha[Home Assistant VM]
    dns[DNS + DHCP LXC]
    nas[TrueNAS VM]
    pbs[PBS VM]
    dev[Dev runner VM]
  end
  dock -- NFS --> nas
  pbs -- datastore on NFS --> nas
  nas -- encrypted sync --> offsite[(Off-site cloud storage)]
  dev -- outbound tunnel --> cdn
```

## Key design decisions

| Decision | Why | Trade-off |
|---|---|---|
| TrueNAS as a VM with disks passed through | One less physical box; ZFS still sees raw disks | No image backup of the NAS VM; its config is exported weekly instead, and SMART is read from the host |
| Docker guests are VMs, not LXCs | Docker in unprivileged LXCs was unreliable on this cluster | Slightly more RAM per Docker host |
| Single reverse proxy for all inbound traffic | One place for TLS, access lists and logs | It is a single point of failure, so it is in the most frequent core backup job |
| Admin UIs only on LAN and VPN | Shrinks the public attack surface to a handful of apps | Remote admin always needs the VPN up |
| Public business sites only accept traffic from the CDN and the LAN | Direct-to-origin requests are dropped, so the WAF cannot be bypassed | Origin debugging has to go through the CDN or the LAN |
| Dev runner reaches the internet through an outbound tunnel and has no LAN access | A compromised dev build cannot pivot into the lab | Dev and prod data paths differ slightly |
| PBS is the only image backup system | One retention policy, one verify job, deduplication | PBS itself must be protected, so its datastore is snapshotted on the NAS |

## Monitoring

- Prometheus scrapes node, container, Proxmox, Pi-hole, NAS and blackbox probe metrics.
- Alertmanager routes alerts through a small bridge to push notifications on my phone.
- Grafana dashboards: cluster health, per-container usage, backups (last good run per job), and a home overview.
- Uptime Kuma covers user-facing up/down checks.
- Container log size is capped per container, journald is capped, and images are pruned weekly, after a disk-full incident taught me to set those on day one.

## Roadmap

1. Move business workloads to a dedicated Docker host so business and home no longer share a VM.
2. VLANs per tier (the numbering is already reserved), with IoT isolated first.
3. Off-site replication for the PBS datastore itself.
4. A runbook per core service.
5. Host-based firewalls on Docker hosts and a SIEM (Wazuh) for the lab.
