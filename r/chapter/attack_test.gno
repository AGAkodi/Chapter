package chapter

import (
	"strings"
	"testing"

	"gno.land/p/nt/uassert/v0"

	el "gno.land/p/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/electionlogic"
)

// Attack tests from brief.md section 13. Each asserts the exact panic
// message, and a panic reverts every state change of the call.

// votingFixture returns an election in Voting with candidates v0 and v1.
func votingFixture(cur realm, t *testing.T, slug string) fx {
	f := newElection(cur, t, slug, 4, false, 1)
	skipTo(f.tt.NominationStart)
	f.nominate(cur, f.voters[0])
	f.nominate(cur, f.voters[1])
	skipTo(f.tt.VotingStart)
	return f
}

func TestAttackCommitByNonMember(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "atk-nonmember")
	stranger := addr("stranger")
	h := el.Commitment(f.org, f.id, stranger.String(), f.voters[0].String(), saltFor(stranger))
	testing.SetRealm(testing.NewUserRealm(stranger))
	aborts(cur, t, ErrNotOnRoll, func() {
		Commit(cross(cur), f.org, f.id, h)
	})
	// Twice, to show that repetition changes nothing.
	testing.SetRealm(testing.NewUserRealm(stranger))
	aborts(cur, t, ErrNotOnRoll, func() {
		Commit(cross(cur), f.org, f.id, h)
	})
	uassert.Equal(t, 0, f.election().sealed)
}

func TestAttackCommitBeforeVotingOpens(cur realm, t *testing.T) {
	f := newElection(cur, t, "atk-early-commit", 3, true, 1)
	v := f.voters[0]
	h := el.Commitment(f.org, f.id, v.String(), v.String(), saltFor(v))
	testing.SetRealm(testing.NewUserRealm(v))
	aborts(cur, t, ErrVotingClosed, func() { Commit(cross(cur), f.org, f.id, h) }) // Draft
	skipTo(f.tt.NominationStart)
	f.nominate(cur, v)
	testing.SetRealm(testing.NewUserRealm(v))
	aborts(cur, t, ErrVotingClosed, func() { Commit(cross(cur), f.org, f.id, h) }) // Nomination
	skipTo(f.tt.NominationEnd)
	testing.SetRealm(testing.NewUserRealm(v))
	aborts(cur, t, ErrVotingClosed, func() { Commit(cross(cur), f.org, f.id, h) }) // Gap
	uassert.Equal(t, 0, f.election().sealed)
}

func TestAttackCommitAfterVotingCloses(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "atk-late-commit")
	v := f.voters[2]
	skipTo(f.tt.VotingEnd)
	h := el.Commitment(f.org, f.id, v.String(), f.voters[0].String(), saltFor(v))
	testing.SetRealm(testing.NewUserRealm(v))
	aborts(cur, t, ErrVotingClosed, func() { Commit(cross(cur), f.org, f.id, h) })
}

func TestAttackCommitBadFormat(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "atk-bad-format")
	bad := []string{"", "abc", strings.Repeat("A", 64), strings.Repeat("g", 64), strings.Repeat("a", 65)}
	for _, h := range bad {
		testing.SetRealm(testing.NewUserRealm(f.voters[2]))
		aborts(cur, t, ErrBadCommitment, func() { Commit(cross(cur), f.org, f.id, h) })
	}
}

func TestAttackWrongSalt(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "atk-wrong-salt")
	v := f.voters[2]
	f.commit(cur, v, f.voters[0])
	skipTo(f.tt.VotingEnd)
	testing.SetRealm(testing.NewUserRealm(v))
	aborts(cur, t, ErrRevealMismatch, func() {
		Reveal(cross(cur), f.org, f.id, f.voters[0], "this-is-not-my-salt")
	})
	testing.SetRealm(testing.NewUserRealm(v))
	aborts(cur, t, el.ErrSaltTooShort.Error(), func() {
		Reveal(cross(cur), f.org, f.id, f.voters[0], "short")
	})
	uassert.Equal(t, 0, f.election().opened)
	// The right salt still works afterwards.
	f.reveal(cur, v, f.voters[0])
}

func TestAttackWrongCandidate(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "atk-wrong-cand")
	v := f.voters[2]
	f.commit(cur, v, f.voters[0])
	skipTo(f.tt.VotingEnd)
	// Claim a different real candidate.
	testing.SetRealm(testing.NewUserRealm(v))
	aborts(cur, t, ErrRevealMismatch, func() {
		Reveal(cross(cur), f.org, f.id, f.voters[1], saltFor(v))
	})
	uassert.Equal(t, 0, f.election().counts.Get(f.voters[1].String()).(int))
}

func TestAttackVoteForNonCandidate(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "atk-noncand")
	v := f.voters[2]
	f.commit(cur, v, f.voters[3]) // voter 3 never stood
	skipTo(f.tt.VotingEnd)
	testing.SetRealm(testing.NewUserRealm(v))
	aborts(cur, t, ErrNotCandidate, func() {
		Reveal(cross(cur), f.org, f.id, f.voters[3], saltFor(v))
	})
}

func TestAttackRevealBeforeVotingCloses(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "atk-early-reveal")
	v := f.voters[2]
	f.commit(cur, v, f.voters[0])
	testing.SetRealm(testing.NewUserRealm(v))
	aborts(cur, t, ErrRevealClosed, func() {
		Reveal(cross(cur), f.org, f.id, f.voters[0], saltFor(v))
	})
}

func TestAttackRevealAfterDeadline(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "atk-late-reveal")
	v := f.voters[2]
	f.commit(cur, v, f.voters[0])
	skipTo(f.tt.RevealEnd)
	testing.SetRealm(testing.NewUserRealm(v))
	aborts(cur, t, ErrRevealClosed, func() {
		Reveal(cross(cur), f.org, f.id, f.voters[0], saltFor(v))
	})
}

func TestAttackDoubleReveal(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "atk-double-reveal")
	v := f.voters[2]
	f.commit(cur, v, f.voters[0])
	skipTo(f.tt.VotingEnd)
	f.reveal(cur, v, f.voters[0])
	testing.SetRealm(testing.NewUserRealm(v))
	aborts(cur, t, ErrAlreadyRevealed, func() {
		Reveal(cross(cur), f.org, f.id, f.voters[0], saltFor(v))
	})
	uassert.Equal(t, 1, f.election().counts.Get(f.voters[0].String()).(int))
}

func TestAttackRevealWithoutCommit(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "atk-no-commit")
	skipTo(f.tt.VotingEnd)
	testing.SetRealm(testing.NewUserRealm(f.voters[3]))
	aborts(cur, t, ErrNoSealedVote, func() {
		Reveal(cross(cur), f.org, f.id, f.voters[0], saltFor(f.voters[3]))
	})
}

// Voter 3 copies voter 2's sealed hash and even learns the candidate and
// salt. The hash binds the voter address, so voter 3 cannot open it.
func TestAttackCopiedCommitment(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "atk-copied")
	honest, copier := f.voters[2], f.voters[3]
	h := el.Commitment(f.org, f.id, honest.String(), f.voters[0].String(), saltFor(honest))
	testing.SetRealm(testing.NewUserRealm(honest))
	Commit(cross(cur), f.org, f.id, h)
	testing.SetRealm(testing.NewUserRealm(copier))
	Commit(cross(cur), f.org, f.id, h)
	skipTo(f.tt.VotingEnd)
	testing.SetRealm(testing.NewUserRealm(copier))
	aborts(cur, t, ErrRevealMismatch, func() {
		Reveal(cross(cur), f.org, f.id, f.voters[0], saltFor(honest))
	})
	f.reveal(cur, honest, f.voters[0])
	uassert.Equal(t, 1, f.election().opened)
}

func TestAttackOfficerVoting(cur realm, t *testing.T) {
	f := newElection(cur, t, "atk-officer-vote", 3, false, 1)
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, ErrOfficerOnRoll, func() {
		AddVoters(cross(cur), f.org, f.id, f.officer.String())
	})
	skipTo(f.tt.NominationStart)
	f.nominate(cur, f.voters[0])
	skipTo(f.tt.VotingStart)
	h := el.Commitment(f.org, f.id, f.officer.String(), f.voters[0].String(), saltFor(f.officer))
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, ErrNotOnRoll, func() {
		Commit(cross(cur), f.org, f.id, h)
	})
}

func TestAttackOfficerAsCandidate(cur realm, t *testing.T) {
	f := newElection(cur, t, "atk-officer-nom", 3, false, 1)
	skipTo(f.tt.NominationStart)
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, ErrCandidateNotOnRoll, func() {
		AddCandidate(cross(cur), f.org, f.id, f.officer, "The officer")
	})
}

func TestAttackVoterAddsCandidate(cur realm, t *testing.T) {
	f := newElection(cur, t, "atk-voter-add", 3, false, 1)
	skipTo(f.tt.NominationStart)
	testing.SetRealm(testing.NewUserRealm(f.voters[0]))
	aborts(cur, t, ErrNotOfficer, func() {
		AddCandidate(cross(cur), f.org, f.id, f.voters[0], "Me")
	})
}

func TestAttackRollEditAfterNominationStart(cur realm, t *testing.T) {
	f := newElection(cur, t, "atk-roll-edit", 3, false, 1)
	late := addr("late-voter")
	skipTo(f.tt.NominationStart)
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, ErrRollLocked, func() {
		AddVoters(cross(cur), f.org, f.id, late.String())
	})
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, ErrRollLocked, func() {
		RemoveVoter(cross(cur), f.org, f.id, f.voters[0])
	})
	skipTo(f.tt.VotingStart)
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, ErrRollLocked, func() {
		AddVoters(cross(cur), f.org, f.id, late.String())
	})
	uassert.Equal(t, 3, f.election().roll.Size())
	uassert.False(t, IsOnRoll(f.org, f.id, late))
}

func TestAttackRollEditByNonOfficer(cur realm, t *testing.T) {
	f := newElection(cur, t, "atk-roll-other", 3, false, 1)
	testing.SetRealm(testing.NewUserRealm(f.voters[0]))
	aborts(cur, t, ErrNotOfficer, func() {
		AddVoters(cross(cur), f.org, f.id, addr("friend").String())
	})
	testing.SetRealm(testing.NewUserRealm(f.voters[0]))
	aborts(cur, t, ErrNotOfficer, func() {
		RemoveVoter(cross(cur), f.org, f.id, f.voters[1])
	})
}

// There is no exported function that edits a timetable. This test checks
// that a full lifecycle, including every failed edit attempt, leaves the
// stored timetable exactly as created, and that creation rejects bad ones.
func TestAttackTimetableChange(cur realm, t *testing.T) {
	f := newElection(cur, t, "atk-timetable", 3, true, 1)
	orig := f.election().tt
	now := nowTS()
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, el.ErrNominationInPast.Error(), func() {
		CreateElection(cross(cur), f.org, "chair", now-1, now+10, now+20, now+30, now+40, 1)
	})
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, el.ErrVotingBeforeNomEnd.Error(), func() {
		CreateElection(cross(cur), f.org, "chair", now+10, now+20, now+15, now+30, now+40, 1)
	})
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, el.ErrRevealWindowEmpty.Error(), func() {
		CreateElection(cross(cur), f.org, "chair", now+10, now+20, now+20, now+30, now+30, 1)
	})
	skipTo(f.tt.NominationStart)
	f.nominate(cur, f.voters[0])
	skipTo(f.tt.VotingStart)
	f.commit(cur, f.voters[1], f.voters[0])
	skipTo(f.tt.VotingEnd)
	f.reveal(cur, f.voters[1], f.voters[0])
	skipTo(f.tt.RevealEnd)
	testing.SetRealm(testing.NewUserRealm(f.voters[2]))
	Certify(cross(cur), f.org, f.id)
	uassert.True(t, orig == f.election().tt, "timetable unchanged")
}

func TestAttackEarlyCertify(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "atk-early-certify")
	f.commit(cur, f.voters[2], f.voters[0])
	testing.SetRealm(testing.NewUserRealm(f.voters[2]))
	aborts(cur, t, ErrCertifyTooEarly, func() { Certify(cross(cur), f.org, f.id) })
	skipTo(f.tt.VotingEnd)
	f.reveal(cur, f.voters[2], f.voters[0])
	testing.SetRealm(testing.NewUserRealm(f.voters[2]))
	aborts(cur, t, ErrCertifyTooEarly, func() { Certify(cross(cur), f.org, f.id) })
	uassert.False(t, f.election().certified)
}

func TestAttackDoubleCertify(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "atk-double-certify")
	f.commit(cur, f.voters[2], f.voters[0])
	skipTo(f.tt.VotingEnd)
	f.reveal(cur, f.voters[2], f.voters[0])
	skipTo(f.tt.RevealEnd)
	testing.SetRealm(testing.NewUserRealm(f.voters[2]))
	Certify(cross(cur), f.org, f.id)
	testing.SetRealm(testing.NewUserRealm(f.voters[3]))
	aborts(cur, t, ErrAlreadyCertified, func() { Certify(cross(cur), f.org, f.id) })
	o, _ := getOrg(f.org)
	uassert.Equal(t, 1, len(o.offices.Get("chair").(*office).terms))
}

func TestAttackCancelAfterVotingOpens(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "atk-late-cancel")
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, ErrCancelTooLate, func() {
		Cancel(cross(cur), f.org, f.id, "I do not like the candidates")
	})
	uassert.False(t, f.election().cancelled)
}

func TestCancelRules(cur realm, t *testing.T) {
	f := newElection(cur, t, "cancel-org", 3, false, 1)
	testing.SetRealm(testing.NewUserRealm(f.voters[0]))
	aborts(cur, t, ErrNotOfficer, func() { Cancel(cross(cur), f.org, f.id, "no") })
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, "reason: "+el.ErrTextEmpty.Error(), func() { Cancel(cross(cur), f.org, f.id, "") })
	skipTo(f.tt.NominationStart)
	f.nominate(cur, f.voters[0])
	testing.SetRealm(testing.NewUserRealm(f.officer))
	Cancel(cross(cur), f.org, f.id, "Wrong office name")
	uassert.Equal(t, "Cancelled", ElectionResult(f.org, f.id).Phase)
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, ErrCancelled, func() { Cancel(cross(cur), f.org, f.id, "again") })
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, ErrCancelled, func() { AddCandidate(cross(cur), f.org, f.id, f.voters[1], "Late") })
	skipTo(f.tt.VotingStart)
	aborts(cur, t, ErrCancelled, func() { f.commit(cur, f.voters[1], f.voters[0]) })
	skipTo(f.tt.RevealEnd)
	testing.SetRealm(testing.NewUserRealm(f.voters[1]))
	aborts(cur, t, ErrCancelled, func() { Certify(cross(cur), f.org, f.id) })
	page := Render("org/cancel-org/e/" + f.id)
	uassert.True(t, strings.Contains(page, "Wrong office name"), "reason on page")
}

func TestAttackAttestWrongHash(cur realm, t *testing.T) {
	f := newElection(cur, t, "atk-attest-hash", 3, true, 1)
	skipTo(f.tt.NominationStart)
	f.nominate(cur, f.voters[0])
	testing.SetRealm(testing.NewUserRealm(f.voters[0]))
	aborts(cur, t, ErrRollHashMismatch, func() {
		AttestRoll(cross(cur), f.org, f.id, strings.Repeat("0", 64))
	})
	uassert.False(t, f.election().candidates.Get(f.voters[0].String()).(*candidate).attested)
	h := RollHash(f.org, f.id)
	testing.SetRealm(testing.NewUserRealm(f.voters[0]))
	AttestRoll(cross(cur), f.org, f.id, h)
	testing.SetRealm(testing.NewUserRealm(f.voters[0]))
	aborts(cur, t, ErrAlreadyAttested, func() {
		AttestRoll(cross(cur), f.org, f.id, h)
	})
}

func TestAttackNonCandidateAttest(cur realm, t *testing.T) {
	f := newElection(cur, t, "atk-attest-noncand", 3, true, 1)
	skipTo(f.tt.NominationStart)
	f.nominate(cur, f.voters[0])
	h := RollHash(f.org, f.id)
	testing.SetRealm(testing.NewUserRealm(f.voters[1]))
	aborts(cur, t, ErrNotCandidate, func() { AttestRoll(cross(cur), f.org, f.id, h) })
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, ErrNotCandidate, func() { AttestRoll(cross(cur), f.org, f.id, h) })
}

func TestAttestClosedAfterVotingStarts(cur realm, t *testing.T) {
	f := newElection(cur, t, "attest-late", 3, false, 1)
	skipTo(f.tt.NominationStart)
	f.nominate(cur, f.voters[0])
	h := RollHash(f.org, f.id)
	skipTo(f.tt.VotingStart)
	testing.SetRealm(testing.NewUserRealm(f.voters[0]))
	aborts(cur, t, ErrAttestClosed, func() { AttestRoll(cross(cur), f.org, f.id, h) })
}

func TestOutcomeTie(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "out-tie")
	f.commit(cur, f.voters[2], f.voters[0])
	f.commit(cur, f.voters[3], f.voters[1])
	skipTo(f.tt.VotingEnd)
	f.reveal(cur, f.voters[2], f.voters[0])
	f.reveal(cur, f.voters[3], f.voters[1])
	skipTo(f.tt.RevealEnd)
	testing.SetRealm(testing.NewUserRealm(f.voters[0]))
	uassert.Equal(t, "Tied", Certify(cross(cur), f.org, f.id))
	r := ElectionResult(f.org, f.id)
	uassert.Equal(t, 2, len(r.Tied))
	_, ok := OfficeHolder(f.org, "chair")
	uassert.False(t, ok, "a tie writes no office holder")
}

func TestOutcomeZeroReveals(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "out-zero")
	f.commit(cur, f.voters[2], f.voters[0])
	skipTo(f.tt.RevealEnd)
	testing.SetRealm(testing.NewUserRealm(f.voters[2]))
	uassert.Equal(t, "Void", Certify(cross(cur), f.org, f.id))
	uassert.Equal(t, el.ReasonNoReveals, ElectionResult(f.org, f.id).Reason)
	_, ok := OfficeHolder(f.org, "chair")
	uassert.False(t, ok)
}

func TestOutcomeNoCandidates(cur realm, t *testing.T) {
	f := newElection(cur, t, "out-nocand", 3, false, 1)
	// The page must not point voters at a vote link that is not there.
	skipTo(f.tt.VotingStart)
	page := Render("org/out-nocand/e/" + f.id)
	uassert.True(t, strings.Contains(page, "nothing to vote for"), "voting advice without candidates")
	uassert.False(t, strings.Contains(page, "Vote in this election"), "no vote link without candidates")
	skipTo(f.tt.VotingEnd)
	uassert.True(t, strings.Contains(Render("org/out-nocand/e/"+f.id), "no votes to open"), "reveal advice without candidates")
	skipTo(f.tt.RevealEnd)
	testing.SetRealm(testing.NewUserRealm(f.voters[0]))
	uassert.Equal(t, "Void", Certify(cross(cur), f.org, f.id))
	uassert.Equal(t, el.ReasonNoCandidates, ElectionResult(f.org, f.id).Reason)
}

func TestOutcomeQuorumNotMet(cur realm, t *testing.T) {
	f := newElection(cur, t, "out-quorum", 4, false, 3)
	skipTo(f.tt.NominationStart)
	f.nominate(cur, f.voters[0])
	skipTo(f.tt.VotingStart)
	f.commit(cur, f.voters[1], f.voters[0])
	f.commit(cur, f.voters[2], f.voters[0])
	f.commit(cur, f.voters[3], f.voters[0])
	skipTo(f.tt.VotingEnd)
	f.reveal(cur, f.voters[1], f.voters[0])
	f.reveal(cur, f.voters[2], f.voters[0])
	skipTo(f.tt.RevealEnd)
	testing.SetRealm(testing.NewUserRealm(f.voters[0]))
	uassert.Equal(t, "Void", Certify(cross(cur), f.org, f.id))
	r := ElectionResult(f.org, f.id)
	uassert.Equal(t, el.ReasonQuorumNotMet, r.Reason)
	uassert.Equal(t, 3, r.Committed)
	uassert.Equal(t, 2, r.Revealed)
}

func TestCertifyByNonMemberSucceeds(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "certify-outsider")
	f.commit(cur, f.voters[2], f.voters[0])
	skipTo(f.tt.VotingEnd)
	f.reveal(cur, f.voters[2], f.voters[0])
	skipTo(f.tt.RevealEnd)
	outsider := addr("not-a-member")
	uassert.False(t, IsOnRoll(f.org, f.id, outsider))
	testing.SetRealm(testing.NewUserRealm(outsider))
	uassert.NotPanics(t, cur, func() { Certify(cross(cur), f.org, f.id) })
	uassert.Equal(t, "Elected", ElectionResult(f.org, f.id).Status)
}

func TestCodeRealmCannotVote(cur realm, t *testing.T) {
	f := votingFixture(cur, t, "atk-code-realm")
	h := el.Commitment(f.org, f.id, f.voters[2].String(), f.voters[0].String(), saltFor(f.voters[2]))
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/demo/votebot"))
	aborts(cur, t, ErrOnlyUsers, func() {
		Commit(cross(cur), f.org, f.id, h)
	})
}

func TestNominationRules(cur realm, t *testing.T) {
	f := newElection(cur, t, "nom-rules", 3, true, 1)
	aborts(cur, t, ErrNominationClosed, func() { f.nominate(cur, f.voters[0]) }) // Draft
	skipTo(f.tt.NominationStart)
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, ErrCandidateNotOnRoll, func() { AddCandidate(cross(cur), f.org, f.id, addr("outsider"), "Outsider") })
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, ErrBadAddress, func() { AddCandidate(cross(cur), f.org, f.id, address("g1nope"), "Bad") })
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, "name: "+el.ErrTextTooLong.Error(), func() {
		AddCandidate(cross(cur), f.org, f.id, f.voters[0], strings.Repeat("x", 65))
	})
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, "name: "+el.ErrTextEmpty.Error(), func() { AddCandidate(cross(cur), f.org, f.id, f.voters[0], "") })
	testing.SetRealm(testing.NewUserRealm(f.officer))
	AddCandidate(cross(cur), f.org, f.id, f.voters[0], "Ada Obi")
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, ErrAlreadyCandidate, func() { AddCandidate(cross(cur), f.org, f.id, f.voters[0], "Ada again") })
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, ErrNameTaken, func() { AddCandidate(cross(cur), f.org, f.id, f.voters[1], "Ada Obi") })
	skipTo(f.tt.NominationEnd)
	aborts(cur, t, ErrNominationClosed, func() { f.nominate(cur, f.voters[1]) }) // Gap
}

func TestSetupRules(cur realm, t *testing.T) {
	founder := addr("setup-founder")
	testing.SetRealm(testing.NewUserRealm(founder))
	CreateOrg(cross(cur), "setup-org", "Setup")
	testing.SetRealm(testing.NewUserRealm(addr("someone")))
	aborts(cur, t, ErrOrgExists, func() { CreateOrg(cross(cur), "setup-org", "Taken") })
	testing.SetRealm(testing.NewUserRealm(founder))
	aborts(cur, t, el.ErrSlugCharacters.Error(), func() { CreateOrg(cross(cur), "Bad_Slug", "x") })
	testing.SetRealm(testing.NewUserRealm(founder))
	aborts(cur, t, "name: "+el.ErrTextEmpty.Error(), func() { CreateOrg(cross(cur), "no-name", "") })
	now := nowTS()
	testing.SetRealm(testing.NewUserRealm(addr("someone")))
	aborts(cur, t, ErrNotOfficer, func() {
		CreateElection(cross(cur), "setup-org", "chair", now+10, now+20, now+20, now+30, now+40, 1)
	})
	testing.SetRealm(testing.NewUserRealm(founder))
	aborts(cur, t, ErrOrgNotFound, func() {
		CreateElection(cross(cur), "missing-org", "chair", now+10, now+20, now+20, now+30, now+40, 1)
	})
	testing.SetRealm(testing.NewUserRealm(founder))
	aborts(cur, t, ErrQuorum, func() {
		CreateElection(cross(cur), "setup-org", "chair", now+10, now+20, now+20, now+30, now+40, 0)
	})
	testing.SetRealm(testing.NewUserRealm(founder))
	id := CreateElection(cross(cur), "setup-org", "chair", now+10, now+20, now+20, now+30, now+40, 1)
	testing.SetRealm(testing.NewUserRealm(founder))
	aborts(cur, t, ErrBadAddress, func() { AddVoters(cross(cur), "setup-org", id, "g1notanaddress") })
	testing.SetRealm(testing.NewUserRealm(founder))
	aborts(cur, t, ErrNoAddresses, func() { AddVoters(cross(cur), "setup-org", id, " , ") })
	v := addr("setup-voter")
	testing.SetRealm(testing.NewUserRealm(founder))
	aborts(cur, t, ErrAlreadyOnRoll, func() {
		AddVoters(cross(cur), "setup-org", id, v.String()+","+v.String())
	})
	uassert.False(t, IsOnRoll("setup-org", id, v), "a failed batch adds nobody")
	many := strings.Repeat(v.String()+",", MaxAddressesPerCall) + v.String()
	testing.SetRealm(testing.NewUserRealm(founder))
	aborts(cur, t, ErrTooManyAddresses, func() { AddVoters(cross(cur), "setup-org", id, many) })
	testing.SetRealm(testing.NewUserRealm(founder))
	aborts(cur, t, ErrElectionNotFound, func() { AddVoters(cross(cur), "setup-org", "99", v.String()) })
	testing.SetRealm(testing.NewUserRealm(founder))
	aborts(cur, t, ErrElectionNotFound, func() { AddVoters(cross(cur), "setup-org", "01", v.String()) })
}
