#!/usr/bin/env bash
# Seed the deployed realm with one complete demo election on the testnet.
#
# All seeded wallets are throwaway demo keys, labelled as demo wallets in the
# organisation name. They are not real voters and must never be counted as
# users. Their keys live in $KEYHOME, outside the repo, with an empty password.
#
# Usage:
#   NS=<deployer g1 address> scripts/seed-testnet.sh keys   # make 13 demo keys, print the officer address
#   (send test GNOT to the officer address, see the printed command)
#   NS=<deployer g1 address> scripts/seed-testnet.sh run    # fund voters, run the election (about 20 min)
#
# Environment: CHAINID (onyx-1), REMOTE (Onyx RPC), VOTER_FUND (per voter),
# GAS_FEE, GAS_WANTED, OFFICER_MIN (balance needed to start, in ugnot),
# ORG_EXISTS=1 (reuse the demo organisation), REALM_SUFFIX (for example /v2),
# and the window lengths LEAD NOM GAP VOTE REVEAL in seconds.

cd "$(dirname "$0")/.."
export CHAINID=${CHAINID:-onyx-1}
export REMOTE=${REMOTE:-https://rpc.onyx.testnets.gno.land:443}
export KEYHOME=${KEYHOME:-$HOME/.chapter-keys-onyx}
export OUT=${OUT:-./demo-output/onyx}
: "${NS:?set NS to the deployer address that owns the realm}"
export REALM="gno.land/r/$NS/chapter${REALM_SUFFIX:-}"
source scripts/lib.sh
source scripts/election.sh

OFFICER=demo-officer
VOTERS=$(for i in $(seq -w 1 12); do printf 'demo-v%s ' "$i"; done)
VOTER_FUND=${VOTER_FUND:-2000000ugnot}

case ${1:-} in
keys)
  for k in $OFFICER $VOTERS; do new_key "$k"; done
  echo "Demo officer address: $(key_addr $OFFICER)"
  echo "Send it about 40 GNOT of test funds from your funded key, for example:"
  echo "  gnokey maketx send -send 40000000ugnot -to $(key_addr $OFFICER) -gas-fee 20000ugnot -gas-wanted 2000000 -broadcast -chainid $CHAINID -remote $REMOTE <your-key>"
  ;;
run)
  # One election costs the officer about 4.5 GNOT of storage deposit and fees,
  # plus the voter funding below. Stop early rather than run dry half way.
  need=${OFFICER_MIN:-5000000}
  have=$(balance "$(key_addr $OFFICER)")
  if [ "$have" -lt "$need" ]; then
    die "the demo officer has ${have}ugnot and needs at least ${need}ugnot; send it test GNOT (see: $0 keys)"
  fi
  want=${VOTER_FUND%ugnot}
  for v in $VOTERS; do
    # Skip voters funded by an earlier, interrupted run.
    if [ "$(balance "$(key_addr "$v")")" -ge "$want" ]; then log "$v already funded"; continue; fi
    log "funding $v with $VOTER_FUND"
    fund "$OFFICER" "$(key_addr "$v")" "$VOTER_FUND"
  done
  mkdir -p "$OUT"
  ORG=${ORG:-chapter-demo} ORG_NAME="Chapter Demo Union (demo wallets, not real voters)" OFFICE=${OFFICE:-class-rep} \
    LEAD=${LEAD:-60} NOM=${NOM:-300} GAP=${GAP:-30} VOTE=${VOTE:-300} REVEAL=${REVEAL:-300} QUORUM=${QUORUM:-6} \
    run_election 2>&1 | tee "$OUT/seed.log"
  ;;
*)
  sed -n '2,15p' "$0"; exit 1 ;;
esac
