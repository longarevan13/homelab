# Tiers and naming

Four rules. The tier number is the memory hook: **1 core, 2 business, 3 home, 4 IoT**.

## Rule 1: everything belongs to one tier

| Tier | Prefix | Number | VLAN (planned) | VMID range (new builds) | Proxmox tag | What goes here |
|---|---|---|---|---|---|---|
| Core | `core` | 1 | 10 | 100-199 | `core` | Shared plumbing: hypervisors, NAS, backup server, DNS, DHCP, reverse proxy, VPN, monitoring, automation |
| Business | `lll` | 2 | 20 | 200-299 | `lll` | Anything the business sells or runs for a customer: sites, backends, dev runners |
| Home | `home` | 3 | 30 | 300-399 | `home` | Personal: home automation, media, cameras, local AI, desktops, game servers |
| IoT | `iot` | 4 | 40 | n/a | `iot` | Untrusted devices: cameras, TVs, smart plugs, guests. Nothing I run lives here; it only gets a network. |

VLAN = tier x 10. VMID = tier x 100 + sequence. The third octet of each future subnet matches the VLAN.

**Tie-breaker:** "who breaks if this dies?" A customer: business. Both the business and the house: core. Only the house: home.

Existing guests keep their VMIDs. Renumbering or renaming a cluster node costs a rebuild, so the scheme name goes in the node's Notes field instead.

## Rule 2: hostnames are `<tier>-<role>-<nn>`

Lowercase, hyphens only, two-digit sequence from 01. Roles come from a fixed list, so nobody invents synonyms:

| Role | Means | Role | Means |
|---|---|---|---|
| pve | Proxmox host | dock | Docker host VM |
| nas | Storage | web | Web server that is not a Docker host |
| bk | Backup server | db | Database server |
| dns | DNS / DHCP | dev | Dev / CI runner |
| proxy | Reverse proxy | ha | Home automation |
| rtr | Router / firewall | game | Game server |
| vpn | VPN node | desk | Desktop VM |
| mon | Monitoring host | ai | LLM inference host |

Examples: `core-dns-01`, `core-bk-01`, `lll-dev-01`, `home-ai-01`.

## Rule 3: stacks, containers and repos

- Stack name (folder and compose `name:`): `<tier>-<app>`, for example `home-arr` or `core-monitoring`.
- Stack folder on every Docker host: `/opt/stacks/<tier>-<app>/` holding `compose.yaml`, `.env`, `.env.example` and app data. One folder per stack means a file backup job only needs to know one path.
- Container names: `<app>-<service>-<env>`, with env left off when there is only one.
- Every service carries two labels, so monitoring and inventory can group by tier and environment:

```yaml
labels:
  lll.tier: "home"   # core | lll | home
  lll.env: "prod"    # prod | dev
```

- Git: one repo per product, owned by the account that matches its tier. `.env` files never go in git; `.env.example` lists the setting names with no values.
- Storage datasets are tier first and lowercase, for example `backups/core`, `backups/home`.

## Rule 4: DNS and Notes

- Every host gets an internal A record under a private lab subdomain; apps get CNAMEs.
- Every VM and LXC gets a one-line Notes entry: `tier | purpose | doc`.

## Day-one checklist for anything new

1. Pick the tier with "who breaks if this dies?"
2. VMID from the tier range, `<tier>-<role>-<nn>` name, Proxmox tag, Notes line.
3. DNS record, and a DHCP reservation if it uses DHCP.
4. Stack in `/opt/stacks/<tier>-<app>/` with both labels.
5. Committed to the right repo with no secrets.
6. Added to the right backup job and to the infrastructure map.
