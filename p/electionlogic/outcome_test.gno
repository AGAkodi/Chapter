package electionlogic

import "testing"

func TestPickOutcome(t *testing.T) {
	cases := []struct {
		name     string
		tallies  []Tally
		revealed int
		quorum   int
		status   Status
		winner   string
		tied     []string
		reason   string
	}{
		{"unique maximum", []Tally{{"a", 3}, {"b", 5}, {"c", 1}}, 9, 1, StatusElected, "b", nil, ""},
		{"two-way tie", []Tally{{"a", 4}, {"b", 4}, {"c", 1}}, 9, 1, StatusTied, "", []string{"a", "b"}, ""},
		{"three-way tie", []Tally{{"a", 2}, {"b", 2}, {"c", 2}}, 6, 1, StatusTied, "", []string{"a", "b", "c"}, ""},
		{"one candidate", []Tally{{"a", 1}}, 1, 1, StatusElected, "a", nil, ""},
		{"one candidate no votes", []Tally{{"a", 0}}, 0, 1, StatusVoid, "", nil, ReasonNoReveals},
		{"no candidates", nil, 5, 1, StatusVoid, "", nil, ReasonNoCandidates},
		{"zero reveals", []Tally{{"a", 0}, {"b", 0}}, 0, 0, StatusVoid, "", nil, ReasonNoReveals},
		{"quorum not met", []Tally{{"a", 2}, {"b", 1}}, 3, 4, StatusVoid, "", nil, ReasonQuorumNotMet},
		{"quorum exactly met", []Tally{{"a", 2}, {"b", 2}, {"c", 0}, {"d", 0}}, 4, 4, StatusTied, "", []string{"a", "b"}, ""},
		{"quorum exactly met elected", []Tally{{"a", 3}, {"b", 1}}, 4, 4, StatusElected, "a", nil, ""},
		{"winner with zero-vote rivals", []Tally{{"a", 0}, {"b", 1}, {"c", 0}}, 1, 1, StatusElected, "b", nil, ""},
	}
	for _, c := range cases {
		got := PickOutcome(c.tallies, c.revealed, c.quorum)
		if got.Status != c.status {
			t.Errorf("%s: status %s, want %s", c.name, got.Status.String(), c.status.String())
			continue
		}
		if got.Winner != c.winner {
			t.Errorf("%s: winner %q, want %q", c.name, got.Winner, c.winner)
		}
		if got.Reason != c.reason {
			t.Errorf("%s: reason %q, want %q", c.name, got.Reason, c.reason)
		}
		if len(got.Tied) != len(c.tied) {
			t.Errorf("%s: tied %v, want %v", c.name, got.Tied, c.tied)
			continue
		}
		for i := range c.tied {
			if got.Tied[i] != c.tied[i] {
				t.Errorf("%s: tied %v, want %v", c.name, got.Tied, c.tied)
			}
		}
	}
}

func TestStatusString(t *testing.T) {
	if StatusElected.String() != "Elected" || StatusTied.String() != "Tied" || StatusVoid.String() != "Void" {
		t.Errorf("status names wrong")
	}
}
