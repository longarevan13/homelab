# Skills

Each row maps lab work to the sysadmin or security skill it exercises. The full log (one line per finished task with dates and evidence) is kept privately; this is the summary.

| Area | Homelab work | Skill | Framework tie-in |
|---|---|---|---|
| Virtualization | 3-node Proxmox cluster, quorum repair, removing a dead node cleanly, GPU and TPU passthrough | Hypervisor administration, cluster operations, hardware passthrough | |
| Storage | ZFS pool design (raidz1 plus mirror), dataset layout by tier, NFS v4 exports scoped per host, snapshot schedules | Storage administration, capacity planning | NIST 800-171 3.8 (media protection) |
| Backup and recovery | Migrated to Proxmox Backup Server with per-tier namespaces, scheduled verify, image and database restore tests, encrypted off-site | Backup design, disaster recovery testing, RPO and RTO thinking | NIST 800-171 3.8.9 (protect backup CUI) |
| Networking | DNS and DHCP with a recursive resolver, reverse proxy with access lists, VPN subnet routing, tier and VLAN plan | Network services, segmentation planning | NIST 800-171 3.13.1 (boundary protection) |
| Perimeter security | Single inbound path, CDN-only origins, admin UIs LAN and VPN only, Docker API closed | Attack surface reduction | NIST 800-171 3.13.1, 3.13.6 |
| Access control | VPN policy rewritten from allow-all to least privilege, stale devices removed, MQTT and proxy trust narrowed | Least privilege, access reviews | NIST 800-171 3.1.1, 3.1.5 |
| Vulnerability management | Patching with pre-patch snapshots and rollback, retiring unused services, closing unused listeners | Patch management, change rollback | NIST 800-171 3.14.1 |
| Hardening | Key-only SSH, host firewalls scoped to specific sources, automatic updates, log size limits (runbook for new hosts) | Linux hardening | NIST 800-171 3.4.6, 3.4.7 |
| Monitoring | Prometheus, Alertmanager, Grafana, Uptime Kuma, blackbox probes, phone alerts, backup freshness dashboards | Observability, alert design | NIST 800-171 3.14.6 |
| Containers | ~60 containers as compose stacks with tier labels, log caps, weekly prune, disk alerts | Container operations | |
| Infrastructure as code | Stacks and guest definitions in git, weekly automated snapshots with secrets masked, `.env.example` pattern | Configuration management | NIST 800-171 3.4.1 (baseline configs) |
| Change management | Explain, back up, dev before prod, verify, changelog with rollback for every change | ITIL-style change control | NIST 800-171 3.4.3 |
| Documentation | Start-here guide, infrastructure map, naming scheme, runbooks per service | Technical writing, knowledge management | |
| Automation | Self-hosted MCP server for AI-assisted operations with allowlisting and approval rules | Tooling, safe automation | |
| Service migration | Moving apps between hosts with cutover plans and tested rollback | Migration planning | |
| Home automation | Home Assistant with local object detection on a Coral TPU, local voice pipeline | Edge computing, IoT integration | |
| Local AI | LLM inference on a passed-through GPU, LAN only | GPU workloads, private AI hosting | |
