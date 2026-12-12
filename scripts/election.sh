#!/usr/bin/env bash
# run_election: one complete Chapter election, used by e2e-local.sh and
# seed-testnet.sh. Source lib.sh first.
#
# Inputs (environment):
#   ORG ORG_NAME OFFICE  organisation slug, display name, office slug
#   OFFICER              key name of the officer (not on the roll)
#   VOTERS               space-separated key names on the roll
#   CANDIDATES           how many of the first VOTERS stand (default 3)
#   LEAD NOM GAP VOTE REVEAL  window lengths in seconds
#   QUORUM               opened votes needed (default 3)
# The attack demonstrations run in the right phases and must all be refused.

run_election() {
  local lead=${LEAD:-30} nom=${NOM:-60} gap=${GAP:-10} vote=${VOTE:-60} reveal=${REVEAL:-60}
  local ncand=${CANDIDATES:-3} quorum=${QUORUM:-3}
  local voters=($VOTERS)
  local cands=("${voters[@]:0:$ncand}")
  local v a

  declare -A ADDR SALT CHOICE
  for v in "$OFFICER" "${voters[@]}"; do
    ADDR[$v]=$(key_addr "$v")
    [ -n "${ADDR[$v]}" ] || die "no address for key $v"
  done

  if [ -n "${ORG_EXISTS:-}" ]; then
    log "using existing organisation $ORG"
  else
    log "CreateOrg $ORG"
    call "$OFFICER" CreateOrg "$ORG" "$ORG_NAME" >/dev/null
  fi

  local now ns ne vs ve re
  now=$(block_time)
  ns=$((now + lead)); ne=$((ns + nom)); vs=$((ne + gap)); ve=$((vs + vote)); re=$((ve + reveal))
  log "CreateElection: nomination $ns, voting $vs to $ve, reveal until $re"
  local out
  out=$(call "$OFFICER" CreateElection "$ORG" "$OFFICE" "$ns" "$ne" "$vs" "$ve" "$re" "$quorum")
  ID=$(printf '%s\n' "$out" | grep -oE '^\("[0-9]+" string\)' | grep -oE '[0-9]+')
  [ -n "$ID" ] || { printf '%s\n' "$out" >&2; die "no election id in output"; }
  log "election id $ID"

  local list=""
  for v in "${voters[@]}"; do list="$list${list:+,}${ADDR[$v]}"; done
  log "AddVoters (${#voters[@]} addresses in one comma-separated argument)"
  call "$OFFICER" AddVoters "$ORG" "$ID" "$list" >/dev/null

  wait_until "$ns"
  log "FreezeRoll"
  call "$OFFICER" FreezeRoll "$ORG" "$ID" >/dev/null
  continue_election
}

# continue_election: everything after the roll is frozen. Reads ID, vs, ve, re
# and the voter keys; set them by hand (RESUME=1) to finish an interrupted run.
continue_election() {
  local ncand=${CANDIDATES:-3} voters=($VOTERS) v a
  local cands=("${voters[@]:0:$ncand}")
  if [ -n "${RESUME:-}" ]; then
    vs=$VS; ve=$VE; re=$RE
    declare -A ADDR SALT CHOICE
    for v in "$OFFICER" "${voters[@]}"; do ADDR[$v]=$(key_addr "$v"); done
  fi
  local hash
  hash=$(query vm/qeval -data "$REALM.RollHash(\"$ORG\",\"$ID\")" | grep -oE "[0-9a-f]{64}" | sed -n 1p)
  [ -n "$hash" ] || die "could not read the roll hash"
  log "roll hash $hash"

  # Attack: edit the roll after nomination opened.
  new_key intruder
  expect_fail attack-roll-edit "roll can only change before nomination starts" \
    "$OFFICER" AddVoters "$ORG" "$ID" "$(key_addr intruder)"

  # The officer adds each candidate with a name voters pick from. Names say
  # they are demo wallets, so nobody mistakes them for real people.
  local names=(Ada Ben Chi Dayo Efe Femi)
  local n=0
  for v in "${cands[@]}"; do
    log "AddCandidate $v"
    call "$OFFICER" AddCandidate "$ORG" "$ID" "${ADDR[$v]}" "Demo candidate ${names[$((n % 6))]} ($v)" >/dev/null
    call "$v" AttestRoll "$ORG" "$ID" "$hash" >/dev/null
    n=$((n + 1))
  done

  wait_until "$vs"
  local i=0
  for v in "${voters[@]}"; do
    # Spread the votes: candidate 0 gets the most, so the demo has a winner.
    case $((i % 5)) in 0|1|2) CHOICE[$v]=${cands[0]} ;; 3) CHOICE[$v]=${cands[1]} ;; *) CHOICE[$v]=${cands[$((ncand - 1))]} ;; esac
    SALT[$v]=$(new_salt)
    log "Commit $v"
    call "$v" Commit "$ORG" "$ID" "$(commitment "$ORG" "$ID" "${ADDR[$v]}" "${ADDR[${CHOICE[$v]}]}" "${SALT[$v]}")" >/dev/null
    i=$((i + 1))
  done

  # Attack: open a vote before voting closes.
  a=${voters[0]}
  expect_fail attack-reveal-early "reveal is not open" \
    "$a" Reveal "$ORG" "$ID" "${ADDR[${CHOICE[$a]}]}" "${SALT[$a]}"

  wait_until "$ve"
  # Attack: open with the wrong salt.
  expect_fail attack-wrong-salt "vote does not match the sealed hash" \
    "$a" Reveal "$ORG" "$ID" "${ADDR[${CHOICE[$a]}]}" "WrongSaltWrongSalt123"

  for v in "${voters[@]}"; do
    log "Reveal $v"
    call "$v" Reveal "$ORG" "$ID" "${ADDR[${CHOICE[$v]}]}" "${SALT[$v]}" >/dev/null
  done

  # Attack: open the same vote twice.
  expect_fail attack-double-reveal "vote already opened" \
    "$a" Reveal "$ORG" "$ID" "${ADDR[${CHOICE[$a]}]}" "${SALT[$a]}"

  # Attack: certify early.
  expect_fail attack-early-certify "result cannot be certified before the reveal deadline" \
    "${voters[1]}" Certify "$ORG" "$ID"

  wait_until "$re"
  log "Certify (by a voter: anyone may certify)"
  call "${voters[1]}" Certify "$ORG" "$ID" >"$OUT/certify.txt"
  cat "$OUT/certify.txt" >&2

  local holder
  holder=$(query vm/qeval -data "$REALM.OfficeHolder(\"$ORG\",\"$OFFICE\")")
  printf '%s\n' "$holder" | grep -qF "${ADDR[${cands[0]}]}" || { printf '%s\n' "$holder" >&2; die "office holder is not the expected winner"; }
  log "office holder is ${cands[0]} (${ADDR[${cands[0]}]}), as expected"
}
