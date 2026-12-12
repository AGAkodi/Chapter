#!/usr/bin/env bash
# Shared helpers for the Chapter scripts. Source it, do not run it.
#
# Keys made by these scripts are throwaway demo keys. They live in $KEYHOME,
# outside the repo, with an empty password. Their mnemonics are discarded and
# never printed. Never put a real key in $KEYHOME.

set -euo pipefail

# Address used as the namespace in the repo's gnomod.toml files and imports.
# It is the gnodev devtest address. redeploy.sh swaps it for the real deployer.
PLACEHOLDER=g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5

CHAINID=${CHAINID:-dev}
REMOTE=${REMOTE:-127.0.0.1:26657}
KEYHOME=${KEYHOME:-$HOME/.chapter-keys}
GAS_FEE=${GAS_FEE:-20000ugnot}
GAS_WANTED=${GAS_WANTED:-20000000}
NS=${NS:-$PLACEHOLDER}
REALM=${REALM:-gno.land/r/$NS/chapter}
OUT=${OUT:-./demo-output}

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

log() { printf '== %s\n' "$*" >&2; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

# new_key NAME: create a throwaway key in $KEYHOME if it does not exist.
new_key() {
  mkdir -p "$KEYHOME"
  local list
  list=$(gnokey list -home "$KEYHOME" 2>/dev/null || true)
  if grep -Eq "^[0-9]+\. $1 " <<<"$list"; then
    return 0
  fi
  # Empty password twice. All output is discarded so the mnemonic is never shown.
  printf '\n\n' | gnokey add -home "$KEYHOME" -insecure-password-stdin -quiet "$1" >/dev/null 2>&1 \
    || die "could not create key $1"
}

# key_addr NAME: print the address of a key in $KEYHOME.
key_addr() {
  local list
  list=$(gnokey list -home "$KEYHOME")
  grep -E "^[0-9]+\. $1 " <<<"$list" | grep -oE 'g1[0-9a-z]{38}' | sed -n 1p
}

# tx KEY SUBCOMMAND ARGS...: sign with a $KEYHOME key and broadcast.
# The testnet RPC drops connections now and then. A dropped connection is
# retried. If it dropped after the broadcast, the first attempt may have been
# applied, so a retry refused with one of the realm's "already" messages
# counts as success. Every Chapter call is safe to repeat in this way: a
# repeated Commit sends the same commitment again.
tx() {
  local key=$1; shift
  local out rc try dropped=
  for try in 1 2 3 4 5 6; do
    rc=0
    out=$(printf '\n' | gnokey maketx "$@" \
      -gas-fee "$GAS_FEE" -gas-wanted "$GAS_WANTED" \
      -broadcast -chainid "$CHAINID" -remote "$REMOTE" \
      -insecure-password-stdin -home "$KEYHOME" "$key" 2>&1) || rc=$?
    if [ $rc -ne 0 ] && grep -qE 'unable to send request|context deadline exceeded|50[234]' <<<"$out"; then
      dropped=1
      log "connection dropped, retrying ($try)"
      sleep $((try * 5))
      continue
    fi
    # After a drop, the first attempt may still be waiting in the mempool, so
    # this attempt reused its sequence number. Wait for it and try again.
    if [ $rc -ne 0 ] && [ -n "$dropped" ] && grep -q 'signature verification failed' <<<"$out"; then
      log "earlier attempt still pending, waiting ($try)"
      sleep 10
      continue
    fi
    if [ $rc -ne 0 ] && [ -n "$dropped" ] && [ -z "${EXPECTING_FAILURE:-}" ] && grep -qE 'already (a candidate|attested|on the roll|certified)|vote already opened|organisation already exists' <<<"$out"; then
      log "an earlier attempt went through"
      rc=0
    fi
    break
  done
  printf '%s\n' "$out"
  return $rc
}

# query ARGS...: gnokey query with retries (reads are always safe to repeat).
query() {
  local try out
  for try in 1 2 3 4 5; do
    if out=$(gnokey query "$@" -remote "$REMOTE" 2>&1); then printf '%s\n' "$out"; return 0; fi
    sleep $((try * 3))
  done
  printf '%s\n' "$out" >&2
  return 1
}

# balance ADDR: ugnot balance as a number.
balance() {
  query "bank/balances/$1" | grep -oE '[0-9]+ugnot' | grep -oE '[0-9]+' || echo 0
}

# call KEY FUNC ARGS...: call a realm function, one -args flag per argument.
call() {
  local key=$1 fn=$2; shift 2
  local a=()
  for x in "$@"; do a+=(-args "$x"); done
  local out rc=0
  out=$(tx "$key" call -pkgpath "$REALM" -func "$fn" "${a[@]}" 2>&1) || rc=$?
  printf '%s\n' "$out"
  [ $rc -eq 0 ] || printf '== %s failed:\n%s\n' "$fn" "$out" >&2
  if [ $rc -eq 0 ]; then
    # Keep gas used and storage delta per call for the README table.
    local gas bytes
    gas=$(grep -oE 'GAS USED: *[0-9]+' <<<"$out" | grep -oE '[0-9]+' || true)
    bytes=$(grep -oE 'STORAGE DELTA: *-?[0-9]+' <<<"$out" | grep -oE -- '-?[0-9]+' || true)
    mkdir -p "$OUT"
    printf '%s %s %s\n' "$fn" "$gas" "$bytes" >>"$OUT/gas.txt"
  fi
  return $rc
}

# expect_fail NAME MESSAGE KEY FUNC ARGS...: the call must fail with MESSAGE.
# The full output is kept in $OUT/NAME.txt for the demo video.
expect_fail() {
  local name=$1 msg=$2; shift 2
  # An "already ..." refusal is the answer we want here, so tx must not read
  # it as proof that a dropped earlier attempt went through.
  local EXPECTING_FAILURE=1
  mkdir -p "$OUT"
  if call "$@" >"$OUT/$name.txt" 2>&1; then
    die "$name: the call succeeded but should have failed"
  fi
  grep -qF "$msg" "$OUT/$name.txt" || { cat "$OUT/$name.txt" >&2; die "$name: expected '$msg'"; }
  log "refused as expected ($name): $msg"
}

# fund FROM TO AMOUNT: send ugnot from a $KEYHOME key.
fund() {
  tx "$1" send -send "$3" -to "$2" >/dev/null
}

# commitment ORG ID VOTER CANDIDATE SALT: same format as electionlogic.Canonical.
commitment() {
  printf 'chapter/v1|%s|%s|%s|%s|%s' "$1" "$2" "$3" "$4" "$5" | sha256sum | cut -d' ' -f1
}

# new_salt: 24 random characters from [A-Za-z0-9].
new_salt() {
  # Read a fixed amount first so no pipe is cut short (pipefail).
  head -c 1024 /dev/urandom | LC_ALL=C tr -dc 'A-Za-z0-9' | cut -c1-24
}

# block_time: the latest block time as unix seconds, from the node.
block_time() {
  local url=$REMOTE
  case $url in http*) ;; *) url="http://$url" ;; esac
  local t
  t=$(curl -fsS --retry 5 --retry-delay 3 --retry-all-errors "$url/status" | grep -oE '"latest_block_time": *"[^"]+"' | cut -d'"' -f4)
  date -d "$t" +%s
}

# wait_until UNIX: wait until the chain's block time passes UNIX.
wait_until() {
  log "waiting for block time $1"
  # A few seconds past the target, so the next block is surely inside the window.
  while [ "$(block_time)" -lt "$(($1 + 3))" ]; do sleep 3; done
}

# render PATH: print the Render output for a realm path.
render() {
  query vm/qrender -data "$REALM:$1"
}
