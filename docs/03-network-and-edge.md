# 03 Network and edge

How the network is segmented and what the internet can and cannot reach. Addresses, hostnames and rule details are left out of this public version.

## One VLAN per tier, on one cable

The tier number is also the VLAN (core 10, business 20, home 30, IoT 40). A small OpenWrt VM is the router for all four: a "router on a stick" that shares the trunk port of the hypervisor that already runs DNS, the reverse proxy and the VPN, so no new cabling or hardware was needed. The ISP router stays the internet edge.

- **Bridge change with a dead man's switch:** the hypervisor's bridge was made VLAN-aware with a timer armed to restore the old network config after three minutes unless I cancelled it after checking DNS, proxy and VPN.
- **Zone firewall:** every tier can reach the internet; core can manage the others; business and home cannot see each other; IoT gets internet and DNS only.
- **Moved host by host:** business hosts onto VLAN 20, then the game server and the local AI VM onto VLAN 30, each with a backup first, a static lease, least-privilege rules per real client (SSH from admin hosts only, metrics from the monitoring server only), and every consumer of the old address found and repointed before calling it done.
- **Proved, not assumed:** a throwaway container on each VLAN got an address, reached the internet and resolved names, and on the IoT VLAN was refused by the rest of the network.
- **Dedicated business host:** the shared Docker host was right-sized from measured use, which freed the memory for a separate, hardened business host (key-only SSH, host firewall plus a guard for Docker-published ports, automatic security updates, monitoring from day one).

## Nothing admin-facing on the internet

- Only ports 80 and 443 are forwarded, to the reverse proxy. Admin interfaces (hypervisor, NAS, proxy, Docker UI, monitoring, backup server) answer only the LAN and the VPN, enforced by an access list and split-horizon DNS so they also work from inside.
- Business sites and the password vault accept traffic only from Cloudflare's ranges and the LAN, so the origin cannot be reached around the CDN.
- The VPN uses a least-privilege policy with built-in tests that must pass before it saves. When the cloud server was retired, its tag, policy tests, NAT rule, static route, deploy scripts and keys were all found and removed so nothing points at an address someone else may own next.
- Services that never needed the network were closed (an unauthenticated Docker remote API, an MQTT broker now reachable only by its one real client, unused listeners on the backup server).
- Secrets never go in git. Repos are secret-scanned, and one dead token found in history was proven inactive and scrubbed from every commit.

## DNS

- Pi-hole with Unbound as a recursive resolver is the only DNS and DHCP server; each VLAN's router hands it out, so blocking and internal names work everywhere.
- Split-horizon DNS: public names resolve to the reverse proxy from inside, so the same address works at home and away.
- Threat-intelligence and DNS-over-HTTPS bypass blocklists stop devices from sidestepping it.
