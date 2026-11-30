# Change process

The same discipline I use at work, scaled down to one person.

## Before a change

1. **Explain it.** One short paragraph: what changes, why, what could break, and how to roll back.
2. **Classify it.** Home and dev changes can go ahead and be reported after. Business production, deletions, DNS, DHCP, proxy, firewall, router, shares and cluster membership need an explicit yes first.
3. **Back up first.** Config files are copied to `<file>.bak-YYYYMMDD-<reason>` before editing, and the backup name is recorded. Guests get a snapshot before patching.

## Making it

- **Dev before prod.** Site and app changes land on a dev copy, are checked in a browser, then promoted.
- **Promote what was tested.** Production gets the same image that passed on dev, retagged, never a fresh build.
- **One variable at a time** when troubleshooting, and stop after two identical failures to rethink instead of retrying.

## After a change

- **Verify it** with evidence: a browser check, a port scan, a log line, a Grafana panel, or a DNS query.
- **Log it.** Every change goes in a changelog with its backup name and rollback steps. The infrastructure map is updated so it always matches live state, and live state wins when they disagree.
- **Record the skill.** One line per finished task in a skills log: date, what, the workplace equivalent, skills, evidence. That log feeds [Skills](skills.md).

## Two-person rule for production deploys

For business production, an automated contributor can push to dev, but a human reviews, a second reviewer checks the diff, and only then is it promoted. I am building this as a standalone deploy gate project.
