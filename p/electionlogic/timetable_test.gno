package electionlogic

import "testing"

// base is a valid timetable used by many tests.
var base = Timetable{
	NominationStart: 1000,
	NominationEnd:   2000,
	VotingStart:     2000,
	VotingEnd:       3000,
	RevealEnd:       4000,
}

func TestValidateTimetable(t *testing.T) {
	cases := []struct {
		name string
		tt   Timetable
		now  int64
		want error
	}{
		{"valid", base, 999, nil},
		{"valid with gap", Timetable{1000, 2000, 2500, 3000, 4000}, 0, nil},
		{"nomination starts now", base, 1000, ErrNominationInPast},
		{"nomination in past", base, 1001, ErrNominationInPast},
		{"nomination zero length", Timetable{1000, 1000, 2000, 3000, 4000}, 0, ErrNominationOrder},
		{"nomination reversed", Timetable{1000, 999, 2000, 3000, 4000}, 0, ErrNominationOrder},
		{"voting before nomination ends", Timetable{1000, 2000, 1999, 3000, 4000}, 0, ErrVotingBeforeNomEnd},
		{"voting zero length", Timetable{1000, 2000, 2000, 2000, 4000}, 0, ErrVotingOrder},
		{"reveal before voting ends", Timetable{1000, 2000, 2000, 3000, 2999}, 0, ErrRevealOrder},
		{"reveal zero length", Timetable{1000, 2000, 2000, 3000, 3000}, 0, ErrRevealWindowEmpty},
	}
	for _, c := range cases {
		got := ValidateTimetable(c.tt, c.now)
		if got != c.want {
			t.Errorf("%s: got %v, want %v", c.name, got, c.want)
		}
	}
}

func TestPhaseAtBoundaries(t *testing.T) {
	cases := []struct {
		now  int64
		want Phase
	}{
		{0, PhaseDraft},
		{999, PhaseDraft},
		{1000, PhaseNomination},
		{1001, PhaseNomination},
		{1999, PhaseNomination},
		{2000, PhaseVoting}, // NominationEnd == VotingStart: no gap
		{2001, PhaseVoting},
		{2999, PhaseVoting},
		{3000, PhaseReveal},
		{3001, PhaseReveal},
		{3999, PhaseReveal},
		{4000, PhaseClosed},
		{4001, PhaseClosed},
	}
	for _, c := range cases {
		got := PhaseAt(base, c.now, false, false)
		if got != c.want {
			t.Errorf("now=%d: got %s, want %s", c.now, got.String(), c.want.String())
		}
	}
}

func TestPhaseAtGap(t *testing.T) {
	tt := Timetable{1000, 2000, 2500, 3000, 4000}
	cases := []struct {
		now  int64
		want Phase
	}{
		{1999, PhaseNomination},
		{2000, PhaseGap},
		{2001, PhaseGap},
		{2499, PhaseGap},
		{2500, PhaseVoting},
	}
	for _, c := range cases {
		got := PhaseAt(tt, c.now, false, false)
		if got != c.want {
			t.Errorf("now=%d: got %s, want %s", c.now, got.String(), c.want.String())
		}
	}
}

func TestPhaseAtFlags(t *testing.T) {
	if got := PhaseAt(base, 1500, true, false); got != PhaseCancelled {
		t.Errorf("cancelled: got %s", got.String())
	}
	if got := PhaseAt(base, 5000, false, true); got != PhaseCertified {
		t.Errorf("certified: got %s", got.String())
	}
	// Cancelled wins if both flags are somehow set.
	if got := PhaseAt(base, 5000, true, true); got != PhaseCancelled {
		t.Errorf("both: got %s", got.String())
	}
}

func TestPhaseString(t *testing.T) {
	names := []string{"Draft", "Nomination", "Gap", "Voting", "Reveal", "Closed", "Certified", "Cancelled"}
	for i, n := range names {
		if Phase(i).String() != n {
			t.Errorf("phase %d: got %s, want %s", i, Phase(i).String(), n)
		}
	}
	if Phase(99).String() != "Unknown" {
		t.Errorf("unknown phase name")
	}
}
