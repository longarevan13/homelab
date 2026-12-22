# 11 Automation and documentation

## AI-assisted operations, with guardrails

I run the lab with Claude as an operator through **proxmox-mcp**, a Node.js [Model Context Protocol](https://modelcontextprotocol.io) server I maintain (about 90 tools across Proxmox, Docker, TrueNAS, Pi-hole, Home Assistant, backups and GitHub). The guardrails are the interesting part:

- A written rulebook: explain before changing, back up first, ask before anything in production, DNS, firewall or anything irreversible, verify after.
- The server only answers an allow-list of clients, its self-backup can only write one repo after a secret scan, and the household dashboard's own "fix it" button goes through a separate least-privilege service with four allow-listed actions and unit tests.
- Credentials are always entered by me, never by the assistant. When a key appeared in a tool log once, it was discarded unused and regenerated.
- Every completed task is logged with the evidence and mapped to the equivalent work in my day job.

## Change management

Every change follows the same steps, whether it is a firewall rule or a container update:

1. **Explain first:** what, why, what could break, how to roll back, in one plain paragraph.
2. **Back up first,** and name the backup in the change record.
3. **Dev before prod** for anything in the business tier, through pull requests.
4. **Verify after,** with evidence (a port scan, a log line, a Grafana panel, a browser check), not "the command ran".
5. **Record it:** a dated changelog with every backup file name and rollback command.

Application changes go through pull requests with CI and path-based PR gates; outside contributors work from forks with read-only access. See **[06 App delivery pipeline](06-app-delivery-pipeline.md)**. Production deploys of the business site go through a server-side two-person gate: **[two-person-deploy-gate](https://github.com/longarevan13/two-person-deploy-gate)**. It refuses any release that is not a reviewed, approved merge into `main` by someone other than the author, verifies checksums, health-checks and rolls back automatically, with a 27-check test suite against a mock GitHub API.

## Documentation as code

- One documentation set, not a pile of documents: a single US Letter reference (chapters 00 Introduction to 13 Glossary, a runbook for every service inside its chapter) and a companion inventory spreadsheet. This public repository follows the same chapter numbers.
- Built from code in the private infrastructure repo: hand-written current-state chapters plus tables generated from live state, so the inventory can never drift from the servers.
- Every week a collector records the live state of every node, VM, container, share, proxy host, DNS record and backup job, diffs it against last week, and the set is rebuilt in a network-less container and replaced in place. Only one copy ever exists; earlier editions live in filesystem snapshots.
