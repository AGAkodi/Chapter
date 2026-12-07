package chapter

import (
	"chain"
	"time"

	el "gno.land/p/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/electionlogic"
)

// Commit stores a sealed vote: hex(sha256(canonical)), where canonical is
// chapter/v1|<org>|<electionID>|<voter>|<candidate>|<salt>.
// A voter may replace their sealed vote until voting closes.
func Commit(cur realm, orgSlug, electionID, commitment string) {
	if !cur.IsCurrent() {
		panic(ErrNotCurrent)
	}
	prev := cur.Previous()
	caller := prev.Address()
	if !prev.IsUser() {
		panic(ErrOnlyUsers)
	}

	e := mustElection(orgSlug, electionID)
	now := time.Now().Unix()
	assertNotCancelled(e)
	if !e.roll.Has(caller.String()) {
		panic(ErrNotOnRoll)
	}
	if phaseOf(e, now) != el.PhaseVoting {
		panic(ErrVotingClosed)
	}
	if !el.IsCommitmentFormat(commitment) {
		panic(ErrBadCommitment)
	}
	if freezeRoll(e, now) {
		emitFrozen(e)
	}
	replaced := e.commitments.Set(caller.String(), commitment)
	kind := "new"
	if replaced {
		kind = "replaced"
	}
	chain.Emit("VoteSealed", "org", orgSlug, "election", electionID, "voter", caller.String(), "kind", kind)
}

// Reveal opens a sealed vote. The contract rebuilds the commitment from the
// caller's address, the candidate and the salt, and compares it with the
// stored one. Only a matching, first reveal for a real candidate is counted.
func Reveal(cur realm, orgSlug, electionID string, candidateAddr address, salt string) {
	if !cur.IsCurrent() {
		panic(ErrNotCurrent)
	}
	prev := cur.Previous()
	caller := prev.Address()
	if !prev.IsUser() {
		panic(ErrOnlyUsers)
	}

	e := mustElection(orgSlug, electionID)
	now := time.Now().Unix()
	assertNotCancelled(e)
	if !e.roll.Has(caller.String()) {
		panic(ErrNotOnRoll)
	}
	if phaseOf(e, now) != el.PhaseReveal {
		panic(ErrRevealClosed)
	}
	v := e.commitments.Get(caller.String())
	if v == nil {
		panic(ErrNoSealedVote)
	}
	if e.revealed.Has(caller.String()) {
		panic(ErrAlreadyRevealed)
	}
	if err := el.ValidateSalt(salt); err != nil {
		panic(err.Error())
	}
	want := el.Commitment(orgSlug, electionID, caller.String(), candidateAddr.String(), salt)
	if want != v.(string) {
		panic(ErrRevealMismatch)
	}
	cv := e.counts.Get(candidateAddr.String())
	if cv == nil {
		panic(ErrNotCandidate)
	}
	if freezeRoll(e, now) {
		emitFrozen(e)
	}
	e.revealed.Set(caller.String(), candidateAddr.String())
	e.counts.Set(candidateAddr.String(), cv.(int)+1)
	chain.Emit("VoteOpened", "org", orgSlug, "election", electionID, "voter", caller.String(), "candidate", candidateAddr.String())
}
