package chapter

import (
	"strconv"
	"testing"
	"time"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"

	el "gno.land/p/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/electionlogic"
)

// Test helpers. testing.SetRealm only applies to the function that calls it,
// so every helper sets the caller itself, right before the crossing call.
// Note on asserting panics: wrap calls as func() { ... },
// not func(cur realm) { ... }. The second form crosses once more and the
// callee then sees this realm, not the user, as its caller (checked in a
// probe test, see docs/verification-log.md).

// addr maps any label to a stable, valid test address (TestAddress takes
// at most 20 bytes, so long labels are hashed first).
func addr(name string) address { return testutils.TestAddress(el.HashHex(name)[:20]) }

func nowTS() int64 { return time.Now().Unix() }

// skipTo advances block time to at least target. Each height is 5 seconds.
func skipTo(target int64) {
	n := nowTS()
	if target > n {
		testing.SkipHeights((target - n + 4) / 5)
	}
}

func saltFor(a address) string { return "salt-" + a.String()[2:20] }

type fx struct {
	org     string
	id      string
	tt      el.Timetable
	officer address
	voters  []address
}

// newElection creates an org (slug must be unique per test), an election
// with n voters and quorum q, all in Draft. With gap set, there is a 50
// second Gap between nomination and voting.
func newElection(cur realm, t *testing.T, slug string, n int, gap bool, q int) fx {
	officer := addr(slug + "-officer")
	testing.SetRealm(testing.NewUserRealm(officer))
	CreateOrg(cross(cur), slug, "Org "+slug)
	now := nowTS()
	tt := el.Timetable{NominationStart: now + 50}
	tt.NominationEnd = tt.NominationStart + 100
	tt.VotingStart = tt.NominationEnd
	if gap {
		tt.VotingStart += 50
	}
	tt.VotingEnd = tt.VotingStart + 100
	tt.RevealEnd = tt.VotingEnd + 100
	testing.SetRealm(testing.NewUserRealm(officer))
	id := CreateElection(cross(cur), slug, "chair", tt.NominationStart, tt.NominationEnd, tt.VotingStart, tt.VotingEnd, tt.RevealEnd, q)
	f := fx{org: slug, id: id, tt: tt, officer: officer}
	list := ""
	for i := 0; i < n; i++ {
		v := addr(slug + "-v" + strconv.Itoa(i))
		f.voters = append(f.voters, v)
		if i > 0 {
			list += ","
		}
		list += v.String()
	}
	if n > 0 {
		testing.SetRealm(testing.NewUserRealm(officer))
		AddVoters(cross(cur), slug, id, list)
	}
	return f
}

// nominate has the officer add voter v as a candidate, named after v.
func (f fx) nominate(cur realm, v address) {
	testing.SetRealm(testing.NewUserRealm(f.officer))
	AddCandidate(cross(cur), f.org, f.id, v, "Candidate "+v.String()[:10])
}

func (f fx) commit(cur realm, v, cand address) {
	testing.SetRealm(testing.NewUserRealm(v))
	Commit(cross(cur), f.org, f.id, el.Commitment(f.org, f.id, v.String(), cand.String(), saltFor(v)))
}

func (f fx) reveal(cur realm, v, cand address) {
	testing.SetRealm(testing.NewUserRealm(v))
	Reveal(cross(cur), f.org, f.id, cand, saltFor(v))
}

func (f fx) election() *election { return mustElection(f.org, f.id) }

func aborts(cur realm, t *testing.T, msg string, fn func()) {
	t.Helper()
	uassert.AbortsWithMessage(t, cur, msg, fn)
}
