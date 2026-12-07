#!/usr/bin/env bash
# Local end-to-end run against gnodev.
#
# Starts gnodev with both packages, funds throwaway keys at genesis, runs one
# complete election (org, 6 voters, 3 candidates, seal, open, certify), checks
# that four attacks are refused, then stops gnodev. Takes about 5 minutes.
#
# Usage: scripts/e2e-local.sh
# Needs gnodev, gnokey, curl and sha256sum on PATH.

cd "$(dirname "$0")/.."
export KEYHOME=${KEYHOME:-$HOME/.chapter-keys-local}
export OUT=${OUT:-./demo-output/local}
source scripts/lib.sh
source scripts/election.sh

OFFICER=officer
VOTERS="v1 v2 v3 v4 v5 v6"
for k in $OFFICER $VOTERS; do new_key "$k"; done

accounts=()
for k in $OFFICER $VOTERS; do accounts+=(-add-account "$(key_addr "$k")=100000000000ugnot"); done

mkdir -p "$OUT"
log "starting gnodev (log in $OUT/gnodev.log)"
gnodev -no-watch -empty-blocks "${accounts[@]}" ./p/electionlogic ./r/chapter >"$OUT/gnodev.log" 2>&1 &
GNODEV=$!
trap 'kill $GNODEV 2>/dev/null || true' EXIT

for _ in $(seq 1 120); do
  curl -fsS "http://$REMOTE/status" >/dev/null 2>&1 && break
  sleep 2
done
curl -fsS "http://$REMOTE/status" >/dev/null || die "gnodev did not start"
# Packages load lazily; a query makes sure the realm is there.
for _ in $(seq 1 30); do render "" >/dev/null 2>&1 && break; sleep 2; done

ORG=demo-union ORG_NAME="Demo Union (demo wallets, not real voters)" OFFICE=class-rep \
  LEAD=${LEAD:-20} NOM=${NOM:-45} GAP=${GAP:-5} VOTE=${VOTE:-60} REVEAL=${REVEAL:-60} QUORUM=3 \
  run_election

render "org/demo-union/e/$ID" >"$OUT/election-page.md"
log "election page saved to $OUT/election-page.md"
log "E2E PASSED"

if [ -n "${KEEP:-}" ]; then
  log "KEEP is set: gnodev stays up at http://127.0.0.1:8888 until you stop this script"
  wait "$GNODEV"
fi
