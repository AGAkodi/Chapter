# Chapter: Brief and Build Approach

Working name: Chapter. Do not use "Gno" in the project name (hackathon rule).
Target: Gnome Tavern hackathon on Gno.land. Submissions close 18 Dec 2026 01:00 UTC (02:00 Lagos). Aim to submit by Wed 16 Dec, with 17 Dec as buffer.
Owner: Monarch (solo build). Status of this file: written 7 Dec 2026 from the Gno docs listed in section 14.

How to read the tags in this file:
- [V] means the point was checked against the Gno docs on 7 Dec 2026 and the source is named.
- [TV] means the docs do not settle it. The agent must test it in gnodev or check the Gno repo before relying on it, and log the result in docs/verification-log.md.

---

## 1. One-paragraph pitch

Chapter is a Gno realm for running small-organisation elections where every rule is enforced on-chain and every step is public. An organisation's electoral officer creates an election with a fixed timetable and a voter roll. Candidates nominate themselves and can attest to the frozen roll hash. Members cast sealed votes (commit), then reveal them, and anyone can certify the result after the deadline. A certified result writes an office holder that other realms can import and check. Each election renders as a plain Markdown page in gnoweb that can be screenshotted and printed.

## 2. Why this problem

Student and association elections in Nigeria are frequently disputed. News reports describe allegations of changed timetables, committee appointments without consensus, and results released outside the process (FUOYE, UI, OOU, AAU Ekpoma, UNIZIK). These are allegations, not established facts. The README must say so.

What a contract can fix: timetable changes, silent roll edits after nomination, results announced without a public count, and unverifiable tallies.
What a contract cannot fix: who controls the roll, vote buying, coercion, and anyone with access to a voter's key. The README must say this plainly.

Monarch is General Secretary of NAMTECO (department electoral committee), which gives access to a real shadow pilot.

## 3. Hackathon requirements and how Chapter meets them

Source: the pasted Gnome Tavern brief and terms.

| Requirement | Chapter's answer |
|---|---|
| Live deployment on the Gno.land testnet, with link | Realm deployed to Onyx (`onyx-1`) under `gno.land/r/<g1addr>/chapter` |
| Public code repository | Public GitHub repo, MIT or Apache-2.0 licence |
| Genuine Gno component | A realm plus a pure package |
| README explaining what it does and how to use it | See section 12 |
| Demo video | See section 12 |
| Short description | Two sentences taken from section 1 |
| No "Gno" prefix in the name | "Chapter" is fine |
| Original work, no copied or mass generated entries | All code written in this repo. Credit any library used |
| Pseudonymous entry allowed | Yes. KYC only for winners |

Scoring and where the points come from:

| Criterion | Weight | Plan |
|---|---|---|
| Technical quality | 40% | Pure logic package with unit tests, realm tests, attack tests, filetests for Render, gas and storage checks, clean `gno fmt` and `gno lint` |
| User appeal | 20% | Plain-language pages, browser helper for sealed ballots, a real shadow pilot with NAMTECO members |
| Creativity | 20% | Elections as institutional records, roll attestation by candidates, and an importable office holder that another realm uses to gate money |
| Docs and demo | 20% | Honest README with limits, phase diagram, video showing the full flow and three attacks failing |

Retention prizes (months 3 and 6) need mainnet deployment, monthly releases, 50 and 100 unique addresses, and direct calls to the realm. Team-funded wallets do not count and calls from other realms do not count towards activity. This shapes the pilot: real members calling the realm directly.

## 4. Scope

In scope (MVP):
1. Organisations, with a founder who is also the officer.
2. Single-seat elections for one office, with an immutable timetable and a per-election voter roll.
3. Candidates added by the officer with a display name (decision of 10 Dec 2026, replacing self-nomination), roll attestation by candidates, sealed commit, reveal, certification, cancellation before voting opens.
4. Office holder record and importable getters.
5. Markdown pages for the organisation list, an organisation, an election, and an office.
6. A static browser helper that computes the sealed ballot hash and prints the transaction values.

Stretch, only after the MVP passes all tests:
- A consumer realm (a small dues treasury) that releases funds only to the current certified office holder. This is the creativity lever.
- Runoff creation helper for tied results.
- Adena wallet integration in the helper page [V: docs.adena.app, built 8 Dec]. A connected wallet is required to vote in the helper (decided 8 Dec); the gnokey command stays as an alternative for keys kept in gnokey.

Out of scope:
- Treasuries inside Chapter, delegation, weighted votes, ranked choice, multi-seat races, secret ballots, identity verification, off-chain notifications, and anything touching real money.

## 5. Roles

| Role | Who | Can do |
|---|---|---|
| Founder and officer | Caller of CreateOrg. Stored per election at creation | Create elections, edit the roll before nomination starts, add candidates during nomination, cancel before voting opens |
| Voter | Address on the election roll | Commit and reveal one ballot |
| Candidate | Voter added by the officer during nomination, with a name | Attest to the roll hash |
| Anyone | Any address | Read pages, call Certify after the reveal deadline |

Separation rules: the officer cannot be on the roll, a candidate, or a voter in their own election.

## 6. Election lifecycle

Times are unix seconds from block time. All five timestamps are set at creation and can never change.

```
timetable: nominationStart < nominationEnd <= votingStart < votingEnd < revealEnd (a zero-length reveal window is refused; see docs/verification-log.md)
```

Phases are derived from the current block time plus two stored flags (cancelled, certified), not stored as a mutable "phase" field. This removes a whole class of stale-phase bugs.

| Phase | Condition | What is allowed |
|---|---|---|
| Draft | now < nominationStart | Officer edits the roll. Nothing else |
| Nomination | nominationStart <= now < nominationEnd | Officer adds candidates. Roll is frozen and its hash is fixed |
| Gap | nominationEnd <= now < votingStart | Candidates may attest to the roll hash |
| Voting | votingStart <= now < votingEnd | Commit, replace commit |
| Reveal | votingEnd <= now < revealEnd | Reveal |
| Closed | now >= revealEnd and not certified | Certify |
| Certified | certified flag | Read only |
| Cancelled | cancelled flag | Read only |

## 7. Rules the code must enforce

Each rule needs a test and a named attack test where relevant.

1. Timetable is validated at creation (ordering, and nominationStart in the future) and is immutable afterwards.
2. The roll can be edited only in Draft, only by the officer. After nominationStart it is frozen. The roll hash is computed from the sorted address list and stored once.
3. The officer cannot be on the roll or be a candidate.
4. Only the officer adds candidates, only during Nomination. A candidate must be on the roll, can be added once, and needs a name (1 to 64 characters, no newlines) not already used in that election.
5. Attestation: a candidate may attest to the exact roll hash after it is fixed and before votingStart. Attesting to a different hash panics. Attestations are listed on the election page.
6. Commitment: `commitment = hex(sha256(canonical))` where canonical is defined in section 9. One commitment per voter. A voter may replace it until voting closes.
7. Only roll members can commit. Only during Voting.
8. Reveal: voter supplies candidate address and salt. The contract recomputes the commitment and compares it. It must match, fall in the Reveal window, name a real candidate, and be the voter's first successful reveal.
9. Unrevealed ballots are never counted. The page shows committed and revealed counts side by side.
10. Certify: only when now >= revealEnd, callable by anyone, only once. Computes the outcome.
11. Outcome: `Elected` (unique maximum, revealed ballots >= quorum), `Tied` (two or more share the maximum, no random tiebreak), or `Void` (no candidates, no reveals, or quorum not met).
12. Cancel: officer only, only before votingStart, requires a public reason string, cannot be repeated.
13. A certified result is immutable. Only an `Elected` result writes the office holder.
14. Violations panic. In Gno a panic reverts all state changes in the transaction [V: interrealm v2 page, section on panics]. Returning an error does not revert state [V: minisocial tutorial], so do not use error returns for rule violations.

## 8. Architecture

Three parts. Keep them separate so the 40% technical score is easy to see.

```
chapter/
  gnowork.toml                      workspace root (empty file) [V: configuring-gno-projects]
  p/electionlogic/                  pure package, no state
    gnomod.toml                     module = "gno.land/p/<g1addr>/electionlogic"
    timetable.gno                   Timetable type, validation, PhaseAt
    commitment.gno                  canonical string, sha256, hex
    roll.gno                        roll hash from a sorted address list
    outcome.gno                     PickOutcome from vote counts
    *_test.gno
  r/chapter/                        the realm
    gnomod.toml                     module = "gno.land/r/<g1addr>/chapter"
    state.gno                       unexported avl trees, structs
    org.gno                         CreateOrg
    election.gno                    CreateElection, AddVoters, RemoveVoters, Cancel
    nominate.gno                    AddCandidate, AttestRoll
    vote.gno                        Commit, Reveal
    certify.gno                     Certify, office term writes
    getters.gno                     importable read functions
    render.gno                      Render router and page builders
    *_test.gno
    filetests/*_filetest.gno
  consumer/dues/                    stretch: realm that imports OfficeHolder
  web/                              static helper page and assets (built from Claude Design)
  docs/                             README assets, diagrams, verification-log.md
  README.md
```

Why the split:
- `p/` packages can only import `p/` [V: effective-gno], so logic there stays testable without realm setup.
- The security guide says logic-data types should live in your own `/r/` package, and `/p/` types such as `avl.Tree` should sit in unexported variables [V: gno-security-guide]. So state lives in the realm. The pure package holds functions and small value types only (Timetable, Phase, VoteCount).
- If `gnodev` cannot resolve a local `p/` package in the workspace (docs say gnowork support in gnodev is still in progress [V: configuring-gno-projects]), fall back to a single realm package with the logic in separate unexported files. Decide this in Phase 0 and record it.

Storage choices:
- Use `avl.Tree` from `gno.land/p/nt/avl/v0` for every collection, keyed by string [V: gno-data-structures]. Maps only for tiny fixed sets, since map writes re-persist the whole object [V: effective-gno].
- AVL iteration is in sorted key order [V: gno-data-structures], so keying the roll by address string gives a sorted roll for hashing with no `sort` call. This avoids the missing `sort.Slice` [V: go-gno-compatibility].
- Election IDs from `gno.land/p/nt/seqid/v0` [V: gno-data-structures].
- Format strings with `gno.land/p/nt/ufmt/v0`. `fmt` is test-only in production [V: go-gno-compatibility].
- No generics, no goroutines, no channels, no `encoding/json`, no `reflect` [V: go-gno-compatibility].
- Never store a `realm` value. Store `cur.Previous().Address()` as an `address` [V: gno-interrealm-v2, security guide].
- Getters return value copies, never pointers to internal state, and copy nested slices [V: gno-security-guide].

## 9. The commitment scheme

Canonical string, UTF-8, fields joined with `|`:

```
chapter/v1|<orgSlug>|<electionID>|<voterAddress>|<candidateAddress>|<salt>
```

- Hash: `crypto/sha256.Sum256` over the bytes. Only `Sum256` exists in Gno [V: go-gno-compatibility].
- Encoding: lowercase hex, 64 characters. Write a small local hex encoder in `p/electionlogic` instead of depending on a package the docs do not cover [TV: check `gno doc encoding/hex`].
- Salt: at least 16 characters, generated by the browser helper from `crypto.getRandomValues`.
- Binding the election, voter, and candidate means a copied commitment is useless to another voter.
- Shared test vector: one fixed input and its expected hash, stored in `docs/test-vector.json`. The Gno tests and the browser helper tests must both pass against it.

## 10. Public API

Crossing functions take `cur realm` first. Start every one with:

```go
if !cur.IsCurrent() { panic("realm handle is not the live caller") }
caller := cur.Previous().Address()
```
Note (7 Dec 2026): the docs disagree on the first line. gno-security-guide section 8 and 9 ask for it. gno-interrealm-v2 section 5.2 says your own `cur` is always current, so the check refuses nobody. It costs nothing, so Chapter keeps it as defence in depth and to match the security checklist. Logged in docs/verification-log.md. Do not use `unsafe.OriginCaller()` for authorisation, since the docs call it Gno's `tx.origin` with the same phishing risk [V: effective-gno].

For ballot actions (AttestRoll, Commit, Reveal), also require `cur.Previous().IsUser()` so a contract cannot vote for someone [V: `IsUser()` is `IsUserCall() || IsUserRun()`, true for MsgCall and MsgRun, false for code realms; tested in Spike C].

Entry points:

| Function | Caller | Notes |
|---|---|---|
| `CreateOrg(cur, slug, name)` | anyone | slug is lowercase letters, digits, hyphen. Caller becomes founder and officer |
| `CreateElection(cur, org, office, nomStart, nomEnd, voteStart, voteEnd, revealEnd, quorum)` | officer | Returns the election ID. Times are int64 unix seconds |
| `AddVoters(cur, org, electionID, addresses)` | officer, Draft only | Comma-separated string. Validate each address with `address.IsValid()` [V] |
| `RemoveVoter(cur, org, electionID, address)` | officer, Draft only | |
| `AddCandidate(cur, org, electionID, candidate, name)` | officer | Candidate on the roll, once; name 1 to 64 characters, unique in the election |
| `AttestRoll(cur, org, electionID, rollHash)` | candidate | Must equal the stored hash |
| `Commit(cur, org, electionID, commitment)` | roll member | 64 lowercase hex characters |
| `Reveal(cur, org, electionID, candidate, salt)` | roll member | |
| `Certify(cur, org, electionID)` | anyone | After revealEnd, once |
| `Cancel(cur, org, electionID, reason)` | officer | Before votingStart |

Importable getters (plain functions, no `cur`). A plain `/r/X` function called from `/r/Y` borrows storage authority to `/r/X` [V: interrealm v2], so these work for other realms. `MsgCall` cannot invoke non-crossing functions directly [V], so users read them through `Render` and the query endpoints:
- `OfficeHolder(org, office string) (address, bool)`
- `IsOnRoll(org string, electionID string, addr address) bool`
- `RollHash(org, electionID string) string`
- `ElectionResult(org, electionID string) ResultView`, a value struct

Events: call `chain.Emit("EventType", "key", value)` after each major action [V: effective-gno]. Signature `chain.Emit(typ string, attrs ...string)`, import `"chain"` [V: gnovm/stdlibs/chain/emit_event.gno].

Render routes (implement the path parsing yourself with `strings`; the docs only show that gnoweb passes a path string to `Render(path string) string` [V: explore-with-gnoweb]):

| Path | Page |
|---|---|
| `` | Organisation list and a short "how it works" |
| `org/<slug>` | Organisation page, its offices and elections |
| `org/<slug>/e/<id>` | Election card: timetable, current phase, roll hash and attestations, candidates, committed versus revealed counts, result |
| `org/<slug>/office/<office>` | Current holder and past terms |
| `about` | Limits and trust model, in plain language |

Markdown features: tables, headings, links between realm paths and inline code render in gnoweb [V: Spike F]. Images load only from gnoweb assets, `data:` SVG URIs, the IPFS gateway, and an allow-list including imgur and github [V: explore-with-gnoweb], so any visual in a page must be an inline `data:` SVG or a GitHub-hosted image.

## 11. Data model sketch

Types live in `r/chapter`. Field names are guidance, not law.

```
Org        slug, name, founder address, elections (avl: id -> Election), offices (avl: office -> []Term)
Election   id, orgSlug, office, officer address, timetable, quorum,
           roll (avl: address -> true), rollHash string,
           candidates (avl: address -> Candidate),
           commitments (avl: address -> string),
           revealed (avl: address -> candidate address),
           counts (avl: candidate address -> int),
           cancelled bool, cancelReason string,
           certified bool, result Result
Candidate  address, name, attested bool, attestedHash string
Result     status (Elected|Tied|Void), winner address, tiedSet []address,
           committed int, revealed int, certifiedAt int64, rollHash string
Term       holder address, electionID, from int64
```

Cost note: storage deposit is 100 ugnot per byte, locked after each message, refunded only when code frees data [V: storage-deposit]. Deposits are tracked per realm, so anyone can free storage and collect the release [V]. Estimate 100 voters at a few hundred bytes each, then measure with the `Storage` filetest directive [V: gno-testing lists it].

## 12. Documents and demo deliverables

README must contain: pitch, problem with the allegations wording, a phase diagram, how to run an election step by step (with the exact `gnokey` commands and the helper page), how to run tests, the deployment link and package paths, the verification log summary, and an honest limits section.

The limits section must say all of this:
- Not a secret ballot. Votes are public after reveal and tied to addresses. Vote buying and coercion remain possible.
- The roll is only as honest as the officer. Chapter makes the officer's actions public. It cannot decide who should be on the roll.
- Reveals expose a running tally, so voters can see partial results and may choose not to reveal.
- Block time is approximate. Windows are only as precise as block time.
- New and not independently audited: start with low-stakes elections. The testnet deployment is a demo and the testnet may reset. (Changed 12 Dec 2026: the organisers now require a mainnet deployment, so the realm's own limits page no longer calls itself a testnet demo.)
- The office holder is the winner of the most recently certified election for that office; a void or tied result leaves the previous holder.
- Seeded wallets in the demo are test wallets, not real voters.

Demo video (target 3 to 4 minutes):
1. Problem in 20 seconds.
2. Create an organisation and an election with 12 test wallets on the roll.
3. Officer adds candidates, candidates attest, voters commit from the election page's vote link, reveal, certify. Show the election card at each step.
4. Show three attacks failing on screen: voting twice or with a wrong salt, revealing early, editing the roll after nomination.
5. Show a second realm reading `OfficeHolder`.
6. If the pilot ran, show the real participation numbers and say plainly that it was a shadow election.

## 13. Build approach

Principles:
- Follow the docs. When something fails, check the docs page, then the Gno repo, then the web, and write what you found in `docs/verification-log.md` with the date and source.
- Logic first, realm second, pages third, UI last.
- Test as you go. After every change run `gno fmt ./...`, `gno lint ./...`, and `gno test ./...` [V: getting-started].
- Local first. Use gnodev with auto-funded keys, then deploy to Onyx [V: gnodev page].
- Keep the MVP small. Add stretch items only after the full MVP test suite passes.

Toolchain [V: install page]:
```sh
curl -fsSL https://raw.githubusercontent.com/gnolang/gno/master/misc/install.sh | sh
export PATH="$PATH:$HOME/.gno/bin"
gno version && gnokey version && gnodev --help
```
Building from source needs Go 1.25 or newer, git, and make.

Local run [V: gnodev page]:
```sh
cd r/chapter && gnodev .          # needs gnomod.toml in the directory
# several packages: gnodev ./p/electionlogic ./r/chapter
# defaults: node RPC 127.0.0.1:26657, gnoweb 127.0.0.1:8888, chain ID dev
# every key in the local gnokey keybase is prefunded; add more with -add-account
```

Keys [V: getting-started]: `gnokey add <name>` prints a 24-word mnemonic. Keys made this way are for development only. Never commit mnemonics or paste them into chat. The `devtest` mnemonic is public and must never be used on a real network [V: gnodev page].

Networks [V: gnoland-networks page, retrieved 6 Dec 2026]:

| Network | Chain ID | RPC | Notes |
|---|---|---|---|
| Local gnodev | `dev` | `http://localhost:26657` | auto-funded |
| Onyx (testnet, the one to use) | `onyx-1` | `https://rpc.onyx.testnets.gno.land:443` | Alias `https://rpc.latest.testnets.gno.land:443` points at the current testnet. Faucet Hub at `https://faucet.gno.land`. Indexer `https://indexer.onyx.testnets.gno.land/graphql` |
| Mainnet | `gnoland-1` | `https://rpc.gno.land:443` | No faucet. Needs unlocked GNOT. Only for retention prizes later |
| Staging | `staging` | | Down since 10 Jul 2026. Do not use |

The getting-started page says the testnet chain ID changes between testnets and tells you to look it up [V]. Confirm `onyx-1` again on deploy day.

Deploy [V: getting-started]:
```sh
gnokey maketx addpkg \
  -pkgpath "gno.land/p/<g1addr>/electionlogic" -pkgdir ./p/electionlogic \
  -gas-fee <fee>ugnot -gas-wanted <gas> \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 <keyname>
```
Do the `p/` package first, then the realm. Use `-simulate only` to get gas figures, set `-gas-wanted` to the suggested value and `-gas-fee` to the printed fee plus 1 ugnot [V: gas-fees]. The gas price floor is 1 ugnot per 1000 gas and blocks take transactions in arrival order, so paying more gives no priority [V]. `-max-deposit` caps the storage lock [V]. Package paths follow `gno.land/[r|p|e]/[namespace]/[name]`, the package name must equal the last path element, and every address owns the namespace equal to its own address, with no registration needed [V: gno-packages]. Some networks require a CLA signature at `gno.land/r/sys/cla`; if `addpkg` fails with a CLA error, sign and retry [V: getting-started].

Checking a deployment: `gnokey query vm/qrender -data "gno.land/r/<g1addr>/chapter:" -remote <rpc>` returns the Render output [V: getting-started]. If a package is refused, check `https://gpas.latest.testnets.gno.land` with the exact path [V]. Gnoscan is the explorer named in the hackathon brief, but the networks page lists no explorer for Onyx, so confirm in the Gnoscan network selector which network shows Onyx [TV].

Testing idioms [V unless marked]:
- Test functions that call crossing functions take the realm: `func TestX(cur realm, t *testing.T)` and call `Fn(cross(cur), ...)` [V: getting-started, minisocial].
- Set the caller: `testing.SetRealm(testing.NewUserRealm(addr))` [V: minisocial]. The `testing` package also lists `SkipHeights`, `SetOriginCaller`, `SetOriginSend`, `IssueCoins`, `NewCodeRealm` [V: gno-stdlibs].
- `testing.SkipHeights(n)` advances the timestamp by 5 seconds per height, in tests only [V: gno-stdlibs]. `time.Now()` inside the code under test follows it [V: Spike A]. Check it in the Phase 0 spike. If it does not, build all time-dependent logic around an explicit `now` argument in the pure package and keep the realm layer a thin reader of `time.Now()`.
- Example tests: `func ExampleRender()` with an `// Output:` comment. Do not name a helper `init()` [V: gno-testing].
- Filetests: files ending `_filetest.gno` in a `filetests/` directory, with `PKGPATH`, `SEND` and `MAXALLOC` directives on top and `Output`, `Error`, `Realm`, `Events`, `Gas`, `Storage` blocks at the bottom. Run with `gno test ./...` from the realm directory (the `-run "_filetest.gno" .` form does not reach the `filetests/` folder, checked 10 Dec 2026), update expectations with `gno test --update-golden-tests ./...` [V: gno-testing]. The docs say filetest behaviour is less stable than `gno test` [V], so keep the main logic coverage in `_test.gno` files.
- Output from `println` in an imported pure package cannot be checked with `// Output:` [V], so assert on return values.
- Test cross-realm calls from a second test realm or a filetest with a different `PKGPATH`.

Attack tests (each must fail with a specific panic message):
double commit by a non-member, commit before voting opens, commit after voting closes, wrong salt, wrong candidate, reveal before voting closes, reveal after reveal deadline, double reveal, copied commitment used by another voter, officer voting, officer nominating, roll edit after nominationStart, timetable change attempt, early certify, double certify, cancel after voting opens, attest to the wrong hash, non-candidate attest, tie, zero reveals, quorum not met, certify by a non-member (must succeed).

## 14. Docs verification status (7 Dec 2026)

Checked and confirmed:
- Caller identity: `cur.Previous().Address()`, `cur.IsCurrent()`, `cur.Previous().IsUser()`, `IsUserCall()` for payment-gated functions [gno-interrealm-v2, gno-security-guide].
- Crossing syntax: first parameter `cur realm`, called as `Fn(cross(cur), ...)` [gno-interrealm-v2].
- Panics abort the transaction and revert state; returning an error does not [gno-interrealm-v2, minisocial].
- `time.Now` returns block time; `sort.Slice` is missing; only `sha256.Sum256` exists; no generics [go-gno-compatibility].
- Storage deposit 100 ugnot per byte; gas floor 1 ugnot per 1000 gas [storage-deposit, gas-fees].
- Networks, chain IDs, RPCs, gnodev ports and flags [gnoland-networks, gnodev].
- Namespaces equal to your address; custom namespaces not supported yet [gno-packages].

Open items, each assigned to a phase in todo.md (status 7 Dec 2026, details in docs/verification-log.md):
1. `time.Now()` behaviour in tests after `SkipHeights`. [V] It follows, 5 s per height.
2. Hex encoding helper availability. [V] `encoding/hex` exists; Chapter keeps a local encoder.
3. `p/` package resolution with `gnowork.toml`. [V] works in `gno test` and gnodev.
4. Render path format and Markdown features. [V] headings, tables, links, inline code render; `data:` images untested and unused.
5. gnoweb tabs and forms. [V] Content, State, Source, Actions (`$help`, prints a gnokey command), Run.
6. Commas and `|` in `-args`. [V] one `-args` is one argument; both pass intact.
7. Address validation helper. [V] `address.IsValid()`.
8. `IsUser()` versus `IsUserCall()`. [V] `IsUser()` is true for MsgCall and MsgRun; ballot actions require it.
9. `chain.Emit` import path and signature. [V] `chain.Emit(typ string, attrs ...string)`.
10. Reading getters from outside. [V] `vm/qeval` evaluates a getter expression read-only; other realms can import the getters.
11. Gnoscan network selection for Onyx. [TV] check on deploy day.
12. Adena wallet capabilities (stretch). [V] connect, network add and switch, and `DoContract` with `/vm.m_call`; built into the helper. See docs/verification-log.md.

Design changes from the spikes: the reveal window must be longer than zero; `cur.IsCurrent()` is kept although the interrealm v2 page says it is always true for your own `cur` (see section 10).

## 15. Risks

| Risk | Mitigation |
|---|---|
| Docs are moving (interrealm v1 and v2 pages both exist) | Use only the v2 page. Log every mismatch in `docs/verification-log.md` |
| Testnet reset before judging | Keep a one-command redeploy script and a recorded video. Mention the reset risk in the README |
| Students lack wallets and gas | Pilot onboarding guide with screenshots. Use the faucet. Pre-brief the pilot group |
| Two transactions per voter is friction | Browser helper prints exact values. Mobile-first design |
| Another entrant ships a voting app | Differentiate on institutional rules, the real pilot, and the importable office holder |
| Bug in an election tool creates a new dispute | Attack tests, honest limits, shadow pilot only |
| Running out of time | Hard cut of stretch items by 14 Dec. Submit by 16 Dec |

## 16. Definition of done

- [ ] All MVP rules in section 7 are implemented and each has a passing test.
- [ ] `gno fmt`, `gno lint`, `gno test ./...` all clean.
- [ ] Realm and pure package deployed on Onyx, and the Render pages load in gnoweb.
- [ ] A seeded end-to-end election exists on-chain, with attacks demonstrated.
- [ ] Browser helper hosted, and its hash matches the shared test vector.
- [ ] README, diagram, honest limits, verification log, and demo video complete.
- [ ] Public repo, deployment link, description, and video submitted on DoraHacks before 16 Dec.
