package electionlogic

import "testing"

func TestValidateSlug(t *testing.T) {
	cases := []struct {
		s    string
		want error
	}{
		{"abc", nil},
		{"namteco", nil},
		{"student-union-2026", nil},
		{"abcdefghijklmnopqrstuvwxyz012345", nil}, // 32
		{"ab", ErrSlugLength},
		{"", ErrSlugLength},
		{"abcdefghijklmnopqrstuvwxyz0123456", ErrSlugLength}, // 33
		{"Namteco", ErrSlugCharacters},
		{"nam_teco", ErrSlugCharacters},
		{"nam teco", ErrSlugCharacters},
		{"nam/teco", ErrSlugCharacters},
		{"nam|teco", ErrSlugCharacters},
	}
	for _, c := range cases {
		if got := ValidateSlug(c.s); got != c.want {
			t.Errorf("%q: got %v, want %v", c.s, got, c.want)
		}
	}
}

func TestValidateText(t *testing.T) {
	long := ""
	for i := 0; i < MaxStatementLen; i++ {
		long += "é" // 2 bytes, 1 character
	}
	cases := []struct {
		name string
		s    string
		want error
	}{
		{"ok", "I will publish every meeting minute.", nil},
		{"empty", "", ErrTextEmpty},
		{"max runes", long, nil},
		{"too long", long + "x", ErrTextTooLong},
		{"newline", "line one\nline two", ErrTextNewline},
		{"carriage return", "a\rb", ErrTextNewline},
		{"invalid utf8", string([]byte{0xff, 0xfe}), ErrTextInvalid},
	}
	for _, c := range cases {
		if got := ValidateText(c.s, MaxStatementLen); got != c.want {
			t.Errorf("%s: got %v, want %v", c.name, got, c.want)
		}
	}
}
