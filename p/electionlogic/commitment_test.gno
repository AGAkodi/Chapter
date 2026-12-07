package electionlogic

import "testing"

// These values are copied from docs/test-vector.json, which was computed
// independently with Python hashlib. scripts/check-vector.mjs checks that
// this file and the JSON file agree.
type vector struct {
	org, election, voter, candidate, salt, want string
}

var vectors = []vector{
	{"namteco", "1", "g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5", "g1us8428u2a5satrlxzagqqa5m6vmuze025anjlj", "Kq3vX9pLm2Rt8sWz", "218f6f4b651ec05844693d879d26aab1c3768b32ae9ec7f545f55abf33cbd295"},
	{"namteco", "1", "g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5", "g1us8428u2a5satrlxzagqqa5m6vmuze025anjlj", "Kq3vX9pLm2Rt8sWy", "c68c3ff30c9fa1af5f4ae2c394e409e714f9f12e20b4814c1f3bea66c79d9ca7"},
	{"demo-club", "42", "g1us8428u2a5satrlxzagqqa5m6vmuze025anjlj", "g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5", "a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6", "193db2945c1c5aa5583da3dad2e1e1eb3ebc01e1afbd12a2af4f8e3a2947df93"},
	{"student-union", "7", "g1voter0000000000000000000000000000000000", "g1cand00000000000000000000000000000000000", "_-_-_-_-_-_-_-_-", "b33f707aa4b7a0680de74403cc1021eb81c62ab77db076014a9b00d79ad77e5b"},
}

func TestCommitmentVector(t *testing.T) {
	for i, v := range vectors {
		got := Commitment(v.org, v.election, v.voter, v.candidate, v.salt)
		if got != v.want {
			t.Errorf("vector %d: got %s, want %s", i, got, v.want)
		}
		if !IsCommitmentFormat(got) {
			t.Errorf("vector %d: bad format %s", i, got)
		}
	}
}

func TestCanonicalFormat(t *testing.T) {
	got := Canonical("org", "1", "g1a", "g1b", "salt")
	want := "chapter/v1|org|1|g1a|g1b|salt"
	if got != want {
		t.Errorf("got %q, want %q", got, want)
	}
}

func TestCommitmentBindsEveryField(t *testing.T) {
	v := vectors[0]
	ref := Commitment(v.org, v.election, v.voter, v.candidate, v.salt)
	variants := []string{
		Commitment("other", v.election, v.voter, v.candidate, v.salt),
		Commitment(v.org, "2", v.voter, v.candidate, v.salt),
		Commitment(v.org, v.election, "g1someoneelse", v.candidate, v.salt),
		Commitment(v.org, v.election, v.voter, "g1othercandidate", v.salt),
		Commitment(v.org, v.election, v.voter, v.candidate, "Kq3vX9pLm2Rt8sWa"),
		Commitment("", v.election, v.voter, v.candidate, v.salt),
		Commitment(v.org, "", v.voter, v.candidate, v.salt),
		Commitment(v.org, v.election, "", v.candidate, v.salt),
		Commitment(v.org, v.election, v.voter, "", v.salt),
		Commitment(v.org, v.election, v.voter, v.candidate, ""),
	}
	seen := map[string]bool{ref: true}
	for i, h := range variants {
		if seen[h] {
			t.Errorf("variant %d collides with an earlier hash", i)
		}
		seen[h] = true
	}
}

func TestHexEncode(t *testing.T) {
	if got := HexEncode([]byte{0x00, 0x0f, 0xa0, 0xff}); got != "000fa0ff" {
		t.Errorf("got %s", got)
	}
	if got := HexEncode(nil); got != "" {
		t.Errorf("empty: got %s", got)
	}
	// sha256("") is a well-known constant.
	if got := HashHex(""); got != "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855" {
		t.Errorf("sha256 empty: got %s", got)
	}
}

func TestValidateSalt(t *testing.T) {
	cases := []struct {
		salt string
		want error
	}{
		{"", ErrSaltTooShort},
		{"abcdefghijklmno", ErrSaltTooShort}, // 15
		{"abcdefghijklmnop", nil},            // 16
		{"ABCxyz0123456789-_", nil},
		{"abcdefghijklmno|", ErrSaltCharacters},
		{"abcdefghijklmno ", ErrSaltCharacters},
		{"abcdefghijklmnoé", ErrSaltCharacters},
		{string(make([]byte, 129)), ErrSaltTooLong},
	}
	for _, c := range cases {
		if got := ValidateSalt(c.salt); got != c.want {
			t.Errorf("salt %q: got %v, want %v", c.salt, got, c.want)
		}
	}
	long := ""
	for i := 0; i < 128; i++ {
		long += "a"
	}
	if err := ValidateSalt(long); err != nil {
		t.Errorf("128 chars should pass: %v", err)
	}
}

func TestIsCommitmentFormat(t *testing.T) {
	good := "218f6f4b651ec05844693d879d26aab1c3768b32ae9ec7f545f55abf33cbd295"
	cases := []struct {
		s    string
		want bool
	}{
		{good, true},
		{"", false},
		{good[:63], false},
		{good + "0", false},
		{"218F6F4B651EC05844693D879D26AAB1C3768B32AE9EC7F545F55ABF33CBD295", false},
		{"g18f6f4b651ec05844693d879d26aab1c3768b32ae9ec7f545f55abf33cbd295", false},
	}
	for _, c := range cases {
		if got := IsCommitmentFormat(c.s); got != c.want {
			t.Errorf("%q: got %v, want %v", c.s, got, c.want)
		}
	}
}
