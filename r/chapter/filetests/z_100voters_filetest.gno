// PKGPATH: gno.land/r/test/load
package load

import (
	"strconv"
	"testing"

	"gno.land/p/nt/testutils/v0"

	el "gno.land/p/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/electionlogic"
	"gno.land/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter"
)

// A 100-voter election run end to end in one test transaction, to record
// total gas and realm storage. Per-call gas on a node is in the README.
func main(cur realm) {
	officer := testutils.TestAddress("officer")
	var voters []address
	list := ""
	for i := 0; i < 100; i++ {
		v := testutils.TestAddress("voter" + strconv.Itoa(i))
		voters = append(voters, v)
		if i > 0 {
			list += ","
		}
		list += v.String()
	}
	now := int64(1234567890)
	testing.SetRealm(testing.NewUserRealm(officer))
	chapter.CreateOrg(cross(cur), "big-union", "Big Union")
	testing.SetRealm(testing.NewUserRealm(officer))
	id := chapter.CreateElection(cross(cur), "big-union", "president", now+10, now+20, now+20, now+30, now+40, 50)
	testing.SetRealm(testing.NewUserRealm(officer))
	chapter.AddVoters(cross(cur), "big-union", id, list)

	testing.SkipHeights(2)
	for i := 0; i < 3; i++ {
		testing.SetRealm(testing.NewUserRealm(officer))
		chapter.AddCandidate(cross(cur), "big-union", id, voters[i], "Candidate number "+strconv.Itoa(i))
	}
	testing.SkipHeights(2)
	for i, v := range voters {
		c := voters[i%3]
		testing.SetRealm(testing.NewUserRealm(v))
		chapter.Commit(cross(cur), "big-union", id, el.Commitment("big-union", id, v.String(), c.String(), "salt-"+strconv.Itoa(i)+"-abcdefghijklmnop"))
	}
	testing.SkipHeights(2)
	for i, v := range voters {
		testing.SetRealm(testing.NewUserRealm(v))
		chapter.Reveal(cross(cur), "big-union", id, voters[i%3], "salt-"+strconv.Itoa(i)+"-abcdefghijklmnop")
	}
	testing.SkipHeights(2)
	testing.SetRealm(testing.NewUserRealm(officer))
	println(chapter.Certify(cross(cur), "big-union", id))
	r := chapter.ElectionResult("big-union", id)
	println(r.Committed, r.Revealed, r.Winner == voters[0])
}

// Output:
// Elected
// 100 100 true

// Storage:
// gno.land/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter: 332628
// gno.land/r/test/load: 0

// Gas:
// 489817610
