# Chapter: Agent Todo

Read CLAUDE.md and brief.md first. This file lists what the agent must do, in order, to reach a demoable, submitted product.
Deadline: Fri 18 Dec 2026 01:00 UTC (02:00 Lagos). Target submit: Wed 16 Dec. Today is Mon 7 Dec.

## Working rules for the agent

1. Follow the Gno docs listed in brief.md section 14. When a rule is tagged [TV] in the brief, test it and record the result in `docs/verification-log.md` (date, question, how tested, result, source URL).
2. When a command or API fails, check the docs page first, then the gnolang/gno repo, then search the web. Log what you found. Do not guess syntax.
3. After every meaningful change run `gno fmt ./...`, `gno lint ./...`, and `gno test ./...`. Do not move to the next phase with failing tests.
4. Never print, log, or commit mnemonics, private keys, or keybase files. Add them to `.gitignore` before the first commit. Never use the public `devtest` key on a real network.
5. Use the testnet only. Do not spend on mainnet. Do not move real money.
6. Violations in the realm must `panic`. Do not return errors for rule violations.
7. No em dashes or marketing language in docs and UI copy. Plain words.
8. If a task is blocked for more than 45 minutes, write the blocker in `docs/verification-log.md`, apply the fallback named in the task, and keep going.
9. Cut stretch tasks before cutting tests or docs.
10. Commit small and often with clear messages.

Legend: [ ] todo. (MVP) must ship. (STRETCH) only after Phase 3 is green. (ASK) needs Monarch's input.

---

## Phase 0: Environment and doc spikes (Mon 7 Dec)

Goal: a working local toolchain and answers to the open items that could change the design.

- [x] Create the repo `chapter` with the layout in brief.md section 8, an empty `gnowork.toml`, a `.gitignore`, a licence file (MIT or Apache-2.0), and `docs/verification-log.md`.
- [x] Install the toolchain with the one-line installer. Confirm `gno version`, `gnokey version`, `gnodev --help`. If it fails, build from source (needs Go 1.25+).
- [x] Create a dev key: `gnokey add chapter-dev`. Store the mnemonic outside the repo. (ASK) Monarch keeps the testnet key. The agent uses only local keys until deploy day.
- [x] Hello-world spike for the realm: counter realm with `Increment(cur realm)` and `Render`. Run `gno test`, run `gnodev .`, call it with `gnokey maketx call -chainid dev -remote 127.0.0.1:26657`, and view http://localhost:8888.
- [x] Spike A, time in tests: write a test that records `time.Now().Unix()`, calls `testing.SkipHeights(10)`, records it again, and logs the difference. Expected 50 seconds if it follows the docs. Log the result. If it does not advance, switch all time logic to an explicit `now` parameter and keep the realm layer thin.
- [x] Spike B, p/ package in a workspace: create `p/electionlogic` with one function and import it from `r/chapter`. Check `gno test` and `gnodev ./p/electionlogic ./r/chapter`. If gnodev fails to resolve it, apply the fallback: merge logic into the realm package as separate unexported files. Record the decision in the log.
- [x] Spike C, caller and gating: write tests for `cur.Previous().Address()`, `cur.IsCurrent()`, and `cur.Previous().IsUser()` using `testing.SetRealm(testing.NewUserRealm(addr))`. Also test a call from a second realm using `NewCodeRealm`. Log whether `IsUser()` is true for both MsgCall and MsgRun and whether to use `IsUserCall()` instead.
- [x] Spike D, strings: pass a string with commas and `|` through `gnokey maketx call -args`. Log how arguments are quoted. If commas are a problem, change `AddVoters` to accept one address per call plus a batch variant.
- [x] Spike E, helpers: check `gno doc` for `encoding/hex`, an address-validity function, and `chain.Emit`. Log import paths and signatures. If `hex` is missing, plan the local encoder.
- [x] Spike F, Render: in gnodev, render a page using a table, a heading, bold text, a link to `/r/<addr>/chapter:org/x`, and an inline `data:image/svg+xml` image. Record which ones work. Check how the path string arrives (empty path, trailing slashes, query strings).
- [x] Spike G, gnoweb surface: open the realm in gnoweb locally and list the tabs and any generated function forms. Log how a user gets a ready-made `gnokey` command.
- [x] Spike H, read access for other realms: write a tiny second realm that imports `r/chapter` and calls a non-crossing getter. Confirm it works in a test and in gnodev. Also find out whether any query endpoint (for example `vm/qeval`) can call a getter from outside.
- [x] Update brief.md section 14 with every spike result. Change [TV] to [V] where resolved, and record any design change.

Exit check: all spikes logged, a chosen layout (workspace or single package), and a green hello-world.

---

## Phase 1: Pure logic package (Tue 8 and Wed 9 Dec) (MVP)

Goal: all rules that do not need realm state, fully tested.

- [x] `timetable.gno`: `Timetable` value type, `Validate(tt, now) error` (ordering and nominationStart in the future), and `PhaseAt(tt, now, cancelled, certified) Phase`. Phases: Draft, Nomination, Gap, Voting, Reveal, Closed, Certified, Cancelled.
- [x] Table-driven tests for every boundary (exactly at each timestamp, one second before and after).
- [x] `commitment.gno`: `Canonical(org, electionID, voter, candidate, salt) string` using the exact format in brief.md section 9, `Commitment(...) string` using `sha256.Sum256`, and a local lowercase hex encoder.
- [x] `docs/test-vector.json` with at least three fixed inputs and expected hashes. Tests assert against it. (The same file is used later by the browser helper.)
- [x] Tests: different voter, different election, different candidate, different salt, and empty fields each give a different hash. Reject salts shorter than 16 characters.
- [x] `roll.gno`: `RollHash(sortedAddresses []string) string` (join with `\n`, then hash with a version prefix, hex). Test that order and duplicates are handled by the caller and rejected here.
- [x] `outcome.gno`: `PickOutcome(counts, revealed, quorum) Outcome` returning Elected, Tied (with the tied set), or Void. No randomness.
- [x] Tests: unique maximum, two-way tie, three-way tie, one candidate, zero reveals, quorum not met, quorum exactly met.
- [x] Input validators: slug (`^[a-z0-9-]{3,32}$` implemented without regexp if unavailable), statement length, reason length, hex commitment format (64 lowercase hex).
- [x] Run fmt, lint, test. Add a coverage note to the log (list which branches each test hits).

Exit check: all pure-package tests green, test vector committed.

---

## Phase 2: Realm state and entry points (Thu 10 and Fri 11 Dec) (MVP)

Goal: every rule in brief.md section 7 enforced on-chain, with attack tests.

- [x] `state.gno`: unexported `avl.Tree` variables and structs from brief.md section 11. Use `seqid` for election IDs. No pointers returned from getters.
- [x] `CreateOrg`, `CreateElection` (officer only, validates timetable, stores the officer at creation, rejects an officer who is on the roll).
- [x] `AddVoters`, `RemoveVoter` (officer only, Draft only, validates addresses, rejects the officer and duplicates).
- [x] Roll freezing: on the first call that needs it at or after nominationStart, compute and store the roll hash from the AVL keys in sorted order. Make this idempotent. Add a public `FreezeRoll` that anyone may call.
- [x] `Nominate` (roll member, Nomination only, once per election, statement capped).
- [x] `AttestRoll` (candidate only, after freeze, before votingStart, must equal the stored hash).
- [x] `Commit` (roll member, Voting only, replaceable until votingEnd, format check).
- [x] `Reveal` (roll member, Reveal only, recompute and compare, candidate must exist, single successful reveal, increment counts).
- [x] `Certify` (anyone, after revealEnd, once, writes Result, writes office term only when Elected).
- [x] `Cancel` (officer only, before votingStart, requires reason).
- [x] Emit an event from each state-changing function.
- [x] Getters: `OfficeHolder`, `IsOnRoll`, `RollHash`, `ElectionResult` returning value copies.
- [x] Every crossing function starts with `cur.IsCurrent()` and uses `cur.Previous().Address()`. Ballot actions also require the user check chosen in Spike C.
- [x] Realm tests for the happy path with at least 10 voters, 3 candidates.
- [x] All attack tests listed in brief.md section 13, each asserting the specific panic message.
- [x] Cross-realm test: a second test realm reads `OfficeHolder` and `ElectionResult`.
- [x] Gas and storage: add filetests with `Gas` and `Storage` directives for a 100-voter election. Record per-function gas for Commit, Reveal, and Certify. If Certify exceeds a safe gas budget at 100 voters, switch to incremental tallies on Reveal (already planned) and keep Certify O(candidates).
- [x] Review pass against the checklist in the Gno security guide: every exported function is a pure read, takes `cur` with `IsCurrent()`, or is documented as intentionally permissive; no pointers to internal state returned; no `realm` stored in state; payment guards use `IsUserCall()` (none needed here).
- [ ] Optional: run the Gno contract review guide for AI agents (docs page "Contract review guide for AI agents") over the realm and log findings.

Exit check: full realm test suite green, gas numbers recorded, security checklist ticked.

---

## Phase 3: Render pages and local end-to-end (Fri 11 and Sat 12 Dec) (MVP)

Goal: a working product in gnodev with readable pages.

- [x] `render.gno`: router for `` , `about`, `org/<slug>`, `org/<slug>/e/<id>`, `org/<slug>/office/<office>`. Unknown path returns a short friendly page, never a panic.
- [x] Election page layout: title, phase badge in words, a simple timetable table, roll hash with attestations ("3 of 4 candidates have attested"), candidate list with statements, committed versus revealed counts, result block with winner or tied or void and the reason, "how to verify" lines.
- [x] Phase-aware instructions on each election page: one sentence telling a voter what to do right now.
- [x] Use only the Markdown features confirmed in Spike F. If tables do not render, switch to lists.
- [x] Filetests for the Render output of each page in each phase (Draft, Nomination, Voting, Reveal, Closed, Certified, Cancelled). Use `--update-golden-tests` only after reading the diff.
- [x] Local E2E script `scripts/e2e-local.sh` using `gnokey maketx call` against gnodev: creates an org, an election, adds 6 voters, nominates 3 candidates, commits, reveals, certifies. Because gnodev has auto-funded keys, create the voter keys with `gnokey add`. Use short windows (for example 60 to 90 seconds each) so the script finishes in minutes.
- [x] Run the script, open the pages in the browser, fix anything confusing.

Exit check: the E2E script passes end to end locally and the pages look right in gnoweb.

---

## Phase 4: UI and UX with Claude Design (Sat 12 and Sun 13 Dec) (MVP, run alongside Phase 5)

Goal: a clear, mobile-first experience for non-technical students. Use Claude Design (the Design artifact type) for every visual deliverable below, then implement the exported result as static files in `web/`. Call the artifact tool's type listing first and create from the Design type. Do not hand-build these as plain HTML if the Design type is available.

Constraints the designs must respect:
- The Gno pages are Markdown in gnoweb, so visual design applies to the helper page, the share assets, and the README, not to the Render pages' layout. Images inside Render pages must be inline `data:` SVG or hosted on GitHub or imgur.
- Mobile first. Students will use phones. Large tap targets, no horizontal scrolling, readable at arm's length.
- Plain language. Say "Seal your vote" and "Open your vote", not "commit" and "reveal", in the UI. Keep the technical names in tooltips and in the README.
- No claim of secrecy. Show a one-line honest note: "Your vote is public after the reveal."

Deliverables:
- [x] Brand and style sheet: name Chapter, a simple mark, two colours plus neutrals, type scale, spacing. Keep it to one page.
- [x] Ballot helper page design (the key screen). Inputs: organisation slug, election ID, your address, candidate address (pick from a list pasted by the user or typed), and a salt that is generated for you with a "Download my salt" button. Outputs: the sealed hash, the exact `gnokey maketx call` command for Commit, and later the command for Reveal. A step indicator (1 Seal, 2 Wait, 3 Open). A warning that losing the salt means the vote cannot be opened.
- [x] States for the helper: empty, filled, generated, copied, error (bad address format, short salt), and reveal mode.
- [x] Result card visual: one printable page (A4 and phone width) that shows the result as the Render page does. Produce it as an inline SVG template that the Render function can embed as a `data:` URI if Spike F shows images render, otherwise use it only in the README and the demo video.
- [x] Phase diagram (Draft, Nomination, Gap, Voting, Reveal, Closed, Certified) as a clean SVG for the README and the video.
- [ ] Pilot onboarding one-pager (printable, WhatsApp-friendly image): install a wallet or key, get test funds, find the election page, seal, open. Use screenshots from the real flow once Phase 5 is done.
- [x] Demo landing page (single static page) with the pitch, the deployment link, the repo link, and a "how to vote in 3 steps" block.
- [x] Review each design on a 360 px wide viewport and at desktop width. Check contrast and keyboard order.
- [x] Implement the helper page in `web/` as plain HTML, CSS, and JavaScript with no build step. Use `crypto.subtle.digest('SHA-256', ...)` and `crypto.getRandomValues`. The salt never leaves the browser. No analytics, no network calls.
- [x] Browser tests (Node script or a test page) that load `docs/test-vector.json` and assert the helper's hashes match the Gno tests byte for byte.
- [ ] Host the `web/` folder (GitHub Pages). Put the link in the README.
- [x] (STRETCH) Adena wallet integration so students can sign without `gnokey`. First read the Adena docs and log what it supports. Skip if it needs more than half a day.

Exit check: a first-time user can produce a valid sealed hash and the right command on a phone in under two minutes. The browser hash equals the Gno hash for the whole test vector.

---

## Phase 5: Testnet deployment and seeded demo (Sat 12 and Sun 13 Dec) (MVP)

Goal: the product live on Onyx with a complete, believable election on-chain.

- [x] (ASK) Monarch provides a funded Onyx address, funded through https://faucet.gno.land. The agent never handles the mnemonic. Deployment commands are run by Monarch or in a session where Monarch has unlocked the key.
- [x] Confirm the current testnet chain ID and RPC on https://docs.gno.land/resources/gnoland-networks/ (expected `onyx-1`, `https://rpc.onyx.testnets.gno.land:443`).
- [x] Check the faucet balance and the gas price: `gnokey query auth/gasprice -remote <rpc>`.
- [x] Simulate then deploy the pure package: `gnokey maketx addpkg ... -simulate only`, then the real call with the suggested gas plus a margin. If a CLA error appears, sign at `gno.land/r/sys/cla` and retry.
- [x] Deploy the realm. Wait a few seconds and retry if a call fails right after deployment. If refused, check `https://gpas.latest.testnets.gno.land` with the exact path.
- [x] Verify with `gnokey query vm/qrender -data "gno.land/r/<g1addr>/chapter:" -remote <rpc>` and in gnoweb. Record the URLs.
- [x] Write `scripts/seed-testnet.sh`: create 12 test keys, fund them from the faucet or from the deployer, then run a complete election with realistic windows (use a short 10 to 20 minute timetable for the demo election). Keep test keys outside the repo.
- [x] Label seeded wallets clearly in the organisation description ("demo wallets, not real voters").
- [x] Run the three attack demonstrations on-chain and save the failed transaction outputs for the video.
- [ ] Record the transaction hashes and Gnoscan links. Check which Gnoscan network shows Onyx and log it.
- [x] `scripts/redeploy.sh`: one command that redeploys everything to a fresh testnet. Test it on gnodev.
- [x] Update the README deployment section.

Exit check: a visitor can open the realm in gnoweb and see a completed demo election with a certified result.

---

## Phase 6: Shadow pilot with NAMTECO members (Sun 13 to Tue 15 Dec) (STRETCH but high value)

Goal: real participants, real feedback, and honest numbers. Run beside the official process, never in place of it.

- [ ] (ASK) Monarch confirms the pilot group, the office to elect (a non-official, low-stakes office such as "demo class rep"), and the dates.
- [ ] Choose a timetable that finishes by Tue 15 Dec: nomination 13 Dec, voting 14 Dec, reveal 15 Dec.
- [ ] Prepare the onboarding one-pager and a 5-minute screen recording of the flow.
- [ ] Collect addresses from participants and add them to the roll before nomination starts. Do not store names on-chain.
- [ ] Brief participants: it is a testnet pilot, play funds, votes are public after reveal.
- [ ] Support window: check the election page every few hours, answer questions, log issues.
- [ ] Certify on schedule. Record participation: roll size, committed, revealed, certified result.
- [ ] Send a three-question feedback form (was it clear, what failed, would you use it for a real election).
- [ ] Count only real participants in any claim. Do not count team-funded wallets as users.
- [ ] Fallback if participation is under 5 people: describe it as a small usability test, keep the numbers honest, and do not oversell.

Exit check: a certified pilot election with real numbers and feedback quotes (with permission).

---

## Phase 7: Composability demo (Mon 14 Dec) (STRETCH, only if Phases 1 to 5 are green)

Goal: show that an election result can control something else.

- [ ] `consumer/dues`: a small realm that holds testnet GNOT for an organisation and lets only the current `OfficeHolder` of an office release funds to a stated address. Use `chain/banker` [V: gno-stdlibs lists `NewBanker` and `SendCoins`]. Verify the exact banker type names and the recommended pattern in the docs and the repo before writing it.
- [ ] Tests: the certified holder can release, a candidate who lost cannot, and a non-holder cannot.
- [ ] Render page for the dues realm showing the balance, the current holder from Chapter, and a log of releases.
- [ ] Deploy to Onyx and add 30 seconds to the demo video.
- [ ] If this takes more than one day, cut it. Keep the Spike H cross-realm read demonstration instead.

---

## Phase 8: Documentation and video (Tue 15 and Wed 16 Dec) (MVP)

- [ ] README following brief.md section 12: pitch, problem (with "allegations" wording), phase diagram, step-by-step guide with the real commands, test instructions, deployment links, verification-log summary, and the full honest limits section.
- [x] Architecture section with the three layers and a data-flow diagram.
- [x] A "Rules and the tests that prove them" table mapping each rule in brief.md section 7 to a test name.
- [x] Gas and storage numbers from Phase 2 in a small table.
- [x] Pilot results section (or "not run" with the reason).
- [x] Credit every library and the Gno docs used.
- [ ] Record the demo video (3 to 4 minutes) following brief.md section 12. Use the seeded election and the saved failed transactions. Add captions.
- [ ] Upload the video, put the link in the README.
- [x] Re-read the README as a first-time visitor. Fix anything that needs context.

Exit check: a judge can understand and run the project from the README alone.

---

## Phase 9: Submission and buffer (Wed 16 to Thu 17 Dec)

Rule change of 11 Dec 2026: the build must be live on Gno.land mainnet (`gnoland-1`) by Fri 18 Dec 01:00 UTC, deployed from the testnet key. See docs/deploy.md section 6.

- [ ] Deploy the v2 realm on Onyx so the newest build passes GPAS before the screening cut-off (Wed 16 Dec 01:00 UTC).
- [ ] Wait for the organisers' GNOT at the deployer address, then deploy `p/electionlogic` and `r/chapter` on mainnet with `CHAINID=gnoland-1 REMOTE=https://rpc.gno.land:443`.
- [ ] Run a small real election on mainnet and point the helper default and the site links at mainnet.
- [ ] DoraHacks: add "Mainnet deployment link" and "Mainnet realm or package path" as the first two lines of the build's Details, and save.

- [ ] Final run: `gno fmt`, `gno lint`, `gno test ./...` all green. Re-run `scripts/e2e-local.sh`.
- [ ] Confirm the testnet deployment still works (testnets may reset). If it was reset, run `scripts/redeploy.sh` and `scripts/seed-testnet.sh`, then update every link.
- [ ] Check the submission list from the hackathon brief: deployment link, public repo, README, demo video, short description, genuine Gno component, name without the "Gno" prefix.
- [ ] Check that the repo contains no keys, mnemonics, or `.env` files. Search the git history too.
- [ ] Submit on DoraHacks by Wed 16 Dec night. Save a screenshot of the confirmation.
- [ ] Thu 17 Dec: buffer only. Fix small issues, join the #gnome-tavern-hackathon Discord channel to ask any final questions, and post progress.
- [ ] After submitting: plan retention work only if Chapter wins (mainnet deployment, monthly release, 50 unique addresses by month 3).

---

## Daily checkpoints

| Date | Must be true by end of day |
|---|---|
| Mon 7 Dec | Phase 0 spikes logged, hello-world green |
| Tue 8 Dec | Timetable and commitment logic tested |
| Wed 9 Dec | Pure package complete |
| Thu 10 Dec | Realm entry points working in tests |
| Fri 11 Dec | Attack tests green, Render pages started |
| Sat 12 Dec | E2E local passes, deployed to Onyx |
| Sun 13 Dec | Helper page live, seeded election on-chain, pilot started |
| Mon 14 Dec | Pilot running, composability demo done or cut |
| Tue 15 Dec | Pilot certified, README drafted |
| Wed 16 Dec | Video recorded, submitted |
| Thu 17 Dec | Buffer |

If you fall more than half a day behind, cut in this order: Adena integration, composability demo, pilot polish, extra Render pages. Never cut the attack tests, the honest limits, or the demo video.
