#!/usr/bin/env bash
# Deploy p/electionlogic and r/chapter under the deployer's own namespace.
#
# Usage:
#   scripts/redeploy.sh <key-name> <key-address>            # simulate only (default)
#   MODE=deploy scripts/redeploy.sh <key-name> <key-address> # real deploy
#   STEP=p or STEP=r                                        # one package only
#   REALM_SUFFIX=/v2                                        # realm at chapter/v2
#
# Environment: CHAINID, REMOTE (default onyx-1 and the Onyx RPC), KEYHOME
# (default: gnokey's own keybase), GAS_WANTED_P, GAS_WANTED_R, GAS_FEE_P,
# GAS_FEE_R, MAX_DEPOSIT. gnokey asks for the key's password; this script
# never reads or stores it.
#
# The repo uses the gnodev devtest address as a placeholder namespace. This
# script copies both packages to a temp folder, swaps in <key-address>, drops
# test files, and runs addpkg for the pure package first, then the realm.

set -euo pipefail
cd "$(dirname "$0")/.."

KEY=${1:?key name}
ADDR=${2:?key address (g1...)}
MODE=${MODE:-simulate}
CHAINID=${CHAINID:-onyx-1}
REMOTE=${REMOTE:-https://rpc.onyx.testnets.gno.land:443}
PLACEHOLDER=g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5
GAS_WANTED_P=${GAS_WANTED_P:-25000000}
GAS_FEE_P=${GAS_FEE_P:-25000ugnot}
GAS_WANTED_R=${GAS_WANTED_R:-70000000}
GAS_FEE_R=${GAS_FEE_R:-70000ugnot}

case $ADDR in g1*) ;; *) echo "address must start with g1" >&2; exit 1 ;; esac

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/p" "$STAGE/r"
cp -r p/electionlogic "$STAGE/p/"
cp -r r/chapter "$STAGE/r/"
rm -rf "$STAGE/r/chapter/filetests"
find "$STAGE" -name '*_test.gno' -delete
grep -rl "$PLACEHOLDER" "$STAGE" | xargs sed -i "s/$PLACEHOLDER/$ADDR/g"

PKG="gno.land/p/$ADDR/electionlogic"
# Packages on chain cannot be replaced. A changed realm goes to a new path:
# REALM_SUFFIX=/v2 deploys gno.land/r/<addr>/chapter/v2 (package name stays
# chapter, as Gno ignores a /vN suffix).
REALM="gno.land/r/$ADDR/chapter${REALM_SUFFIX:-}"
sed -i "s#^module = .*#module = \"$REALM\"#" "$STAGE/r/chapter/gnomod.toml"

home=()
[ -n "${KEYHOME:-}" ] && home=(-home "$KEYHOME")
deposit=()
[ -n "${MAX_DEPOSIT:-}" ] && deposit=(-max-deposit "$MAX_DEPOSIT")
sim=(-simulate only)
[ "$MODE" = deploy ] && sim=()

addpkg() { # path dir gas-wanted gas-fee
  echo "== addpkg $1 ($MODE)"
  gnokey maketx addpkg -pkgpath "$1" -pkgdir "$2" \
    -gas-wanted "$3" -gas-fee "$4" "${deposit[@]}" "${sim[@]}" \
    -broadcast -chainid "$CHAINID" -remote "$REMOTE" "${home[@]}" ${PASS_STDIN:+-insecure-password-stdin} "$KEY"
}

run() { # path dir gas-wanted gas-fee
  if [ -n "${PASS_STDIN:-}" ]; then printf '\n' | addpkg "$@"; else addpkg "$@"; fi
}

# STEP=p or STEP=r runs one package. The realm cannot be simulated before the
# pure package it imports exists on the chain, so a first simulation is STEP=p.
STEP=${STEP:-all}
if [ "$STEP" != r ]; then
  run "$PKG" "$STAGE/p/electionlogic" "$GAS_WANTED_P" "$GAS_FEE_P"
fi
if [ "$STEP" = all ] && [ "$MODE" != deploy ]; then
  echo "== Simulated the pure package only. The realm imports it, so simulate the"
  echo "== realm after the real package deploy: STEP=r $0 $KEY $ADDR"
  exit 0
fi
if [ "$STEP" = all ]; then
  echo "== waiting 10 s for the chain to enable $PKG"
  sleep 10
fi
if [ "$STEP" != p ]; then
  run "$REALM" "$STAGE/r/chapter" "$GAS_WANTED_R" "$GAS_FEE_R"
fi

echo "== realm path: $REALM"
echo "== check: gnokey query vm/qrender -data \"$REALM:\" -remote $REMOTE"
echo "== helper: set realmPath in web/chapter.js to $REALM"
