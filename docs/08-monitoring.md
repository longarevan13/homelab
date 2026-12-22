# 08 Monitoring and alerting

The lab tells me when something is wrong before anyone in the house notices.

| Part | Job |
|---|---|
| Prometheus | Scrapes every node, Docker host, the home automation VM, DNS and the hypervisor API; a blackbox check probes every reverse-proxy host automatically |
| Alert rules | Host down, disk space, disk health (SMART on every SSD), certificate expiry, site down, backup age, off-site age, and any guest with no backup at all |
| Alertmanager | Everything to the household dashboard; critical alerts to phone push and email every 3 hours; warnings as a daily email |
| Grafana | Dashboards, including a backup overview and a wall display |
| Uptime Kuma | Website checks and push monitors for scheduled jobs |
| Job webhooks | Backup and hypervisor jobs report through Alertmanager, because the ISP blocks outbound mail from the house |

## Principles

- **Alert on absence, not just failure.** Every job writes a success timestamp; a missing or zero timestamp is an alert.
- **Prove the alert.** New alert paths are tested by forcing a failure and watching it arrive on the phone.
- **Monitoring from day one.** Anything new is added to monitoring as part of building it, not afterwards.
