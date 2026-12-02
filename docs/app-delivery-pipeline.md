# App delivery pipeline

How code for the business's web apps (the company site and NerdLab, a browser-based tabletop game app) gets from a branch to production, with humans and AI agents contributing safely on a free GitHub plan.

## Where things run

```mermaid
flowchart LR
  users([Users]) --> cf["Cloudflare<br/>proxied, Full strict TLS"]
  cf -->|"web ports open to<br/>Cloudflare ranges only"| droplet["Cloud droplet<br/>nginx + PocketBase<br/>last 5 releases kept"]
  droplet --> r2[("Object storage<br/>uploads + nightly DB backups")]
  droplet --> mail[Transactional mail]

  subgraph lab[Homelab]
    dev["Dev stack<br/>frontend + backend"]
    deploy["Deploy script<br/>deploy-only SSH key"]
    mon[Prometheus]
  end

  deploy -->|"forced command,<br/>can only deploy"| droplet
  mon -.->|"metrics over VPN;<br/>droplet cannot dial in"| droplet
```

The company site's production runs in the homelab; NerdLab's runs on the droplet. Both follow the same flow.

## From branch to production

```mermaid
flowchart TD
  agent["AI contributor<br/>read-only on org repos,<br/>works in its own fork"] -->|fork PR| pr
  human["Maintainer<br/>branch in the org repo"] --> pr["Pull request into dev"]
  pr --> ci{"CI: install, test, build<br/>PR gates: protected paths,<br/>style and raw-HTML guards"}
  ci -->|fail| pr
  ci -->|"pass + human review"| merge[Merge to dev]
  merge --> devsite[Dev site]
  devsite --> review["Browser check +<br/>security and licensing review"]
  review --> gate{"Release gate<br/>second person approves"}
  gate -->|approved| prod["Release directory switch,<br/>checksum, health check,<br/>automatic rollback"]
```

## Guardrails without paid branch protection

GitHub does not enforce rulesets on private repos on the free plan, so the controls live elsewhere:

- **Least privilege by default:** outside contributors, including the AI agent, have read access only. Their fork's token can only write to the fork.
- **Fork PR workflows need approval** and run with no secrets and no write token.
- **PR gates** fail a pull request that touches protected paths (database migrations, server hooks, web server config, deploy scripts, package files) so those changes get an explicit review.
- **Source of truth is git.** In November 2026 the app's source was moved from a container on the dev host into the repo's `dev` branch (one PR replaced a stale snapshot, another normalized 462 style violations across 123 files), so a merged change can no longer be overwritten by a sync from a running container.
- **Production gate on the server:** [two-person-deploy-gate](https://github.com/longarevan13/two-person-deploy-gate) refuses any release that is not an approved merge into `main` by someone other than its author.
- **Deploy keys that can only deploy:** the production SSH key has a forced command; the old broad key was removed.
- **Backups first:** every release keeps the previous five; the database backs up nightly to object storage; dev data is in the homelab's encrypted backup chain.

## Planned

A self-hosted runner for automatic dev deploys, deliberately limited: it runs only on pushes to `dev` and manual runs (never on pull requests), has no Docker socket and no sudo, and cannot read the production deploy key.
