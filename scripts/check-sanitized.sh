#!/usr/bin/env bash
# Fails if the repo contains data that should not be public.
# Usage: scripts/check-sanitized.sh [extra-denylist-file]
# The optional denylist file (one literal or regex per line) holds real names and
# domains. Keep it outside this repo.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

fail=0
files=$(git ls-files | grep -v '^scripts/check-sanitized.sh$')

check() {
  local label="$1" pattern="$2"
  local hits
  hits=$(echo "$files" | xargs -r grep -nIE -- "$pattern" || true)
  if [ -n "$hits" ]; then
    echo "FAIL: $label"; echo "$hits"; echo; fail=1
  fi
}

ipv4_hits=$(echo "$files" | xargs -r grep -nIE -- '\b([0-9]{1,3}\.){3}[0-9]{1,3}\b' | grep -vE '\b127\.0\.0\.1\b' || true)
if [ -n "$ipv4_hits" ]; then
  echo "FAIL: IPv4 address (loopback allowed)"; echo "$ipv4_hits"; echo; fail=1
fi
check "IPv4 CIDR"           '\b([0-9]{1,3}\.){1,3}[0-9]{1,3}/[0-9]{1,2}\b'
check "MAC address"         '\b([0-9A-Fa-f]{2}[:-]){2,5}[0-9A-Fa-f]{2}\b'
check "Email address"       '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
check "Private key"         'BEGIN [A-Z ]*PRIVATE KEY'
check "GitHub token"        '\b(ghp|gho|ghu|ghs|ghr|github_pat)_[A-Za-z0-9_]{20,}'
check "Cloud or API key"    '\b(AKIA[0-9A-Z]{16}|AIza[0-9A-Za-z_-]{35}|xox[abprs]-[A-Za-z0-9-]+|sk-[A-Za-z0-9]{20,})'
check "Proxmox API token"   'PVEAPIToken'
check "JWT"                 'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.'
check "Em or en dash"       "$(printf '\342\200\224|\342\200\223')"

# Domains: anything that looks like a hostname with a public TLD, minus an allowlist.
allow='(github\.com|ghcr\.io|example\.(com|org|net)|mermaid)'
domain_hits=$(echo "$files" | xargs -r grep -noIE -- '\b[a-z0-9-]+(\.[a-z0-9-]+)*\.(com|net|org|io|dev|app|cloud|xyz|me|co|us|info)\b' \
  | grep -vE "$allow" || true)
if [ -n "$domain_hits" ]; then
  echo "FAIL: Domain name"; echo "$domain_hits"; echo; fail=1
fi

if [ "${1:-}" != "" ] && [ -f "$1" ]; then
  while IFS= read -r term; do
    [ -z "$term" ] && continue
    case "$term" in \#*) continue;; esac
    check "Denylist term" "$term"
  done < "$1"
fi

if [ "$fail" -ne 0 ]; then
  echo "Sanitization check failed."; exit 1
fi
echo "Sanitization check passed."
