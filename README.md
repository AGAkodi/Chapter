# Chapter

Chapter is a Gno.land realm for small-organisation elections: student unions, departments, clubs. The timetable is fixed when the election is created, the voter roll freezes when nomination opens, votes are sealed and then opened, and anyone can certify the count. A certified result writes an office holder that other realms can import and check.

Each election renders as a plain Markdown page in gnoweb that anyone can read, screenshot and print.

- Mainnet realm: `gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter` (`gnoland-1`), live at https://gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter
- Testnet realm: `gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter/v2` (Onyx testnet, `onyx-1`; the first version, without named candidates, stays at `chapter`). Deploy steps: [docs/deploy.md](docs/deploy.md)
- Pure package: `gno.land/p/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/electionlogic`
- Live pages: https://onyx.testnets.gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter/v2
- Ballot helper: https://chapter-gnome.vercel.app/helper.html (landing page: https://chapter-gnome.vercel.app/)
- Run an election (for the election head): https://chapter-gnome.vercel.app/organise.html
- Demo video: https://youtu.be/DPdYIxg0TGY

### Demo election on Onyx

[Election 5 of "Chapter Demo Union"](https://onyx.testnets.gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter/v2:org/chapter-demo/e/5) ran on the testnet (realm `chapter/v2`) on 12 Dec 2026 with 12 demo wallets. Elections 1 to 4 of the same organisation stopped part way during testnet RPC outages and were never certified. These are demo wallets made by `scripts/seed-testnet.sh`, not real voters. The officer added three named candidates and all attested the roll hash. All 12 votes were sealed and opened, and the result was certified: Elected, 8 of 12. Five attacks were refused on the chain with their exact messages (roll edit after nomination, early reveal, wrong salt, double reveal, early certify). The outputs are in [docs/demo-onyx](docs/demo-onyx).

Chapter is an entry for the Gnome Tavern hackathon. It is not affiliated with Gno.land.

## Why

Student and association elections in Nigeria are often disputed. News reports describe allegations of timetables changed mid-process, committees appointed without consensus, and results released outside the agreed process (reports concern FUOYE, UI, OOU, AAU Ekpoma and UNIZIK, among others). These are allegations, not established facts.

A contract can remove some of the room for dispute:

- The timetable cannot change after the election is created.
- The roll cannot be edited silently after nomination opens. Its hash is public and candidates can attest to it.
- Every vote that counts can be checked against its seal. The count is public and anyone can certify it.

It cannot fix who controls the roll, vote buying, coercion, or a stolen key. See [Limits](#limits).

## How an election runs

![Phases: Draft, Nomination, Gap, Voting, Reveal, Closed, Certified. Cancel is possible before voting opens.](docs/phases.svg)

| Phase | Who acts | What happens |
|---|---|---|
| Draft | officer | `AddVoters`, `RemoveVoter` build the roll |
| Nomination | officer | `AddCandidate` adds a voter from the roll with the name voters will see. The roll freezes at the first call (or `FreezeRoll`, which anyone may call) |
| Nomination or Gap | candidates | `AttestRoll` with the roll hash they checked |
| Voting | roll members | `Commit` a sealed vote. It can be replaced until voting closes |
| Reveal | roll members | `Reveal` the candidate and salt. The realm recomputes the seal and counts the vote |
| Closed | anyone | `Certify` computes Elected, Tied or Void |
| Certified | other realms | read `OfficeHolder` and `ElectionResult` |

The officer can `Cancel` with a public reason, but only before voting opens.

A sealed vote is `sha256("chapter/v1|<org>|<election id>|<voter address>|<candidate address>|<salt>")` in lowercase hex. Because the voter and election are inside the hash, a seal copied from someone else cannot be opened by the copier.

## Step by step

The election head can do steps 1 to 3 in the browser on the [Run an election](web/organise.html) page: connect Adena, create the election with its five times, paste the voters' addresses, add each candidate with a name, and copy the election link to share. Each step is one transaction that Adena shows before sending, and the page checks the same rules as the realm first. Like the helper it makes no network calls of its own.

The examples below use gnokey. Replace `<rpc>` with `https://rpc.onyx.testnets.gno.land:443`, `<realm>` with the realm path above, and `<key>` with your key name. Run each call with `-simulate only` first to see the gas, as the [gas docs](https://docs.gno.land/resources/gas-fees) recommend.

1. Officer creates the organisation and the election. Times are unix seconds of block time.
   ```sh
   gnokey maketx call -pkgpath <realm> -func CreateOrg -args namteco -args "NAMTECO" \
     -gas-fee 20000ugnot -gas-wanted 20000000 -broadcast -chainid onyx-1 -remote <rpc> <key>
   gnokey maketx call -pkgpath <realm> -func CreateElection -args namteco -args class-rep \
     -args 1797000000 -args 1797086400 -args 1797090000 -args 1797176400 -args 1797262800 -args 5 \
     -gas-fee 20000ugnot -gas-wanted 20000000 -broadcast -chainid onyx-1 -remote <rpc> <key>
   ```
   The arguments after the office are nomination start, nomination end, voting start, voting end, reveal end and the quorum (opened votes needed). The call returns the election number.
2. Officer adds the roll, up to 100 addresses per call, comma separated: `-func AddVoters -args namteco -args 1 -args g1...,g1...,g1...`
3. During nomination the officer adds each candidate, a voter on the roll, with a name: `-func AddCandidate -args namteco -args 1 -args g1... -args "Ada Obi"`. Names are unique within an election and at most 64 characters. Candidates then check the roll hash on the election page and attest: `-func AttestRoll -args namteco -args 1 -args <roll hash>`.
4. During voting the election page shows a **Vote in this election** link. It opens the [ballot helper](web/helper.html) with the organisation, the election and the candidate list filled in, so voters pick a name and never copy an address. The list travels in the link itself; the helper still makes no network calls. Voters need the [Adena](https://adena.app/) wallet and press Connect Adena. Voting needs a connected wallet: the address comes from the wallet and the wallet signs the vote, which proves it comes from the voter. Choose a candidate, keep the salt (the helper offers a download), and press Seal with Adena. Adena shows the fee and asks you to approve. People who keep the same key in gnokey can open "Use gnokey instead" and run the printed `Commit` command.
5. After voting closes, voters use the helper's "Open my vote" tab and press Open with Adena (or run the `Reveal` command with gnokey).
6. After the reveal deadline anyone runs `-func Certify -args namteco -args 1`.

Read state without a transaction:

```sh
gnokey query vm/qrender -data "<realm>:org/namteco/e/1" -remote <rpc>
gnokey query vm/qeval -data '<realm>.OfficeHolder("namteco","class-rep")' -remote <rpc>
```

Other realms can import the realm and call `OfficeHolder(org, office)`, `IsOnRoll(org, id, addr)`, `RollHash(org, id)` and `ElectionResult(org, id)`. All return value copies. `r/chapter/filetests/crossrealm_filetest.gno` shows a second realm doing this.

## Architecture

```
web/organise.html (election head)    web/helper.html (voters)
   | create, roll, candidates          | seal and open a vote, keeps the salt
   +---------------+-------------------+
                   | Adena signs (or the printed gnokey command)
                   v
r/chapter  (realm: state, access control, events, Render pages, getters)
   | calls pure functions
   v
p/electionlogic  (pure package: timetable, phases, seal hash, roll hash, outcome, validation)
```

- `p/electionlogic` holds the rules that need no state. Every function takes `now` as an argument, so boundaries are tested to the second.
- `r/chapter` keeps all state in unexported `avl.Tree` values, one `ballot` record per voter. Every state-changing function takes `cur realm`, authorises with `cur.Previous().Address()`, panics on any rule violation (a panic reverts the whole transaction), and emits an event. Ballot actions also require `cur.Previous().IsUser()`, so another realm cannot vote on a user's behalf.
- Tallies are counted on each reveal, so `Certify` costs the same for 10 voters or 1,000.
- `web/` is plain HTML, CSS and JavaScript. `web/wallet.js` talks to the Adena extension (`window.adena`), which voters must connect before they can vote; Adena signs and broadcasts, the page itself makes no network calls. It hashes with `crypto.subtle` and makes salts with `crypto.getRandomValues`. `node web/test.mjs` checks it against the same test vector as the Gno tests.

## Repository layout

| Path | What it holds |
|---|---|
| `p/electionlogic/` | Pure package: timetable, phases, seal and roll hashes, outcome, validation, with tests |
| `r/chapter/` | Realm: state, access control, events, Render pages, getters, unit and attack tests; `filetests/` for pages, gas and storage |
| `web/` | Static site on GitHub Pages: landing page, ballot helper, Run an election page, `test.mjs` |
| `scripts/` | Local end-to-end run, testnet seeding, redeploy, icon generation |
| `docs/` | Deploy guide, verification log, audit, test vector, phase diagram, testnet demo outputs, submission text, demo video script |
| `CLAUDE.md` | The rules the coding agent followed |

## Rules and the tests that prove them

Tests are in `r/chapter/*_test.gno` and `p/electionlogic/*_test.gno`. Each attack test asserts the exact panic message.

| Rule | Tests |
|---|---|
| 1. Timetable validated and fixed | `TestValidateTimetable`, `TestPhaseAtBoundaries`, `TestPhaseAtGap`, `TestAttackTimetableChange` |
| 2. Roll edited only in Draft by the officer, then frozen and hashed | `TestAttackRollEditAfterNominationStart`, `TestAttackRollEditByNonOfficer`, `TestFreezeRollByAnyone`, `TestRemoveVoterInDraft`, `TestRollHashVector` |
| 3. Officer not on the roll and not a candidate | `TestSetupRules`, `TestAttackOfficerVoting`, `TestAttackOfficerAsCandidate` |
| 4. Candidates added by the officer only, from the roll, once each with a unique name, in Nomination | `TestNominationRules`, `TestAttackVoterAddsCandidate` |
| 5. Attestation to the exact hash, before voting | `TestAttackAttestWrongHash`, `TestAttackNonCandidateAttest`, `TestAttestClosedAfterVotingStarts` |
| 6. Seal format, one per voter, replaceable | `TestCommitmentVector`, `TestCommitmentBindsEveryField`, `TestCommitCanBeReplaced`, `TestAttackCommitBadFormat` |
| 7. Only roll members commit, only in Voting | `TestAttackCommitByNonMember`, `TestAttackCommitBeforeVotingOpens`, `TestAttackCommitAfterVotingCloses`, `TestCodeRealmCannotVote` |
| 8. Reveal must match, be in the window, name a candidate, happen once | `TestAttackWrongSalt`, `TestAttackWrongCandidate`, `TestAttackVoteForNonCandidate`, `TestAttackRevealBeforeVotingCloses`, `TestAttackRevealAfterDeadline`, `TestAttackDoubleReveal`, `TestAttackRevealWithoutCommit`, `TestAttackCopiedCommitment` |
| 9. Unopened votes never count | `TestHappyPath`, `render_phases_filetest.gno` (committed and opened counts) |
| 10. Certify after the deadline, by anyone, once | `TestAttackEarlyCertify`, `TestAttackDoubleCertify`, `TestCertifyByNonMemberSucceeds` |
| 11. Elected, Tied or Void, no random tiebreak | `TestPickOutcome`, `TestOutcomeTie`, `TestOutcomeZeroReveals`, `TestOutcomeNoCandidates`, `TestOutcomeQuorumNotMet` |
| 12. Cancel by the officer, before voting, with a reason, once | `TestCancelRules`, `TestAttackCancelAfterVotingOpens` |
| 13. Certified result fixed; only Elected sets the office holder | `TestSecondElectionReplacesHolder`, `TestOutcomeTie`, `crossrealm_filetest.gno` |
| 14. Violations panic and revert | every attack test |

## Run the tests

The toolchain runs on Linux or macOS (on Windows, use WSL2).

```sh
curl -fsSL https://raw.githubusercontent.com/gnolang/gno/master/misc/install.sh | sh
export PATH="$PATH:$HOME/.gno/bin"
gno fmt ./... && gno lint ./... && gno test ./...
node web/test.mjs              # browser helper against docs/test-vector.json
scripts/e2e-local.sh           # full election on a local gnodev node, about 5 minutes
```

Test status (13 Dec 2026): `gno fmt` and `gno lint` clean; `gno test ./...` passes for both packages (56 tests plus 4 filetests); `node web/test.mjs` 124 passed; `scripts/e2e-local.sh` passed on gnodev v1.8.1, with all five attacks refused. A full audit of the code is in [docs/audit.md](docs/audit.md).

## Gas and storage

Measured with the `Gas` and `Storage` filetest directives in `r/chapter/filetests/z_100voters_filetest.gno` (one election, 100 voters, 3 candidates, 100 seals, 100 reveals, certify).

| Measure | Value |
|---|---|
| Storage for the whole 100-voter election | 332,643 bytes (about 33.3 GNOT of storage deposit at 100 ugnot per byte) |
| Gas for the whole script | 490,476,608 |

Per call on a local gnodev node (6-voter election, gas price 1 ugnot per 1000 gas, so 10M gas costs 0.01 GNOT):

| Call | Gas used | Storage added |
|---|---|---|
| CreateOrg | 6.1M | 2,987 bytes |
| CreateElection | 8.1M | 7,139 bytes |
| AddVoters (6 addresses) | 12.5M | 16,345 bytes |
| AddCandidate | 9.6M to 11.3M | 3,176 to 5,203 bytes |
| AttestRoll | 8.7M to 9.2M | 20 to 48 bytes |
| Commit (seal) | 9.9M to 10.1M | 112 to 137 bytes |
| Reveal (open) | 11.4M to 12.1M | 64 bytes |
| Certify | 9.9M | 1,088 bytes |
| Deploy `p/electionlogic` | 18.3M | 39,031 bytes |
| Deploy `r/chapter` | 63.7M | 57,880 bytes |

An earlier design kept separate trees for the roll, seals and reveals and used 653,829 bytes. Merging them into one record per voter halved the storage.

## Limits

- Not a secret ballot. Votes are public after the reveal and tied to addresses. Vote buying and coercion remain possible.
- The roll is only as honest as the officer. Chapter makes the officer's actions public. It cannot decide who should be on the roll.
- Opening votes shows a running tally, so voters can see partial results and may choose not to open their vote. Unopened votes do not count.
- A lost salt means the vote cannot be opened. The helper offers a download and warns about this.
- Block time is approximate. Windows are only as precise as block time.
- New and not independently audited. Start with low-stakes elections. The Onyx testnet deployment is a demo and the testnet may reset.
- The office holder is the winner of the most recently certified election for that office. A void or tied result leaves the previous holder in place, and two overlapping elections for one office are settled by whichever is certified last.
- The quorum is fixed at creation, before the roll is known. A quorum larger than the roll can never be met, and the result is then a public Void.
- The seeded demo election uses demo wallets, not real voters.
- Candidate names are public and permanent on chain. Officers should use names the candidates agree to show.

## Pilot

Not run yet. A shadow pilot with NAMTECO members is planned only once the group, office and dates are confirmed. Any numbers here will count real participants only.

## Verification log

Every finding about Gno behaviour is in [docs/verification-log.md](docs/verification-log.md), with the date, how it was tested and the source. Highlights:

- `time.Now()` in tests follows `testing.SkipHeights` (5 seconds per height).
- `cur.Previous().IsUser()` is true for both MsgCall and MsgRun; a call from another realm is refused.
- The interrealm v2 docs say `cur.IsCurrent()` is always true for your own `cur`, while the security guide still asks for the check. Chapter keeps it as a harmless extra.
- In `gno test`, `testing.SetRealm` applies only to the calling frame, and a recovered panic does not roll back state, so the realm validates a whole batch before writing.
- Other users can read getters with `gnokey query vm/qeval`.

## Credits

- Gno.land docs and the gnolang/gno repository (v1.8.1).
- Packages from `gno.land/p/nt`: `avl/v0`, `seqid/v0`, `ufmt/v0`, `markdown/sanitize/v0`, and in tests `uassert/v0`, `testutils/v0`.
- Design made with Claude Design. Code written with an AI coding agent under the author's direction.
- Landing page photo: Element5 Digital on [Unsplash](https://unsplash.com/photos/a-person-is-casting-a-vote-into-a-box-T9CXBZLUvic), free to use under the Unsplash License. The seal and label on the box are drawn in HTML from the certified demo result.
- Section photos, both free to use under the Unsplash License: padlocks by Marco Chilese ([source](https://unsplash.com/photos/hanging-padlocks-duEEiQLu8eA)) and raised hands by Kelvin Moquete ([source](https://unsplash.com/photos/silhouette-of-people-raising-their-hands-LOV7Gbmgm30)).
- Landing page layout refined with the unslop skill by Damir Sokolovsky (CC BY 4.0).

## Licence

MIT. See [LICENSE](LICENSE).
