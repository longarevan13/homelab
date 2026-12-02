# Case study: moving a small web app from the cloud to a homelab

December 2026. A real migration I ran end to end, written up without names, addresses or account details.

## The short version

A multiplayer web app I built (a virtual tabletop for tabletop RPG groups) ran in the public cloud for a few months. I decided to stop offering it publicly and keep it running for a fixed group of friends. I moved it onto my Proxmox homelab, locked it down to an allowlist enforced on the server, proved the data and every uploaded file arrived intact, cut DNS over, and shut down the paid cloud resources.

| | Before | After |
|---|---|---|
| Compute | 1 cloud VM (1 vCPU, 2 GB) | Docker containers on an existing homelab VM |
| File storage | S3-compatible object storage | Local disk, backed up nightly to a NAS |
| Database backups | Nightly to object storage | Nightly to the NAS, restore tested |
| Edge | CDN/DNS proxy, origin locked to CDN IP ranges | Same CDN, now in front of a home reverse proxy with the same lock |
| Who can use it | Anyone could sign up | 9 allowlisted accounts, checked on the server |
| Monthly cloud bill | about $12.50 | $0 |

## Starting point

- **App:** a React single-page app served by nginx, with a PocketBase backend (Go, SQLite, realtime over server-sent events) and JavaScript server hooks.
- **Cloud VM:** ran nginx and PocketBase in Docker Compose. The web ports only accepted traffic from the CDN's published IP ranges (host firewall plus a rule in the Docker chain).
- **Object storage:** user uploads (map images, tokens, character sheets) and the nightly database backups.
- **Other services:** transactional email over SMTP, a payment processor with webhooks, and a bot check on signup and login.
- **Homelab:** three Proxmox nodes, a NAS, Nginx Proxy Manager in an LXC container, and a Docker VM. My other public site already ran there behind the same CDN.

## Constraints I set myself

- Every change goes to a dev copy first and gets verified in a browser before it reaches the live copy.
- Gates between phases. Nothing moves to the next phase without an explicit go-ahead.
- Deactivate, don't delete: blocked accounts, payment webhooks and marketing jobs were switched off, not removed.
- Secrets never go through chat or into git. Where a secret had to be created, the owner typed it in directly.
- Say what was verified by running it versus only read.

## Phase 0: discovery

Before touching anything I inventoried what was actually running and what it cost:

- billing on each provider
- storage bucket sizes and object counts
- webhooks
- DNS records
- scheduled jobs
- the user table

A few findings changed the plan:

- **No real revenue.** The payment account had zero subscriptions and zero charges ever, so turning billing off lost nothing. The payment account was shared with another business, so it stayed open; only this app's webhooks were disabled.
- **Two account classes.** 11 accounts belonged to friends, and about 145 others had signed up publicly. The plan had to handle both without deleting anyone.
- **The database encrypts its own settings with a key held in an env var.** The new instance needed that exact key or every stored setting would be unreadable.

## Phase 1: access control, built and tested on dev

The app had to stay usable for friends while being closed to everyone else, and hiding buttons in the UI does nothing for that. So the allowlist lives on the server:

- **Allowlist and settings in the database,** editable from the app's admin screen, so changing who has access needs no redeploy.
- **One decision function** returns allow, window (signed in only to export or delete their data) or deny for a given account.
- **Enforced at every entry point:**
  - auth, including login, token refresh and guest session resume
  - a router middleware that checks every API path
  - realtime message delivery, so a blocked account stops receiving live updates even with an open connection
  - record creation for campaign membership
  - outgoing mail
- **Password reset and verification requests from blocked accounts** answer exactly like an unknown email (204, nothing sent), so the response does not reveal who is blocked.
- **A private-mode build** of the frontend swaps in noindex tags, writes a disallow-all `robots.txt` and drops the sitemap. The public landing page became a short "this has been taken down" notice with the legal pages still linked.

An automated test suite of 69 checks ran against a throwaway PocketBase container. It covered:
- allowed and blocked logins, token refresh and direct API calls
- realtime delivery
- new signups
- the admin endpoints

It caught a real bug before anything shipped. Constants declared at file scope in a hook file were not visible inside handlers, because each handler runs in its own JS runtime, so blocked requests came back as 400 errors instead of 403. Moving the constants into the shared module fixed it.

## Phase 2: the live instance on the homelab

- **Kept apart from dev in every way:**
  - its own Compose project, network and container names
  - its own data directory and env file
  - its own copy of the hooks and migrations

  Dev can never email a real user or touch live data.
- **Consistent database copy.** The owner ran a short export on the cloud VM: a consistent copy of both SQLite files, the local upload folder and the env file, packed with a SHA-256 checksum. The checksum matched on both ends. `PRAGMA integrity_check` passed on both databases.
- **First start with no internet route.** The new PocketBase came up on an internal-only Docker network. I confirmed the encryption key decrypted the settings, then turned off SMTP and the object-storage backends before the instance could reach anything outside.
- **Getting the files without storage credentials.** The app serves uploads through its own public file API, and none of the needed file fields were marked protected. So instead of creating a storage access key, I computed the exact list of files the database referenced (215) and downloaded each one through the app's own URLs, recording a SHA-256 for each. Then the new instance served every file back and I compared hashes. 213 matched. The other 2 already returned 404 in production, so they were broken references from before the move, not losses from it.
- **Restore test.** I restored the newest NAS archive into a throwaway PocketBase on its own isolated network. Every collection count matched the live copy, the settings decrypted, and all 213 files were served identical. Then I removed the throwaway copy.
- **Nightly backups.** The homelab's existing nightly job already took SQLite-consistent copies of every PocketBase database it found. I added the new instance's folder, so uploads, site files and config are archived too. A one-off migration folder that still held the old env file was excluded.

## Phase 3: cutover

1. **Final sync.** I stopped the cloud database for a few seconds to take a clean final copy, then started it again. I loaded the copy into the live instance, re-applied the settings on the isolated network, and downloaded the 14 files uploaded since the first copy. All 227 referenced files then matched.
2. **Reverse proxy.** A hand-written host config in Nginx Proxy Manager now points the domain at the new stack. It uses a CDN origin certificate and an allow list of the CDN's IP ranges plus the LAN. The app's own nginx trusts only the proxy's address when it reads the CDN's client-IP header, so per-visitor rate limits still work.
3. **DNS.** The apex and `www` became proxied CNAMEs to a dynamic DNS hostname, the same pattern my other public site uses. The record follows the home IP when it changes, and the CDN keeps the home IP from showing up in public DNS.
4. **Checked from outside the LAN, through the CDN:**
   - the landing page loads with `X-Robots-Tag: noindex`
   - the access config reports private mode and closed signup
   - the real bot-check key is served and the widget passes in a browser
   - uploads load
   - a login without a bot-check token is refused
5. **Cleanup.** The two payment webhooks pointing at this app were disabled, not deleted, so the processor stops retrying and sending failure notices.

## Phase 4: decommission

- **Cloud VM:** destroyed. Then I checked there were no leftover snapshots, volumes or reserved IPs, since those keep billing after the VM is gone.
- **Object storage:** all three buckets emptied and deleted. The pay-as-you-go storage plan was cancelled.
- **DNS:** removed the old A record for the VM. Repointed a legacy redirect hostname so it no longer depended on the VM, then confirmed its 301 redirect still worked.
- **Domain:** auto-renew turned off. It stays active until it expires next year.
- **Email:** removed from the app. There are only a handful of users and the home IP is dynamic, which the email provider's IP allowlist cannot follow. Password resets are now done by an admin with a small script that sets a new password and prints it once in the terminal. The login screen says so instead of promising a reset link.

## Results

- **Cost:** about $12.50 a month down to $0, apart from one partial-month charge for the VM.
- **Data:** the database copy passed SQLite integrity checks with checksums matching on both ends, and all 227 uploads were verified by hash.
- **Security posture:**
  - access enforced on the server at every entry point
  - origin reachable only through the CDN
  - no payment keys in the new instance
  - the admin dashboard not exposed on the public port
- **Recovery:** nightly archives on the NAS, with a restore actually run, not assumed.

## What I'd do differently

- **Plan the email decision first.** The dynamic home IP ruled out the provider's IP allowlist, and that decided the password-reset design. I found that out late.
- **Run the LAN test with a second user.** It was skipped under time pressure. The outside checks covered the important paths, but a two-person session would have exercised realtime sync on the new host before real users did.
- **Keep migration-only files out of the app folder from the start.** That way they never need excluding from backups.

## Tools

- Proxmox VE, Docker Compose, Nginx Proxy Manager, a TrueNAS share for backups
- PocketBase (SQLite), React with Vite, nginx
- A CDN/DNS proxy with origin certificates, and dynamic DNS
- Node and Python scripts for the checks: checksums, file reference audits, the restore test
