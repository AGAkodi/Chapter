// PKGPATH: gno.land/r/test/officeboard
package officeboard

import (
	"testing"

	"gno.land/p/nt/testutils/v0"

	el "gno.land/p/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/electionlogic"
	"gno.land/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter"
)

// A second realm runs nothing itself: users act through Chapter, then this
// realm reads the certified office holder with plain function calls.
func main(cur realm) {
	officer := testutils.TestAddress("officer")
	alice := testutils.TestAddress("alice")
	bob := testutils.TestAddress("bob")

	testing.SetRealm(testing.NewUserRealm(officer))
	chapter.CreateOrg(cross(cur), "club", "Book Club")
	println("before:", holder())

	now := int64(1234567890)
	testing.SetRealm(testing.NewUserRealm(officer))
	id := chapter.CreateElection(cross(cur), "club", "treasurer", now+10, now+20, now+20, now+30, now+40, 1)
	testing.SetRealm(testing.NewUserRealm(officer))
	chapter.AddVoters(cross(cur), "club", id, alice.String()+","+bob.String())

	testing.SkipHeights(2) // nomination
	testing.SetRealm(testing.NewUserRealm(officer))
	chapter.AddCandidate(cross(cur), "club", id, alice, "Alice")

	testing.SkipHeights(2) // voting
	testing.SetRealm(testing.NewUserRealm(bob))
	chapter.Commit(cross(cur), "club", id, el.Commitment("club", id, bob.String(), alice.String(), "bob-salt-0123456789"))

	testing.SkipHeights(2) // reveal
	testing.SetRealm(testing.NewUserRealm(bob))
	chapter.Reveal(cross(cur), "club", id, alice, "bob-salt-0123456789")

	testing.SkipHeights(2) // closed; certified by this code realm
	testing.SetRealm(testing.NewCodeRealm("gno.land/r/test/officeboard"))
	println("certify:", chapter.Certify(cross(cur), "club", id))

	println("after:", holder())
	r := chapter.ElectionResult("club", id)
	println("result:", r.Status, r.Winner == alice, r.Committed, r.Revealed)
	println("alice on roll:", chapter.IsOnRoll("club", id, alice))
}

// holder is what a consumer realm (for example a dues treasury) would call.
func holder() string {
	h, ok := chapter.OfficeHolder("club", "treasurer")
	if !ok {
		return "none"
	}
	return h.String()
}

// Output:
// before: none
// certify: Elected
// after: g1v9kxjcm9ta047h6lta047h6lta047h6lzd40gh
// result: Elected true 1 1
// alice on roll: true
