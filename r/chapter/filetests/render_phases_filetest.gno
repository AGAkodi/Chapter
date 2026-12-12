// PKGPATH: gno.land/r/test/viewer
package viewer

import (
	"testing"

	"gno.land/p/nt/testutils/v0"

	el "gno.land/p/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/electionlogic"
	"gno.land/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter"
)

// Prints the election page once in every time-based phase: Draft,
// Nomination, Gap, Voting, Reveal, Closed and Certified.
func main(cur realm) {
	officer := testutils.TestAddress("officer")
	ada := testutils.TestAddress("ada")
	ben := testutils.TestAddress("ben")
	cy := testutils.TestAddress("cy")
	page := "org/namteco/e/1"

	testing.SetRealm(testing.NewUserRealm(officer))
	chapter.CreateOrg(cross(cur), "namteco", "NAMTECO Demo")
	now := int64(1234567890)
	testing.SetRealm(testing.NewUserRealm(officer))
	chapter.CreateElection(cross(cur), "namteco", "class-rep", now+10, now+20, now+30, now+40, now+50, 2)
	testing.SetRealm(testing.NewUserRealm(officer))
	chapter.AddVoters(cross(cur), "namteco", "1", ada.String()+","+ben.String()+","+cy.String())
	println("=== DRAFT")
	println(chapter.Render(page))

	testing.SkipHeights(2)
	testing.SetRealm(testing.NewUserRealm(officer))
	chapter.AddCandidate(cross(cur), "namteco", "1", ada, "Ada *Obi* | chair & treasurer")
	testing.SetRealm(testing.NewUserRealm(officer))
	chapter.AddCandidate(cross(cur), "namteco", "1", ben, "Ben Eze")
	println("=== NOMINATION")
	println(chapter.Render(page))

	testing.SkipHeights(2)
	testing.SetRealm(testing.NewUserRealm(ada))
	chapter.AttestRoll(cross(cur), "namteco", "1", chapter.RollHash("namteco", "1"))
	println("=== GAP")
	println(chapter.Render(page))

	testing.SkipHeights(2)
	for _, v := range []address{ada, ben, cy} {
		testing.SetRealm(testing.NewUserRealm(v))
		chapter.Commit(cross(cur), "namteco", "1", el.Commitment("namteco", "1", v.String(), ada.String(), "salt-0123456789abcdef"))
	}
	println("=== VOTING")
	println(chapter.Render(page))

	testing.SkipHeights(2)
	for _, v := range []address{ada, ben} {
		testing.SetRealm(testing.NewUserRealm(v))
		chapter.Reveal(cross(cur), "namteco", "1", ada, "salt-0123456789abcdef")
	}
	println("=== REVEAL")
	println(chapter.Render(page))

	testing.SkipHeights(2)
	println("=== CLOSED")
	println(chapter.Render(page))

	testing.SetRealm(testing.NewUserRealm(cy))
	chapter.Certify(cross(cur), "namteco", "1")
	println("=== CERTIFIED")
	println(chapter.Render(page))
	println("=== BALLOTS")
	println(chapter.Render(page + "/ballots"))
	println("=== ROLL")
	println(chapter.Render(page + "/roll"))
}

// Output:
// === DRAFT
// # NAMTECO Demo: election 1 for class-rep
//
// [Home](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter) / [NAMTECO Demo](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco) / Election 1
//
// **Phase: Draft.** The officer is preparing the roll. Check that your address is on it before nomination opens.
//
// ## Timetable
//
// Fixed at creation. It cannot be changed.
//
// | Step | Opens | Closes |
// |---|---|---|
// | Nomination | 2009-02-13 23:31:40 UTC | 2009-02-13 23:31:50 UTC |
// | Seal your vote (commit) | 2009-02-13 23:32:00 UTC | 2009-02-13 23:32:10 UTC |
// | Open your vote (reveal) | 2009-02-13 23:32:10 UTC | 2009-02-13 23:32:20 UTC |
//
// - Officer: `g1danxv6trv4e97h6lta047h6lta047h6lhq2ymn`
// - Quorum (opened votes needed): 2
//
// ## Voter roll
//
// - Voters on the roll: 3 ([see the roll](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco/e/1/roll))
// - Roll hash: fixed when nomination opens
// - 0 of 0 candidates have attested the roll hash
//
// ## Candidates
//
// No candidates yet.
//
// ## Ballots
//
// | Sealed | Opened | Not opened |
// |---|---|---|
// | 0 | 0 | 0 |
//
// Only opened votes are counted. Opened votes are public: [see opened ballots](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco/e/1/ballots).
//
// ## Result
//
// No result yet. Certification is possible after 2009-02-13 23:32:20 UTC.
//
// ## How to verify
//
// - The roll hash is sha256 of `chapter/roll/v1`, a newline, and the sorted roll addresses joined by newlines, in lowercase hex.
// - A sealed vote is sha256 of `chapter/v1|namteco|1|<voter>|<candidate>|<salt>` in lowercase hex.
// - Every action emits an event, and every transaction is public on the chain.
//
// === NOMINATION
// # NAMTECO Demo: election 1 for class-rep
//
// [Home](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter) / [NAMTECO Demo](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco) / Election 1
//
// **Phase: Nomination.** The officer is adding candidates from the roll. The roll is frozen.
//
// ## Timetable
//
// Fixed at creation. It cannot be changed.
//
// | Step | Opens | Closes |
// |---|---|---|
// | Nomination | 2009-02-13 23:31:40 UTC | 2009-02-13 23:31:50 UTC |
// | Seal your vote (commit) | 2009-02-13 23:32:00 UTC | 2009-02-13 23:32:10 UTC |
// | Open your vote (reveal) | 2009-02-13 23:32:10 UTC | 2009-02-13 23:32:20 UTC |
//
// - Officer: `g1danxv6trv4e97h6lta047h6lta047h6lhq2ymn`
// - Quorum (opened votes needed): 2
//
// ## Voter roll
//
// - Voters on the roll: 3 ([see the roll](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco/e/1/roll))
// - Roll hash (frozen): `8b5e56366105c5936ed2cf972ecee00cc74b8657d17cf6715c014e1ab58ae576`
// - 0 of 2 candidates have attested the roll hash
//
// ## Candidates
//
// | Candidate | Address | Attested roll |
// |---|---|---|
// | Ada \*Obi\* \| chair \& treasurer | `g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6` | no |
// | Ben Eze | `g1vfjkuh6lta047h6lta047h6lta047h6lqmsqmg` | no |
//
// ## Ballots
//
// | Sealed | Opened | Not opened |
// |---|---|---|
// | 0 | 0 | 0 |
//
// Only opened votes are counted. Opened votes are public: [see opened ballots](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco/e/1/ballots).
//
// ## Result
//
// No result yet. Certification is possible after 2009-02-13 23:32:20 UTC.
//
// ## How to verify
//
// - The roll hash is sha256 of `chapter/roll/v1`, a newline, and the sorted roll addresses joined by newlines, in lowercase hex.
// - A sealed vote is sha256 of `chapter/v1|namteco|1|<voter>|<candidate>|<salt>` in lowercase hex.
// - Every action emits an event, and every transaction is public on the chain.
//
// === GAP
// # NAMTECO Demo: election 1 for class-rep
//
// [Home](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter) / [NAMTECO Demo](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco) / Election 1
//
// **Phase: Gap.** Nomination is closed. Candidates can attest the roll hash. Voting opens soon.
//
// ## Timetable
//
// Fixed at creation. It cannot be changed.
//
// | Step | Opens | Closes |
// |---|---|---|
// | Nomination | 2009-02-13 23:31:40 UTC | 2009-02-13 23:31:50 UTC |
// | Seal your vote (commit) | 2009-02-13 23:32:00 UTC | 2009-02-13 23:32:10 UTC |
// | Open your vote (reveal) | 2009-02-13 23:32:10 UTC | 2009-02-13 23:32:20 UTC |
//
// - Officer: `g1danxv6trv4e97h6lta047h6lta047h6lhq2ymn`
// - Quorum (opened votes needed): 2
//
// ## Voter roll
//
// - Voters on the roll: 3 ([see the roll](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco/e/1/roll))
// - Roll hash (frozen): `8b5e56366105c5936ed2cf972ecee00cc74b8657d17cf6715c014e1ab58ae576`
// - 1 of 2 candidates have attested the roll hash
//
// ## Candidates
//
// | Candidate | Address | Attested roll |
// |---|---|---|
// | Ada \*Obi\* \| chair \& treasurer | `g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6` | yes |
// | Ben Eze | `g1vfjkuh6lta047h6lta047h6lta047h6lqmsqmg` | no |
//
// ## Ballots
//
// | Sealed | Opened | Not opened |
// |---|---|---|
// | 0 | 0 | 0 |
//
// Only opened votes are counted. Opened votes are public: [see opened ballots](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco/e/1/ballots).
//
// ## Result
//
// No result yet. Certification is possible after 2009-02-13 23:32:20 UTC.
//
// ## How to verify
//
// - The roll hash is sha256 of `chapter/roll/v1`, a newline, and the sorted roll addresses joined by newlines, in lowercase hex.
// - A sealed vote is sha256 of `chapter/v1|namteco|1|<voter>|<candidate>|<salt>` in lowercase hex.
// - Every action emits an event, and every transaction is public on the chain.
//
// === VOTING
// # NAMTECO Demo: election 1 for class-rep
//
// [Home](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter) / [NAMTECO Demo](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco) / Election 1
//
// **Phase: Voting.** Seal your vote now with the vote link below. Keep your salt: you need it to open your vote later.
//
// ## Timetable
//
// Fixed at creation. It cannot be changed.
//
// | Step | Opens | Closes |
// |---|---|---|
// | Nomination | 2009-02-13 23:31:40 UTC | 2009-02-13 23:31:50 UTC |
// | Seal your vote (commit) | 2009-02-13 23:32:00 UTC | 2009-02-13 23:32:10 UTC |
// | Open your vote (reveal) | 2009-02-13 23:32:10 UTC | 2009-02-13 23:32:20 UTC |
//
// - Officer: `g1danxv6trv4e97h6lta047h6lta047h6lhq2ymn`
// - Quorum (opened votes needed): 2
//
// ## Voter roll
//
// - Voters on the roll: 3 ([see the roll](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco/e/1/roll))
// - Roll hash (frozen): `8b5e56366105c5936ed2cf972ecee00cc74b8657d17cf6715c014e1ab58ae576`
// - 1 of 2 candidates have attested the roll hash
//
// ## Candidates
//
// | Candidate | Address | Attested roll |
// |---|---|---|
// | Ada \*Obi\* \| chair \& treasurer | `g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6` | yes |
// | Ben Eze | `g1vfjkuh6lta047h6lta047h6lta047h6lqmsqmg` | no |
//
// **[Vote in this election](https://agakodi.github.io/Chapter/helper.html?net=&r=gno.land%2Fr%2Fg1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5%2Fchapter&org=namteco&e=1&c=g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6%3AAda%20%2AObi%2A%20%7C%20chair%20%26%20treasurer&c=g1vfjkuh6lta047h6lta047h6lta047h6lqmsqmg%3ABen%20Eze)**: the ballot helper opens with these candidates. Pick a name, connect your wallet, and seal or open your vote.
//
// ## Ballots
//
// | Sealed | Opened | Not opened |
// |---|---|---|
// | 3 | 0 | 3 |
//
// Only opened votes are counted. Opened votes are public: [see opened ballots](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco/e/1/ballots).
//
// ## Result
//
// No result yet. Certification is possible after 2009-02-13 23:32:20 UTC.
//
// ## How to verify
//
// - The roll hash is sha256 of `chapter/roll/v1`, a newline, and the sorted roll addresses joined by newlines, in lowercase hex.
// - A sealed vote is sha256 of `chapter/v1|namteco|1|<voter>|<candidate>|<salt>` in lowercase hex.
// - Every action emits an event, and every transaction is public on the chain.
//
// === REVEAL
// # NAMTECO Demo: election 1 for class-rep
//
// [Home](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter) / [NAMTECO Demo](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco) / Election 1
//
// **Phase: Reveal.** Open your vote now with the vote link below, the same candidate and your salt. A sealed vote that is not opened is not counted.
//
// ## Timetable
//
// Fixed at creation. It cannot be changed.
//
// | Step | Opens | Closes |
// |---|---|---|
// | Nomination | 2009-02-13 23:31:40 UTC | 2009-02-13 23:31:50 UTC |
// | Seal your vote (commit) | 2009-02-13 23:32:00 UTC | 2009-02-13 23:32:10 UTC |
// | Open your vote (reveal) | 2009-02-13 23:32:10 UTC | 2009-02-13 23:32:20 UTC |
//
// - Officer: `g1danxv6trv4e97h6lta047h6lta047h6lhq2ymn`
// - Quorum (opened votes needed): 2
//
// ## Voter roll
//
// - Voters on the roll: 3 ([see the roll](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco/e/1/roll))
// - Roll hash (frozen): `8b5e56366105c5936ed2cf972ecee00cc74b8657d17cf6715c014e1ab58ae576`
// - 1 of 2 candidates have attested the roll hash
//
// ## Candidates
//
// | Candidate | Address | Attested roll | Opened votes |
// |---|---|---|---|
// | Ada \*Obi\* \| chair \& treasurer | `g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6` | yes | 2 |
// | Ben Eze | `g1vfjkuh6lta047h6lta047h6lta047h6lqmsqmg` | no | 0 |
//
// **[Vote in this election](https://agakodi.github.io/Chapter/helper.html?net=&r=gno.land%2Fr%2Fg1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5%2Fchapter&org=namteco&e=1&c=g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6%3AAda%20%2AObi%2A%20%7C%20chair%20%26%20treasurer&c=g1vfjkuh6lta047h6lta047h6lta047h6lqmsqmg%3ABen%20Eze)**: the ballot helper opens with these candidates. Pick a name, connect your wallet, and seal or open your vote.
//
// ## Ballots
//
// | Sealed | Opened | Not opened |
// |---|---|---|
// | 3 | 2 | 1 |
//
// Only opened votes are counted. Opened votes are public: [see opened ballots](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco/e/1/ballots).
//
// ## Result
//
// No result yet. Certification is possible after 2009-02-13 23:32:20 UTC.
//
// ## How to verify
//
// - The roll hash is sha256 of `chapter/roll/v1`, a newline, and the sorted roll addresses joined by newlines, in lowercase hex.
// - A sealed vote is sha256 of `chapter/v1|namteco|1|<voter>|<candidate>|<salt>` in lowercase hex.
// - Every action emits an event, and every transaction is public on the chain.
//
// === CLOSED
// # NAMTECO Demo: election 1 for class-rep
//
// [Home](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter) / [NAMTECO Demo](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco) / Election 1
//
// **Phase: Closed.** The reveal deadline has passed. Anyone can certify the result now.
//
// ## Timetable
//
// Fixed at creation. It cannot be changed.
//
// | Step | Opens | Closes |
// |---|---|---|
// | Nomination | 2009-02-13 23:31:40 UTC | 2009-02-13 23:31:50 UTC |
// | Seal your vote (commit) | 2009-02-13 23:32:00 UTC | 2009-02-13 23:32:10 UTC |
// | Open your vote (reveal) | 2009-02-13 23:32:10 UTC | 2009-02-13 23:32:20 UTC |
//
// - Officer: `g1danxv6trv4e97h6lta047h6lta047h6lhq2ymn`
// - Quorum (opened votes needed): 2
//
// ## Voter roll
//
// - Voters on the roll: 3 ([see the roll](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco/e/1/roll))
// - Roll hash (frozen): `8b5e56366105c5936ed2cf972ecee00cc74b8657d17cf6715c014e1ab58ae576`
// - 1 of 2 candidates have attested the roll hash
//
// ## Candidates
//
// | Candidate | Address | Attested roll | Opened votes |
// |---|---|---|---|
// | Ada \*Obi\* \| chair \& treasurer | `g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6` | yes | 2 |
// | Ben Eze | `g1vfjkuh6lta047h6lta047h6lta047h6lqmsqmg` | no | 0 |
//
// ## Ballots
//
// | Sealed | Opened | Not opened |
// |---|---|---|
// | 3 | 2 | 1 |
//
// Only opened votes are counted. Opened votes are public: [see opened ballots](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco/e/1/ballots).
//
// ## Result
//
// Not certified yet. Anyone can call `Certify` now.
//
// ## How to verify
//
// - The roll hash is sha256 of `chapter/roll/v1`, a newline, and the sorted roll addresses joined by newlines, in lowercase hex.
// - A sealed vote is sha256 of `chapter/v1|namteco|1|<voter>|<candidate>|<salt>` in lowercase hex.
// - Every action emits an event, and every transaction is public on the chain.
//
// === CERTIFIED
// # NAMTECO Demo: election 1 for class-rep
//
// [Home](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter) / [NAMTECO Demo](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco) / Election 1
//
// **Phase: Certified.** The result is certified and final.
//
// ## Timetable
//
// Fixed at creation. It cannot be changed.
//
// | Step | Opens | Closes |
// |---|---|---|
// | Nomination | 2009-02-13 23:31:40 UTC | 2009-02-13 23:31:50 UTC |
// | Seal your vote (commit) | 2009-02-13 23:32:00 UTC | 2009-02-13 23:32:10 UTC |
// | Open your vote (reveal) | 2009-02-13 23:32:10 UTC | 2009-02-13 23:32:20 UTC |
//
// - Officer: `g1danxv6trv4e97h6lta047h6lta047h6lhq2ymn`
// - Quorum (opened votes needed): 2
//
// ## Voter roll
//
// - Voters on the roll: 3 ([see the roll](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco/e/1/roll))
// - Roll hash (frozen): `8b5e56366105c5936ed2cf972ecee00cc74b8657d17cf6715c014e1ab58ae576`
// - 1 of 2 candidates have attested the roll hash
//
// ## Candidates
//
// | Candidate | Address | Attested roll | Opened votes |
// |---|---|---|---|
// | Ada \*Obi\* \| chair \& treasurer | `g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6` | yes | 2 |
// | Ben Eze | `g1vfjkuh6lta047h6lta047h6lta047h6lqmsqmg` | no | 0 |
//
// ## Ballots
//
// | Sealed | Opened | Not opened |
// |---|---|---|
// | 3 | 2 | 1 |
//
// Only opened votes are counted. Opened votes are public: [see opened ballots](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco/e/1/ballots).
//
// ## Result
//
// **Elected:** Ada \*Obi\* | chair \& treasurer (`g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6`) with 2 of 2 opened votes.
//
// - Sealed: 3, opened: 2, quorum: 2
// - Certified: 2009-02-13 23:32:20 UTC
// - Roll hash at certification: `8b5e56366105c5936ed2cf972ecee00cc74b8657d17cf6715c014e1ab58ae576`
//
// ## How to verify
//
// - The roll hash is sha256 of `chapter/roll/v1`, a newline, and the sorted roll addresses joined by newlines, in lowercase hex.
// - A sealed vote is sha256 of `chapter/v1|namteco|1|<voter>|<candidate>|<salt>` in lowercase hex.
// - Every action emits an event, and every transaction is public on the chain.
//
// === BALLOTS
// # Opened ballots: election 1
//
// [Back to the election](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco/e/1)
//
// Each opened vote is public. Sealed votes that were never opened are listed without a choice.
//
// | Voter | Sealed hash | Opened for |
// |---|---|---|
// | `g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6` | `58af1ff718bcbba1539b0d31825bdb2c6a2d183bc79be4224f87c648b5d7fc40` | Ada \*Obi\* \| chair \& treasurer (`g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6`) |
// | `g1vdu47h6lta047h6lta047h6lta047h6lpyh6he` | `a7a1879de7662d7c96d3b537ad15e7c9d5fd54768d4a4e07934c92bd84dd1f70` | not opened |
// | `g1vfjkuh6lta047h6lta047h6lta047h6lqmsqmg` | `4446e9c0089f440d94e78992697348f0d3d3d730361005d030bfbbb4c5335f94` | Ada \*Obi\* \| chair \& treasurer (`g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6`) |
//
// === ROLL
// # Voter roll: election 1
//
// [Back to the election](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/namteco/e/1)
//
// Roll hash: `8b5e56366105c5936ed2cf972ecee00cc74b8657d17cf6715c014e1ab58ae576`
//
// 3 addresses, in the sorted order used for the hash:
//
// 1. `g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6`
// 2. `g1vdu47h6lta047h6lta047h6lta047h6lpyh6he`
// 3. `g1vfjkuh6lta047h6lta047h6lta047h6lqmsqmg`
