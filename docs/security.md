# Security

What has been hardened so far, grouped by control area. This page lists completed work only. Open findings, versions and anything that would help an attacker are tracked privately.

## Perimeter

- Only HTTP and HTTPS are forwarded from the router, and only to the reverse proxy.
- Public business sites accept traffic only from the CDN and the LAN, so the CDN's WAF and bot protection cannot be bypassed by hitting the origin directly.
- Admin interfaces (hypervisors, NAS, DNS, proxy, container management, monitoring) are behind a "LAN plus VPN" access list on the proxy and are never published.
- Remote desktop software that exposed ports to the internet was removed.
- The Docker remote API is closed; Docker hosts are managed only through the local socket or an agent.

## Remote access

- VPN with explicit access rules per user and device, replacing the default allow-all policy.
- Stale devices and outside shares removed from the VPN account.
- The dev runner reaches the internet through an outbound-only tunnel and has no route into the LAN.

## Patching and attack surface

- Network service containers (DNS, proxy, VPN) patched, each with a pre-patch snapshot kept for a week as a rollback.
- Public-facing apps kept on current releases.
- Unused services removed instead of left idle (an old PC backup server was retired along with its open ports).
- Unneeded listeners closed on the backup server (mail and RPC services it never used).

## Network services

- MQTT broker restricted to the home automation host and localhost.
- Home automation trusts only the reverse proxy as a forwarding proxy, with automatic IP bans on repeated failed logins.
- Monitoring control endpoints that allowed remote reload or shutdown were disabled; config reloads use a signal instead.

## Data protection

- NAS exports moved to NFS v4 only and narrowed to the hosts that use them.
- Daily ZFS snapshots on backup datasets, including the backup server's datastore.
- Encrypted off-site copies.
- SMART alerting on every disk, including disks passed through to a VM.

## Secrets and code

- No secrets in git: `.env` and config files are excluded, `.env.example` files list names only.
- A leaked token found in an old repo was revoked and scrubbed from history.
- Automated infrastructure snapshots mask credential-looking values before they are committed.
- This repo runs a sanitization check on every push (see `scripts/check-sanitized.sh`).

## AI-assisted operations guardrails

The lab is operated partly through a self-hosted MCP server that an AI assistant uses. Because that server has broad reach, it runs under written rules:

- Calls are only accepted from an allowlist of hosts.
- Read-only tools are free to use; every mutating call is treated as a production change and follows the [change process](change-process.md).
- Destructive actions (deleting data or guests), DNS, DHCP, proxy, firewall and router changes, and anything in the business tier always need my explicit approval.
- The assistant never enters secrets; I enter them myself from written steps.

## Next

Host firewalls on Docker hosts, MFA on every admin console, key-only SSH everywhere, VLAN isolation for IoT, and a SIEM for the lab.
