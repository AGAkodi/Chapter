# Chapter code audit

Date: 12 Dec 2026. Scope: every file in the repository at commit `9ec9cd3` plus the uncommitted retry changes in `scripts/lib.sh` and `scripts/election.sh`: the pure package, the realm, the tests, the ballot helper and landing page, the scripts, the CI workflow, the docs, and the git history.

Method: ran every test suite and linter; read every source file line by line against brief.md section 7 (rules), section 13 (attack list) and CLAUDE.md sections 4, 6, 8 and 9 (coding, safety, UI and writing rules); checked the docs against the code; scanned the full git history for secrets.

## Summary

The election rules are implemented correctly and every rule has a passing test. No security hole was found in the realm: authorisation, phase checks, the seal and reveal logic, certification and Markdown escaping all hold. The ballot helper keeps its promise of no network calls, and the browser enforces it. No secret was ever committed.

Four things need fixing before mainnet: the helper's gnokey fallback command runs out of gas, the realm's limits page calls itself "testnet demo only", results show the winner as an address instead of a name, and the demo links point at an unfinished election. Three of these touch the realm, and code on chain is permanent, so they must be fixed before the mainnet deploy.

## Test results

| Check | Result |
|---|---|
| `gno fmt -diff ./...` | clean |
| `gno lint ./...` | clean |
| `p/electionlogic` tests | 18 pass |
| `r/chapter` tests | 38 pass, plus 4 filetests (all phases rendered, cross-realm read, 100-voter gas and storage) |
| `node web/test.mjs` | 104 pass, including the shared hash vector and a decode of the realm's own vote link |
| `scripts/e2e-local.sh` (full election on gnodev) | passed: 6 voters, 3 named candidates, every vote sealed and opened, certified Elected, office holder checked, 5 attacks refused with their exact messages |
| Required attack tests (brief section 13, 22 items) | all 22 present, each asserting the exact panic message; 11 more beyond the list |
| Git history (23 commits) | no key, keybase, `.env` or mnemonic file ever committed; no 24-word phrase in any diff |
| Writing rules | no em or en dashes, no hype words, no secrecy claim, disputes described as allegations |

## Findings

Severity: **High** means fix before mainnet or before submitting. **Medium** is a real bug with limited impact. **Low** is a design limit, a stale document or a style rule.

### High

**H1. The helper's gnokey command runs out of gas.** `web/chapter.js` sets `gasWanted: '10000000'`. Measured gas is 9.9M to 10.1M for Commit and 11.4M to 12.1M for Reveal. The printed Open command therefore fails with out of gas every time, and the Seal command can fail too. Voting through Adena is not affected, because Adena estimates gas itself. Fix: 20,000,000 gas wanted and a 20000ugnot fee, as the scripts already use. **Status:** Fixed: 20,000,000 gas and 20000ugnot; a web test now guards the value.

**H2. The realm calls itself a testnet demo.** The About page in `r/chapter/render.gno` and the README limits say "Testnet demo only. The testnet may reset. Do not run official elections on it." Deployed on mainnet, the realm would state this permanently. Fix: describe the network-independent limit (for example, that Chapter is new and unaudited) and keep the testnet sentence in the README only for the testnet deployment. **Status:** Fixed: the About page lists network-independent limits; the README keeps the testnet note.

**H3. Results name the winner by address only.** Candidates now have names, but the Result section ("Elected: `g1...`"), the tie list, the office page and the opened-ballots page show addresses only. A reader of a certified election cannot see who won without matching addresses by hand. The local end-to-end page shows it: "Elected: `g1wcp94...` with 4 of 6 opened votes", with "Demo candidate Ada" only in the table above. Fix: show the candidate name next to the address in those four places. Realm change. **Status:** Fixed: result, tie list, office page, organisation page and ballots page show "Name (`g1...`)". Tested in `TestHappyPath`.

**H4. Demo links point at an unfinished election.** The landing page, the helper footer, the README and `docs/submission.md` link to election 1 of the v2 realm and describe it as certified on 7 Dec with 8 of 12 votes. That text describes the first realm's demo. Election 1 on v2 stopped part way because the testnet RPC dropped connections. Fix: point every link at the certified v2 demo election and update the figures and date. **Status:** Fixed once the v2 demo seed run is certified (links now point at election 5 of the v2 demo, certified 12 Dec 2026).

### Medium

**M1. A lost result message in the helper.** In `web/helper.js`, if the Adena account changes while a transaction waits for approval, `forgetWallet` sets `pending` to null. When Adena answers, `pending.func` throws, and the voter never sees whether the vote was sent. Fix: keep the function name in a local variable before sending. **Status:** Fixed and checked in the browser with a stand-in wallet that switches account mid-send.

**M2. The salt warning can be skipped.** `web/helper.js` has two click handlers on Download. The first marks the salt as saved even when the second refuses because there is no salt yet. A voter who presses Download too early then gets no "save your salt" warning before sealing. Fix: set the flag only after the file is made. **Status:** Fixed and checked in the browser.

**M3. A false failure in the scripts after a dropped connection.** `scripts/lib.sh` now treats an "already ..." refusal after a dropped connection as proof that the first attempt went through. `expect_fail` relies on the same messages: the double-reveal check expects "vote already opened". If that check hits a dropped connection, the refusal counts as success and the run stops with "the call succeeded but should have failed". Fix: switch the rule off inside `expect_fail`. **Status:** Fixed: `expect_fail` sets `EXPECTING_FAILURE`, which turns the rule off.

**M4. The seed script does not check the officer's balance.** `scripts/seed-testnet.sh` starts an election without checking that the demo officer can pay the storage deposits (about 4.5 GNOT). After interrupted runs, the officer ran dry part way through a new election. Fix: check the balance first and stop with a clear message. **Status:** Fixed: the seed stops early unless the officer holds `OFFICER_MIN` (default 5 GNOT).

### Low

**L1. Office holder after overlapping elections.** `OfficeHolder` returns the most recently certified term, not the term from the most recent election. Two overlapping elections for one office could let the older one, certified later, become the holder. A Void or Tied result keeps the previous holder. Both follow the brief, but neither is written down for users. Fix: document it in the README limits. **Status:** Documented in the README limits and on the realm's About page.

**L2. Quorum is not compared with the roll.** `CreateElection` accepts any quorum from 1 to 100,000, and the roll is filled later, so an officer can set a quorum the election can never reach. The result is a public Void, so no harm is hidden. Fix: document it, or check at the first freeze. **Status:** Documented in the README limits.

**L3. Advice mentions a missing link.** With no candidates, the Voting advice says "Seal your vote now with the vote link below", but no link is shown. Fix: change the advice when there are no candidates. **Status:** Fixed: the advice says there is nothing to vote for; tested in `TestOutcomeNoCandidates`.

**L4. Pure package style.** `ValidateText(s string, max int)` names a parameter `max`, which shadows a builtin (CLAUDE.md section 4). `MaxStatementLen` is unused and a comment still mentions candidate statements. Fix before the mainnet deploy, since mainnet gets a fresh copy. The Onyx copy keeps the old text. **Status:** Fixed: parameter renamed `maxLen`, `MaxStatementLen` removed, comment corrected.

**L5. Stale numbers in the README.** The test status line says 55 tests and 80 web checks (now 56 tests, 4 filetests and 104 web checks). The 100-voter figures moved to 489,905,015 gas and 332,632 bytes after the vote link gained the network fields. **Status:** Fixed.

**L6. A filetest command that runs nothing.** CLAUDE.md and brief.md give `gno test -run "_filetest.gno" .`, which does not reach the `filetests/` folder. The filetests run with `gno test ./...` from `r/chapter`. **Status:** Fixed in CLAUDE.md and brief.md.

**L7. Unfinished demo elections on v2.** Elections 1 to 4 of the v2 demo organisation stopped part way during testnet outages and will never be certified. That is honest, but a reader may wonder. Fix: one line in the README. **Status:** Documented in the README demo section.

## What was checked and holds

- **Access control.** Every state-changing function starts with `cur.IsCurrent()` and authorises with `cur.Previous().Address()`. No `address` parameter is used for authorisation, no `realm` value is stored, and `unsafe.OriginCaller` is not used. Seal, open and attest also require a user account, so another realm cannot act for a voter.
- **Phases.** The phase is computed from block time on every call and never stored. Each action checks its own phase. The roll freezes on the first action at or after nomination start, and the hash is the same whenever that happens, because the roll can no longer change.
- **Seal and open.** The commitment binds version, organisation, election, voter, candidate and salt. Slugs, election numbers and salts cannot contain `|`, so the string cannot be read two ways. A vote counts only on the first matching open, for a real candidate, by a voter on the roll. A copied commitment fails for another voter because the voter address is inside the hash.
- **Certification.** Only after the reveal deadline, only once, by anyone. Only an Elected result writes an office term. Ties are reported, never broken at random. Counting happens at each open, so certifying costs the same for any roll size.
- **Getters.** `OfficeHolder`, `IsOnRoll`, `RollHash` and `ElectionResult` return copies, including a copied tie list.
- **Render safety.** Organisation and candidate names pass through `sanitize.InlineText` or `sanitize.TableCell`, which escape every Markdown control character and fold hidden line breaks. Paths from the URL are never echoed into the page. The vote link percent-encodes every byte outside the unreserved set.
- **Vote link.** The helper accepts only networks and realms on its own list, so a crafted link cannot send votes to a look-alike realm. Names are shown with `textContent`.
- **Helper privacy.** No `fetch`, storage, `innerHTML` or `eval` anywhere. The page's Content-Security-Policy sets `connect-src 'none'`, so the browser blocks network calls even if a bug tried one. Salts come from `crypto.getRandomValues` with rejection sampling. The landing page runs no script.
- **CI.** The Pages workflow runs the web tests, including the shared hash vector, before it publishes.
- **Secrets.** `.gitignore` covers keys, keybases, mnemonics and `.env` files. Demo keys live outside the repo with empty passwords and their mnemonics are discarded unprinted.

## Fix log (12 Dec 2026)

All findings were fixed or documented on 12 Dec 2026 and every suite was rerun: `gno fmt` and `gno lint` clean, 18 pure tests, 38 realm tests and 4 filetests pass, `node web/test.mjs` 106 pass, and the local end-to-end passed. The realm and pure package fixes reach mainnet with its first deploy. The Onyx v2 realm keeps the earlier render code unless a `chapter/v3` is deployed.

## Recommended order (as written before the fixes)

1. H1, M1 and M2: helper fixes. They go live through GitHub Pages and need no redeploy.
2. H2, H3, L3 and L4: realm and pure package fixes, before the mainnet deploy. Mainnet gets the fixed code at the plain `chapter` path. On Onyx they need a `chapter/v3` deploy, which is optional.
3. H4, L5 and L7: point the docs and site at the certified v2 demo once its seed run finishes.
4. M3 and M4: script fixes, before the next seed run.
5. L1, L2 and L6: documentation.
