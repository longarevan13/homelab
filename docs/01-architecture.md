# 01 Architecture overview

How the lab is organised: one rule decides where everything lives, and the same number follows a system from its name to its network to its backups.

## Four tiers, one number each

Everything (every VM, container, backup and DNS name) belongs to one tier, and the tier number drives the rest so it is easy to remember.

| # | Tier | Rule of thumb | VLAN | VMID range |
|---|---|---|---|---|
| 1 | core | Both the business and the house break if it dies | 10 | 1xx |
| 2 | lll | A customer or the business site breaks | 20 | 2xx |
| 3 | home | Only the house notices | 30 | 3xx |
| 4 | iot | Untrusted devices, nothing of mine runs here | 40 | n/a |

Hostnames are `<tier>-<role>-<nn>` (`core-dns-01`, `home-ha-01`). Compose stacks live at `/opt/stacks/<tier>-<app>/` with `tier` and `env` labels. Backups use the tier as their namespace. Repos are split by product and tier. The rule for ambiguous cases is one question: *who breaks if this dies?*

## Where workloads run

| Server | Role | Main workloads |
|---|---|---|
| Small Intel node | Network basics | DNS, reverse proxy, VPN, password vault, the VLAN router |
| Ryzen node with two GPUs | GPU and home host | Home automation with a TPU for camera detection, local AI, a Linux desktop, game servers |
| Xeon node | Storage and Docker | The NAS VM with passed-through SSDs, the backup server, the main Docker host, the business hosts |

## Checklist for anything new

1. Pick the tier (who breaks if it dies?) and take the next ID from that tier's range.
2. Name it `<tier>-<role>-<nn>`, tag it, and write a one-line purpose note on the guest.
3. Put it on its tier's VLAN with only the firewall rules it needs.
4. Add its internal DNS name, add it to its tier's backup job and to monitoring.
5. Write its runbook. The weekly documentation build picks it up from there.
