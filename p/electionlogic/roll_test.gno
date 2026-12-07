package electionlogic

import "testing"

func TestRollHashVector(t *testing.T) {
	got, err := RollHash([]string{"g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5", "g1us8428u2a5satrlxzagqqa5m6vmuze025anjlj"})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if got != "646cd926e732960eec723a6bb3c946d678853612f6f3aec78a7f8e241dc4ecd7" {
		t.Errorf("got %s", got)
	}
	empty, err := RollHash(nil)
	if err != nil {
		t.Fatalf("empty roll: %v", err)
	}
	if empty != "33e03c486b6530db7f1fb0f4812b0cbb9fdb0be01fc1d2028b0bf7a0422ed6f0" {
		t.Errorf("empty roll: got %s", empty)
	}
}

func TestRollHashRejectsBadInput(t *testing.T) {
	cases := []struct {
		name  string
		addrs []string
		want  error
	}{
		{"unsorted", []string{"g1b", "g1a"}, ErrRollNotSorted},
		{"duplicate", []string{"g1a", "g1a"}, ErrRollDuplicate},
		{"empty address", []string{"", "g1a"}, ErrRollEmptyAddr},
		{"empty later", []string{"g1a", ""}, ErrRollEmptyAddr},
	}
	for _, c := range cases {
		_, err := RollHash(c.addrs)
		if err != c.want {
			t.Errorf("%s: got %v, want %v", c.name, err, c.want)
		}
	}
}

func TestRollHashChangesWithMembers(t *testing.T) {
	a, _ := RollHash([]string{"g1a", "g1b"})
	b, _ := RollHash([]string{"g1a", "g1b", "g1c"})
	c, _ := RollHash([]string{"g1a"})
	if a == b || a == c || b == c {
		t.Errorf("different rolls gave the same hash")
	}
}
