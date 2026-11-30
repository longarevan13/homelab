# homelab

How I design and run a three-node Proxmox homelab: tiered separation, backups with proof, layered security, and a change process borrowed from production IT.

This repo is documentation, not a copy of my configs. Every address, hostname, domain, account and credential has been removed or replaced with a generic example. The real definitions live in private repos.

## At a glance

| Area | What I run |
|---|---|
| Compute | 3-node Proxmox VE cluster (quorum 3 of 3, survives one node down) |
| Storage | TrueNAS SCALE VM with passed-through SSDs (raidz1 plus a mirror vdev) |
| Backup | Proxmox Backup Server, ZFS snapshots, encrypted off-site copy, scheduled verify jobs, tested restores |
| Network | Pi-hole with Unbound (DNS and DHCP), Nginx Proxy Manager as the only inbound path, Tailscale for remote access |
| Containers | Docker hosts running roughly 60 containers as compose stacks with tier labels |
| Monitoring | Prometheus, Alertmanager, Grafana, Uptime Kuma, blackbox and node exporters, push alerts to my phone |
| Automation | A self-hosted MCP server that lets an AI assistant inspect and change the lab under written rules of engagement |
| Home | Home Assistant with Frigate on a Coral TPU, a media stack, local LLM inference on a GPU VM |

## Read next

| Doc | What it covers |
|---|---|
| [Architecture](docs/architecture.md) | The nodes, what runs where, traffic flow, and design trade-offs |
| [Tiers and naming](docs/tiers-and-naming.md) | The four-tier model and the naming scheme every VM, stack and dataset follows |
| [Backups](docs/backups.md) | PBS, ZFS snapshots, encrypted off-site, verification and restore testing |
| [Security](docs/security.md) | Hardening done so far, grouped by control area |
| [Change process](docs/change-process.md) | How changes are planned, backed up, verified and logged |
| [Skills](docs/skills.md) | Homelab work mapped to sysadmin and security skills |
| [Stack template](examples/stack-template/) | The compose layout and labels every new stack starts from |

## How this repo stays clean

`scripts/check-sanitized.sh` runs on every push and pull request. It fails the build on IPv4 addresses, MAC addresses, email addresses, URLs and domain names outside an allowlist, common token formats, private key blocks, and em dashes. A private denylist of my real names and domains is checked separately before anything is published, so that list never lands in this repo.
