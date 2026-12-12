package chapter

import (
	"strings"
	"testing"

	"gno.land/p/nt/uassert/v0"

	el "gno.land/p/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/electionlogic"
)

// Full election: 10 voters, 3 candidates, one replaced ballot, one ballot
// never opened, certified by someone who is not on the roll.
func TestHappyPath(cur realm, t *testing.T) {
	f := newElection(cur, t, "happy-org", 10, true, 5)
	v := f.voters
	uassert.Equal(t, 10, f.election().roll.Size())
	uassert.Equal(t, "", RollHash(f.org, f.id)) // still Draft
	uassert.Equal(t, "Draft", ElectionResult(f.org, f.id).Phase)

	// Nomination: three candidates.
	skipTo(f.tt.NominationStart)
	a, b, c := v[0], v[1], v[2]
	f.nominate(cur, a)
	f.nominate(cur, b)
	f.nominate(cur, c)
	e := f.election()
	uassert.True(t, e.rollFrozen)
	sorted := rollAddresses(e)
	want, _ := el.RollHash(sorted)
	uassert.Equal(t, want, e.rollHash)
	uassert.Equal(t, want, RollHash(f.org, f.id))

	// Gap: candidates attest.
	skipTo(f.tt.NominationEnd)
	uassert.Equal(t, "Gap", ElectionResult(f.org, f.id).Phase)
	for _, cand := range []address{a, b, c} {
		testing.SetRealm(testing.NewUserRealm(cand))
		AttestRoll(cross(cur), f.org, f.id, want)
	}

	// Voting: a=2... final tally a:2, b:5, c:2 (v9 never opens).
	skipTo(f.tt.VotingStart)
	choices := []address{a, b, b, b, c, b, a, c, b, a}
	f.commit(cur, v[0], c) // first choice, replaced next line
	for i, ch := range choices {
		f.commit(cur, v[i], ch)
	}
	uassert.Equal(t, 10, e.sealed)

	// Reveal: everyone but v9.
	skipTo(f.tt.VotingEnd)
	for i := 0; i < 9; i++ {
		f.reveal(cur, v[i], choices[i])
	}
	uassert.Equal(t, 9, e.opened)

	// Closed: certify by an outsider.
	skipTo(f.tt.RevealEnd)
	uassert.Equal(t, "Closed", ElectionResult(f.org, f.id).Phase)
	testing.SetRealm(testing.NewUserRealm(addr("outsider")))
	status := Certify(cross(cur), f.org, f.id)
	uassert.Equal(t, "Elected", status)

	r := ElectionResult(f.org, f.id)
	uassert.True(t, r.Found)
	uassert.True(t, r.Certified)
	uassert.Equal(t, "Certified", r.Phase)
	uassert.Equal(t, "Elected", r.Status)
	uassert.Equal(t, b, r.Winner)
	uassert.Equal(t, 10, r.Committed)
	uassert.Equal(t, 9, r.Revealed)
	uassert.Equal(t, want, r.RollHash)

	holder, ok := OfficeHolder(f.org, "chair")
	uassert.True(t, ok)
	uassert.Equal(t, b, holder)

	// The unopened ballot is shown but not counted.
	page := Render("org/happy-org/e/" + f.id)
	uassert.True(t, strings.Contains(page, "| 10 | 9 | 1 |"), "ballot counts row")
	uassert.True(t, strings.Contains(page, "**Elected:**"), "result block")
	uassert.True(t, strings.Contains(page, "3 of 3 candidates have attested"), "attestations")
	ballots := Render("org/happy-org/e/" + f.id + "/ballots")
	uassert.True(t, strings.Contains(ballots, "not opened"), "unopened ballot listed")

	// The winner is shown by name, with the address beside it, everywhere.
	label := "Candidate " + b.String()[:10] + " (`" + b.String() + "`)"
	uassert.True(t, strings.Contains(page, "**Elected:** "+label+" with 5 of 9"), "winner named in the result")
	uassert.True(t, strings.Contains(ballots, "| "+label+" |"), "choice named on the ballots page")
	office := Render("org/happy-org/office/chair")
	uassert.True(t, strings.Contains(office, "**Current holder:** "+label), "holder named on the office page")
	uassert.True(t, strings.Contains(Render("org/happy-org"), "| "+label+" |"), "holder named on the organisation page")
}

func TestCommitCanBeReplaced(cur realm, t *testing.T) {
	f := newElection(cur, t, "replace-org", 3, false, 1)
	skipTo(f.tt.NominationStart)
	f.nominate(cur, f.voters[0])
	f.nominate(cur, f.voters[1])
	skipTo(f.tt.VotingStart)
	f.commit(cur, f.voters[2], f.voters[0])
	f.commit(cur, f.voters[2], f.voters[1])
	skipTo(f.tt.VotingEnd)
	// Only the latest sealed vote can be opened.
	testing.SetRealm(testing.NewUserRealm(f.voters[2]))
	aborts(cur, t, ErrRevealMismatch, func() {
		Reveal(cross(cur), f.org, f.id, f.voters[0], saltFor(f.voters[2]))
	})
	f.reveal(cur, f.voters[2], f.voters[1])
	skipTo(f.tt.RevealEnd)
	testing.SetRealm(testing.NewUserRealm(f.voters[0]))
	uassert.Equal(t, "Elected", Certify(cross(cur), f.org, f.id))
	uassert.Equal(t, f.voters[1], ElectionResult(f.org, f.id).Winner)
}

func TestSecondElectionReplacesHolder(cur realm, t *testing.T) {
	f := newElection(cur, t, "terms-org", 2, false, 1)
	skipTo(f.tt.NominationStart)
	f.nominate(cur, f.voters[0])
	skipTo(f.tt.VotingStart)
	f.commit(cur, f.voters[1], f.voters[0])
	skipTo(f.tt.VotingEnd)
	f.reveal(cur, f.voters[1], f.voters[0])
	skipTo(f.tt.RevealEnd)
	testing.SetRealm(testing.NewUserRealm(f.voters[1]))
	Certify(cross(cur), f.org, f.id)

	// Second election for the same office, won by voter 1.
	now := nowTS()
	testing.SetRealm(testing.NewUserRealm(f.officer))
	id2 := CreateElection(cross(cur), f.org, "chair", now+10, now+60, now+60, now+120, now+180, 1)
	uassert.Equal(t, "2", id2)
	testing.SetRealm(testing.NewUserRealm(f.officer))
	AddVoters(cross(cur), f.org, id2, f.voters[0].String()+", "+f.voters[1].String())
	skipTo(now + 10)
	testing.SetRealm(testing.NewUserRealm(f.officer))
	AddCandidate(cross(cur), f.org, id2, f.voters[1], "Second chair")
	skipTo(now + 60)
	testing.SetRealm(testing.NewUserRealm(f.voters[0]))
	Commit(cross(cur), f.org, id2, el.Commitment(f.org, id2, f.voters[0].String(), f.voters[1].String(), saltFor(f.voters[0])))
	skipTo(now + 120)
	testing.SetRealm(testing.NewUserRealm(f.voters[0]))
	Reveal(cross(cur), f.org, id2, f.voters[1], saltFor(f.voters[0]))
	skipTo(now + 180)
	testing.SetRealm(testing.NewUserRealm(f.voters[0]))
	Certify(cross(cur), f.org, id2)

	holder, _ := OfficeHolder(f.org, "chair")
	uassert.Equal(t, f.voters[1], holder)
	page := Render("org/terms-org/office/chair")
	uassert.True(t, strings.Contains(page, "**Current holder:** Second chair (`"+f.voters[1].String()+"`)"), "current holder")
	uassert.True(t, strings.Contains(page, f.voters[0].String()), "past term listed")
}

func TestFreezeRollByAnyone(cur realm, t *testing.T) {
	f := newElection(cur, t, "freeze-org", 3, false, 1)
	testing.SetRealm(testing.NewUserRealm(addr("anyone")))
	aborts(cur, t, ErrFreezeTooEarly, func() {
		FreezeRoll(cross(cur), f.org, f.id)
	})
	skipTo(f.tt.NominationStart)
	testing.SetRealm(testing.NewUserRealm(addr("anyone")))
	h := FreezeRoll(cross(cur), f.org, f.id)
	want, _ := el.RollHash(rollAddresses(f.election()))
	uassert.Equal(t, want, h)
	// Idempotent.
	testing.SetRealm(testing.NewUserRealm(addr("anyone")))
	uassert.Equal(t, want, FreezeRoll(cross(cur), f.org, f.id))
}

func TestRemoveVoterInDraft(cur realm, t *testing.T) {
	f := newElection(cur, t, "remove-org", 3, false, 1)
	testing.SetRealm(testing.NewUserRealm(f.officer))
	RemoveVoter(cross(cur), f.org, f.id, f.voters[1])
	uassert.False(t, IsOnRoll(f.org, f.id, f.voters[1]))
	uassert.True(t, IsOnRoll(f.org, f.id, f.voters[0]))
	testing.SetRealm(testing.NewUserRealm(f.officer))
	aborts(cur, t, ErrNotOnRoll, func() {
		RemoveVoter(cross(cur), f.org, f.id, f.voters[1])
	})
}
