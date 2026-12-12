// PKGPATH: gno.land/r/test/pages
package pages

import (
	"testing"

	"gno.land/p/nt/testutils/v0"

	el "gno.land/p/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/electionlogic"
	"gno.land/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter"
)

// Cancelled election, a certified office, and the other routes.
func main(cur realm) {
	officer := testutils.TestAddress("officer")
	ada := testutils.TestAddress("ada")
	now := int64(1234567890)

	println("=== HOME EMPTY")
	println(chapter.Render(""))

	testing.SetRealm(testing.NewUserRealm(officer))
	chapter.CreateOrg(cross(cur), "chess-club", "Chess [Club] <b>")
	testing.SetRealm(testing.NewUserRealm(officer))
	chapter.CreateElection(cross(cur), "chess-club", "captain", now+10, now+20, now+20, now+30, now+40, 1)
	testing.SetRealm(testing.NewUserRealm(officer))
	chapter.CreateElection(cross(cur), "chess-club", "captain", now+10, now+20, now+20, now+30, now+40, 1)
	testing.SetRealm(testing.NewUserRealm(officer))
	chapter.AddVoters(cross(cur), "chess-club", "2", ada.String())
	testing.SetRealm(testing.NewUserRealm(officer))
	chapter.Cancel(cross(cur), "chess-club", "1", "Wrong office *name*")

	testing.SkipHeights(2)
	testing.SetRealm(testing.NewUserRealm(officer))
	chapter.AddCandidate(cross(cur), "chess-club", "2", ada, "Ada")
	testing.SkipHeights(2)
	testing.SetRealm(testing.NewUserRealm(ada))
	chapter.Commit(cross(cur), "chess-club", "2", el.Commitment("chess-club", "2", ada.String(), ada.String(), "salt-0123456789abcdef"))
	testing.SkipHeights(2)
	testing.SetRealm(testing.NewUserRealm(ada))
	chapter.Reveal(cross(cur), "chess-club", "2", ada, "salt-0123456789abcdef")
	testing.SkipHeights(2)
	testing.SetRealm(testing.NewUserRealm(ada))
	chapter.Certify(cross(cur), "chess-club", "2")

	println("=== CANCELLED")
	println(chapter.Render("org/chess-club/e/1"))
	println("=== HOME")
	println(chapter.Render(""))
	println("=== ORG")
	println(chapter.Render("org/chess-club"))
	println("=== OFFICE")
	println(chapter.Render("org/chess-club/office/captain"))
	println("=== ABOUT")
	println(chapter.Render("about"))
	println("=== UNKNOWN")
	println(chapter.Render("nope/x"))
	println("=== MISSING ORG")
	println(chapter.Render("org/missing"))
	println("=== MISSING ELECTION")
	println(chapter.Render("org/chess-club/e/99"))
	println("=== TRAILING SLASH AND QUERY")
	println(chapter.Render("org/chess-club/office/captain/?x=1") == chapter.Render("org/chess-club/office/captain"))
}

// Output:
// === HOME EMPTY
// # Chapter
//
// Elections for small organisations, with every rule enforced by this realm and every step public.
//
// ## How it works
//
// 1. An officer creates an election with a fixed timetable and a voter roll.
// 2. When nomination opens, the roll is frozen and its hash is fixed. The officer adds candidates from the roll, each with a name. Candidates can attest that they checked the roll.
// 3. During voting, each voter seals a vote: a hash of their choice and a secret salt.
// 4. During reveal, each voter opens the vote by sending the choice and the salt. Only opened votes count.
// 5. After the reveal deadline anyone can certify the result. An elected winner becomes the office holder, which other realms can read.
//
// Votes are public after they are opened. This is not a secret ballot. Read [limits and trust model](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:about).
//
// ## Organisations
//
// No organisations yet.
//
// === CANCELLED
// # Chess \[Club\] \<b\>: election 1 for captain
//
// [Home](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter) / [Chess \[Club\] \<b\>](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/chess-club) / Election 1
//
// **Phase: Cancelled.** This election was cancelled by the officer. Nothing more can happen.
//
// > Cancelled on 2009-02-13 23:31:30 UTC. Reason: Wrong office \*name\*
//
// ## Timetable
//
// Fixed at creation. It cannot be changed.
//
// | Step | Opens | Closes |
// |---|---|---|
// | Nomination | 2009-02-13 23:31:40 UTC | 2009-02-13 23:31:50 UTC |
// | Seal your vote (commit) | 2009-02-13 23:31:50 UTC | 2009-02-13 23:32:00 UTC |
// | Open your vote (reveal) | 2009-02-13 23:32:00 UTC | 2009-02-13 23:32:10 UTC |
//
// - Officer: `g1danxv6trv4e97h6lta047h6lta047h6lhq2ymn`
// - Quorum (opened votes needed): 1
//
// ## Voter roll
//
// - Voters on the roll: 0 ([see the roll](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/chess-club/e/1/roll))
// - Roll hash: not stored, the election was cancelled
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
// Only opened votes are counted. Opened votes are public: [see opened ballots](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/chess-club/e/1/ballots).
//
// ## Result
//
// No result. The election was cancelled.
//
// ## How to verify
//
// - The roll hash is sha256 of `chapter/roll/v1`, a newline, and the sorted roll addresses joined by newlines, in lowercase hex.
// - A sealed vote is sha256 of `chapter/v1|chess-club|1|<voter>|<candidate>|<salt>` in lowercase hex.
// - Every action emits an event, and every transaction is public on the chain.
//
// === HOME
// # Chapter
//
// Elections for small organisations, with every rule enforced by this realm and every step public.
//
// ## How it works
//
// 1. An officer creates an election with a fixed timetable and a voter roll.
// 2. When nomination opens, the roll is frozen and its hash is fixed. The officer adds candidates from the roll, each with a name. Candidates can attest that they checked the roll.
// 3. During voting, each voter seals a vote: a hash of their choice and a secret salt.
// 4. During reveal, each voter opens the vote by sending the choice and the salt. Only opened votes count.
// 5. After the reveal deadline anyone can certify the result. An elected winner becomes the office holder, which other realms can read.
//
// Votes are public after they are opened. This is not a secret ballot. Read [limits and trust model](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:about).
//
// ## Organisations
//
// | Organisation | Slug | Elections |
// |---|---|---|
// | [Chess \[Club\] \<b\>](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/chess-club) | `chess-club` | 2 |
//
// === ORG
// # Chess \[Club\] \<b\>
//
// [Home](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter)
//
// - Slug: `chess-club`
// - Officer: `g1danxv6trv4e97h6lta047h6lta047h6lhq2ymn`
// - Created: 2009-02-13 23:31:30 UTC
//
// ## Offices
//
// | Office | Current holder |
// |---|---|
// | [captain](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/chess-club/office/captain) | Ada (`g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6`) |
//
// ## Elections
//
// | Election | Office | Phase | Voting opens |
// |---|---|---|---|
// | [Election 2](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/chess-club/e/2) | captain | Certified | 2009-02-13 23:31:50 UTC |
// | [Election 1](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/chess-club/e/1) | captain | Cancelled | 2009-02-13 23:31:50 UTC |
//
// === OFFICE
// # Chess \[Club\] \<b\>: captain
//
// [Home](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter) / [Chess \[Club\] \<b\>](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/chess-club) / captain
//
// **Current holder:** Ada (`g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6`), since 2009-02-13 23:32:10 UTC ([election 2](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/chess-club/e/2))
//
// Other realms can read this with `OfficeHolder("chess-club", "captain")`.
//
// ## All terms
//
// | From | Holder | Election |
// |---|---|---|
// | 2009-02-13 23:32:10 UTC | Ada (`g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6`) | [2](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/chess-club/e/2) |
//
// === ABOUT
// # Limits and trust model
//
// [Home](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter)
//
// ## What this realm enforces
//
// - The timetable is fixed when the election is created. No function can change it.
// - The roll can change only before nomination starts. After that it is frozen and its hash is public.
// - Only voters on the roll can be candidates, seal and open votes, and each can open one vote.
// - A vote counts only if the opened choice and salt match the sealed hash.
// - Anyone can certify after the reveal deadline. The result is computed here, not announced by a person.
// - The officer adds the candidates, but cannot be on the roll, be a candidate, or vote in their own election.
//
// ## What it cannot fix
//
// - Not a secret ballot. Votes are public after they are opened and tied to addresses. Vote buying and coercion remain possible.
// - The roll is only as honest as the officer. Chapter makes the officer's actions public. It cannot decide who should be on the roll.
// - Opened votes show a running tally, so voters can see partial results and may choose not to open their vote.
// - Block time is approximate. Windows are only as precise as block time.
// - Anyone with access to a voter's key can vote as that voter.
// - The office holder is the winner of the most recently certified election for that office. A void or tied result leaves the previous holder in place.
// - Chapter is new and has not had an independent security audit. Start with low-stakes elections.
//
// === UNKNOWN
// # Page not found
//
// This page does not exist. Go to [the home page](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter).
//
// === MISSING ORG
// # Organisation not found
//
// No organisation uses that slug. Go to [the home page](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter).
//
// === MISSING ELECTION
// # Election not found
//
// [Back to Chess \[Club\] \<b\>](/r/g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5/chapter:org/chess-club)
//
// === TRAILING SLASH AND QUERY
// true
