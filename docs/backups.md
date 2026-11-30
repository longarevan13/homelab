# Backups

The rule: a backup does not count until it has been verified, and a backup system does not count until a restore has been tested.

## Layers

| Layer | Tool | What it protects | Schedule | Retention |
|---|---|---|---|---|
| Guest images | Proxmox Backup Server | VMs and LXCs, one job per tier | Weekly, staggered by tier so jobs never overlap | Per tier |
| Node configs | Script on each node | Proxmox host configuration | Weekly, before the image jobs | 8 weeks |
| NAS config | TrueNAS export | NAS settings database | Weekly | 8 copies |
| App files and databases | File backup jobs | Stack folders, app configs, live database copies | Nightly for business data, weekly for core and home | 14 nightly / 4 to 8 weekly |
| Snapshots | ZFS | The backup datasets themselves, including the PBS datastore | Daily | 14 days |
| Off-site | Encrypted cloud sync | Files, databases and configs | Daily | Sized to fit a fixed quota |

## Why it is built this way

- **One image system.** Older per-node dump jobs were disabled once PBS was in place. One system means one retention policy, one verify job and deduplicated storage.
- **Namespaces per tier.** The PBS datastore has a namespace for core, business, home and file sets, so permissions and retention can differ by tier and a restore never has to search across unrelated guests.
- **The backup server is backed up too.** The PBS datastore sits on a NAS dataset with its own daily ZFS snapshots, so ransomware or a bad prune on PBS can be rolled back from the NAS.
- **Encryption before it leaves the house.** The off-site copy is encrypted client-side before upload, so the cloud provider only ever stores ciphertext.
- **Scoped access.** Backup exports from the NAS are NFS v4 only and limited to the hosts that need them.
- **Pausing databases.** Jobs that copy live application databases pause the app, copy, then confirm the app is running again. A failed job is followed by a check that the app came back.

## Verification

- PBS verify job runs weekly after the image jobs.
- Every backup job reports its last good run to Prometheus, and Grafana has a backups dashboard that turns red when a job is late.
- NAS alerts (failed snapshots, failed sync, SMART) are checked first in any troubleshooting session, because backups, snapshots and off-site all report there.

## Restore testing

| Test | Result |
|---|---|
| Restore an LXC image from PBS to a new VMID and boot it | Passed |
| Restore a production application database from a file backup and check row counts | Passed |
| Restore from the off-site copy | Planned |

Restore tests repeat roughly every quarter, and the next date is tracked in the weekly plan.

## Known gaps (tracked, not hidden)

- The guest images are not off-site yet. Only files, databases and configs are. Choosing an off-site target for the PBS datastore is the next step.
- A couple of guests are only covered by a weekly image, not by file-level backups.
- The NAS VM has no image backup by design (its data disks are passed through); its configuration export covers it.
