# 09 Backups and disaster recovery

How the lab backs up everything, proves the backups work, keeps a current encrypted copy off-site, and how it would be rebuilt after a total loss (fire, theft, ransomware). Specifics that would help an attacker (addresses, bucket and account names, key fingerprints) are left out of this public version.

## Goals

1. **One place** to see, verify and restore every backup.
2. **3-2-1:** live data, a local backup on different hardware, an off-site copy.
3. **Encrypted before it leaves the client**, so neither the NAS nor the cloud provider can read it.
4. **Backups the lab itself cannot destroy:** a compromised server or backup client must not be able to erase history.
5. **Proof, not hope:** verify jobs, alerts on missing or failed runs, and restore tests on a schedule, including from the cloud.

## Data flow

```mermaid
flowchart LR
  subgraph sources[Sources]
    direction TB
    img[VM and LXC images]
    files["App files and live<br/>SQLite / PocketBase copies"]
    hosts["Hypervisor, NAS and<br/>backup server configs"]
    vault["Password vault DB<br/>nightly"]
  end

  subgraph pbs[Proxmox Backup Server]
    main[("local datastore<br/>namespace per tier")]
    s3[("S3 datastore<br/>+ local cache disk")]
  end

  nas[("NAS dataset<br/>daily ZFS snapshots")]
  cloud[("Object storage<br/>versioning 30 days")]

  img -->|encrypted| main
  files -->|encrypted| main
  hosts -->|encrypted| main
  vault -->|encrypted| main
  main --- nas
  main -->|"weekly sync:<br/>encrypted AND verified only"| s3
  s3 --- cloud
```

- **Images** come from Proxmox backup jobs, one per tier.
- **Files** are application folders plus live database copies taken with SQLite's online backup API (production never pauses), checked with an integrity check, then pushed into PBS so every file is browsable in the GUI.
- **Configs**: `/etc`, the cluster filesystem and `/root` of every hypervisor, the NAS config export and the backup server's own config.

## The week

```mermaid
gantt
  title Backup week
  dateFormat  YYYY-MM-DD HH:mm
  axisFormat  %a %H:%M
  section Nightly
  Vault database           :2026-12-05 02:20, 10m
  Business files and DBs   :2026-12-06 03:15, 15m
  section Saturday
  Host configs             :2026-12-05 00:55, 15m
  Core images              :2026-12-05 03:00, 60m
  Business images          :2026-12-05 04:30, 30m
  All tier file sets       :2026-12-05 06:45, 20m
  Garbage collection       :2026-12-05 18:00, 30m
  section Sunday
  Home images              :2026-12-06 03:00, 45m
  Verify every snapshot    :2026-12-06 06:00, 30m
  Sync to object storage   :crit, 2026-12-06 08:00, 120m
  Cloud prune and GC       :2026-12-06 14:00, 150m
```

Images and files land first, a verify job reads every new chunk, and only verified snapshots are copied off-site.

## Retention by data class

| Data | Local | Off-site |
|---|---|---|
| Business files and databases | 14 daily, 8 weekly, 3 monthly | 4 weekly, 3 monthly |
| Core images (DNS, proxy, VPN, vault, Docker host) | last 4 | 4 weekly, 3 monthly |
| Home images | last 3 | 4 weekly, 3 monthly |
| Configs and vault | 8 weekly, 6 monthly | 4 weekly, 3 monthly |

## Encryption and the key problem

```mermaid
flowchart TB
  key{{"One client-side<br/>encryption key"}}
  key --> jobs["Every backup job<br/>and script"]
  key --> vault["Stored in the<br/>password vault"]
  key --> paper["Printed paper key<br/>outside the house"]
  vault -.->|"the vault is backed up<br/>with this same key"| loop((circular<br/>dependency))
  paper ==>|breaks the loop| loop
```

Encrypting at the source means losing the key loses every backup. Storing it only in the self-hosted vault would be circular, because restoring the vault needs the key. The printed paper key, kept off-site with the vault's master password, is the root of the whole recovery chain.

## Who can delete what

| Actor | Can add backups | Can read/restore | Can delete or prune |
|---|---|---|---|
| Hypervisors and backup clients (API tokens) | yes | own backups | **no** |
| Restore storages pointing at the cloud copy | no | yes | no |
| Backup server (internal jobs) | | | yes, by retention only |
| NAS | | | ZFS snapshots under the datastore survive a PBS-level delete for 14 days |
| Cloud bucket | | | key scoped to one bucket; deleted versions kept 30 days |

## Full-destruction recovery plan

The scenario: the house and every machine in it are gone. What is left is a phone, a sheet of paper in another location and the bucket.

```mermaid
flowchart TD
  start([Something is gone]) --> q1{Backup server boots?}
  q1 -->|yes| fix[Repair in place,<br/>restore from local datastore]
  q1 -->|no| q2{Hypervisors alive?}
  q2 -->|yes| a["Case A: build a new PBS<br/>on a surviving node"]
  q2 -->|no| q3{NAS readable?}
  q3 -->|yes| b["Case B: one fresh hypervisor,<br/>new PBS on the NAS datastore"]
  q3 -->|no| c["Case C: total loss<br/>new hardware or a cloud VM,<br/>everything from object storage"]
```

### Recovery chain for case C

```mermaid
flowchart LR
  paper["Paper: vault master password<br/>+ paper encryption key"] --> phone["Phone app<br/>offline vault copy"]
  phone --> cloud["Cloud provider sign-in<br/>+ 2FA"]
  cloud --> newkey["New bucket-scoped<br/>application key"]
  newkey --> pbs["Fresh PBS, attach bucket<br/>as existing datastore"]
  paper --> key["Rebuild key file"]
  pbs --> hv["Fresh hypervisor:<br/>add PBS storage + key"]
  key --> hv
  hv --> restore([Restore in order])
```

### Restore order

```mermaid
flowchart LR
  v["1. Password vault"] --> d["2. DNS / DHCP"]
  d --> p["3. Reverse proxy + VPN"]
  p --> k["4. Docker host<br/>business sites"]
  k --> h["5. Home Assistant,<br/>dev runner, game server"]
  h --> f["6. Individual files<br/>and databases"]
```

Two rules in the runbook that are easy to get wrong under stress:

- **Disable every prune, GC and sync job on the new backup server** before anything else. Two servers cleaning the same bucket can delete each other's data.
- **Never start a restored copy on the same network as the original** during drills. Restore to a spare ID, check it, destroy it.

Rebuilt from runbooks instead of restored (a deliberate choice to keep the off-site set small): the NAS VM (its config is backed up), the backup server itself, a local-AI VM and a desktop VM. The media library has no off-site copy; it is replaceable.

## Proof

| Test | Source | Result |
|---|---|---|
| Container image restored to a throwaway ID | local | config present, destroyed after |
| Production database restored | local | SHA-256 identical to source |
| VPN container restored from the bucket | **cloud** | 22 s, state present, never started, destroyed |
| Production database restored from the bucket | **cloud** | 25 s, checksum identical, SQLite integrity ok |
| Weekly verify of every local snapshot | local | OK |

Ongoing: weekly local verify, monthly cloud verify, quarterly image and database restores from both.

## Cost

About 60 to 70 GiB off-site on Backblaze B2: under one dollar a month. Restores are free up to three times the stored amount per month.
