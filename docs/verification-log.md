# Verification log

Each entry: date, question, how tested, result, source.
Primary sources: https://docs.gno.land/ and the gnolang/gno repository at tag `v1.8.1` (the installed binary version). The docs folder of that tag is the same content as docs.gno.land.

## Environment

- 2026-12-07. Host is Windows 11. The Gno installer supports Linux and macOS only, so the toolchain runs inside WSL2 Ubuntu. The repo lives on the Windows drive and is reached from WSL at `/mnt/c/Users/akodi/desktop/workspace/Chapter`.
- 2026-12-07. Installed `gno v1.8.1` with the official `misc/install.sh` (script read before running; it verifies sha256 against the release CHECKSUMS file). The network here runs at about 20 to 30 KB/s, so the binaries took a long time.
- 2026-12-07. A full `git clone` of gnolang/gno failed twice (connection dropped). Fallback: sparse, blobless clone of tag `v1.8.1` with only `gnovm/stdlibs`, `gnovm/tests/stdlibs`, `examples/gno.land/p/nt` and `docs`. `GNOROOT` points at it so `gno doc` works. `gno test` did not need it: it fetched `p/nt` packages by itself ("gno: downloading gno.land/p/nt/uassert/v0").

## Spikes (Phase 0)

### Spike A: time in tests
- Question: does `time.Now()` inside realm code follow `testing.SkipHeights`?
- Test: `r/spike` (removed after the spike). A realm function returns `time.Now().Unix()`. The test reads it, calls `testing.SkipHeights(10)`, reads it again.
- Result: yes. Test and realm both moved from 1234567890 to 1234567940, a difference of 50 seconds. The test clock starts at 1234567890.
- Source: `gnovm/tests/stdlibs/testing/context_testing.gno`, `SkipHeights` adds `count*5` seconds. Docs: `docs/resources/gno-stdlibs.md`.
- Decision: the realm reads `time.Now().Unix()`. The pure package still takes `now` as an argument, which keeps it easy to test with exact boundaries.

### Spike B: `p/` package in a workspace
- Question: can `r/...` import a local `p/...` package through `gnowork.toml`?
- Test: `r/spike` imports `gno.land/p/<addr>/electionlogic` and calls `PhaseDraft.String()`.
- Result (gno test): works.
- Result (gnodev v1.8.1): `gnodev -no-watch -empty-blocks ./p/electionlogic ./r/chapter` loads both and the realm resolves the local `p/` import. Checked 2026-12-07 by running `scripts/e2e-local.sh`.
- Decision: keep the two-package layout (workspace).

### Spike C: caller and gating
- Question: which `realm` methods identify the caller, and is `IsUser()` true for MsgCall and MsgRun?
- Test: `Who(cur realm)` returns `cur.Previous()` fields. Called under `testing.NewUserRealm(addr)` and `testing.NewCodeRealm("gno.land/r/demo/other")`.
- Result: user realm gives the user address, `IsUser=true`, `IsUserCall=true`, empty pkgpath. Code realm gives the realm's derived address, `IsUser=false`, `IsUserCall=false`.
- Source code: `gnovm/stdlibs/chain/runtime/frame.gno`. `IsUser()` is `IsUserCall() || IsUserRun()`. `IsUserCall()` is true only for MsgCall (empty pkgpath). `IsUserRun()` is true for MsgRun (`<domain>/e/<addr>/run`).
- Decision: ballot actions (Nominate, AttestRoll, Commit, Reveal) require `cur.Previous().IsUser()`. This allows MsgCall and MsgRun from the user's own key and refuses other realms.

### `cur.IsCurrent()` on your own `cur` (docs conflict)
- Question: brief.md and CLAUDE.md say every crossing function should start with `if !cur.IsCurrent() { panic(...) }`. Is that right?
- Sources disagree. `docs/resources/gno-interrealm-v2.md` section 5.2: your own `cur` is always current, so the check refuses nobody; `IsCurrent()` is meant for a realm value a caller passes in. `docs/resources/gno-security-guide.md` sections 8 and 9 still list "takes `cur realm` and authenticates via `cur.IsCurrent()`" and show it in the worked example.
- Decision: keep the check. It costs nothing, satisfies the security checklist, and protects against a future change in semantics. Authorisation itself always comes from `cur.Previous().Address()`. brief.md section 10 notes the conflict.

### Abort assertions in tests
- Question: how to assert that a crossing call panics with a given message.
- Source: `examples/gno.land/p/nt/uassert/v0/uassert.gno`, `AbortsWithMessage(t, rlm, msg, f)` uses `revive`.
- Test: `uassert.AbortsWithMessage(t, cur, "negative", func(cur realm) { Bump(cross(cur), -1) })` passes and state is unchanged afterwards. The closure parameter must be named `cur` or the preprocessor refuses it ("a crossing function's first realm argument must have name `cur`").

### Spike E: helpers
- `encoding/hex` exists in v1.8.1 (`EncodeToString`). Chapter keeps its own 10-line encoder in `p/electionlogic` so the hash format has no outside dependency; both give the same output (checked against Python in the test vector).
- Address validation: the `address` type has `IsValid()` (bech32 check). Source: `gnovm/stdlibs/chain/address_test.gno`.
- Events: `chain.Emit(typ string, attrs ...string)`, import `"chain"`. Source: `gnovm/stdlibs/chain/emit_event.gno`.

### Spike H: read access for other realms and from outside
- Question: can another realm import `r/chapter` and call a plain getter, and can a user read a getter without a transaction?
- Test: `r/chapter/filetests/crossrealm_filetest.gno` runs as `gno.land/r/test/officeboard`, imports `r/chapter`, and calls `OfficeHolder` and `ElectionResult` after a certified election. It passes.
- Outside reads: `gnokey query vm/qeval -data 'gno.land/r/<addr>/chapter.OfficeHolder("org","office")' -remote <rpc>` evaluates an expression in the realm read-only. Sources: `docs/builders/query-state-api.md`, `docs/users/interact-with-gnokey.md`.
- Decision: keep the four getters as plain functions that return value copies.

## Test-writing findings (Phase 2)

- 2026-12-07. `testing.SetRealm` affects only the frame that calls it. Inside a closure, a `SetRealm` call is lost and the earlier caller leaks into the next crossing call. Fix: call `SetRealm` in the test body, or in a helper that makes the crossing call itself. Found by probing: a commit made from a closure was recorded under the previous voter. Source code: `gnovm/tests/stdlibs/testing/context_testing.gno`.
- 2026-12-07. `uassert.AbortsWithMessage` with a `func(cur realm)` callback crosses again, so the test realm becomes the caller. Chapter uses the plain `func()` form and sets the caller first.
- 2026-12-07. A function may have only one `realm` parameter named `cur`, and it must be the first one. The preprocessor refuses other names.
- 2026-12-07. `testutils.TestAddress(name)` refuses names longer than 20 bytes. The test helper hashes the label first.
- 2026-12-07. In `gno test`, a call recovered by `revive` keeps the state it changed before the panic. On-chain the whole transaction reverts. So `AddVoters` validates the whole batch before it writes anything, which gives the same result in both places.
- 2026-12-07. `gno test --update-golden-tests` writes the `Gas` value one lower than the measured value, so the test then fails. The `Gas` line in `z_100voters_filetest.gno` is set by hand to the measured value. Seen in v1.8.1.

## Gas and storage (Phase 2)

- 2026-12-07. `r/chapter/filetests/z_100voters_filetest.gno`: one org, one election, 100 voters added in one call, 3 candidates, 100 commits, 100 reveals, certify.
- First design kept separate trees per election for roll, commitments and reveals: Storage 653,829 bytes. After merging them into one `ballot` record per voter: Storage 332,648 bytes, Gas 489,297,669 for the whole script.
- At 100 ugnot per byte the full 100-voter election locks about 33.3 GNOT of storage deposit on-chain, spread over the officer and the voters. Per-call gas on a live node is recorded below once measured with `-simulate only`.
- Certify reads only the candidate counts, so its cost does not grow with the roll.

## Design deviations

- 2026-12-07. Reveal window. brief.md allows `revealEnd >= votingEnd`. A zero-length reveal window means nobody can open a vote, so every election would end void. `ValidateTimetable` refuses `RevealEnd == VotingEnd` with "reveal window is empty". brief.md section 7 is updated.
- 2026-12-07. Markdown escaping. User text (org names, statements, cancel reasons) is escaped with `gno.land/p/nt/markdown/sanitize/v0` (`InlineText`, `TableCell`) before it goes into Render output, so a statement cannot inject links or break a table. Source: `examples/gno.land/p/nt/markdown/sanitize/v0`.

### Spike D: commas and `|` in `gnokey maketx call -args`
- Test: `scripts/e2e-local.sh` sends `AddVoters` with six addresses joined by commas in one `-args`, and `Nominate` with the statement "Demo wallet v1, standing for class-rep. Plans: fees, timetable | notes." in one `-args`.
- Result: both arrive intact. Each `-args` flag is one argument; commas and `|` need no escaping beyond normal shell quoting. The statement renders correctly inside a Markdown table because `sanitize.TableCell` escapes the pipe.
- Source: `docs/users/interact-with-gnokey.md` (one `-args` per parameter). Decision: keep `AddVoters` with a comma list.

### Spike F: Render in gnoweb
- Test: gnodev's gnoweb at http://127.0.0.1:8888, page `/r/<addr>/chapter:org/demo-union/e/1`, during the E2E run.
- Result: headings, bold text, tables, inline code, lists and links to `/r/<addr>/chapter:org/...` all render. gnoweb builds a "Contents" sidebar from the `##` headings and adds breadcrumb links for each path segment. The path after `:` reaches `Render` as written; query strings and trailing slashes are handled by Chapter's router (tested in filetests).
- `data:` SVG images: not tested, because Chapter's pages use no images. The phase diagram and result card stay in the README and the video.
- Gnoweb option `-web-html` is off by default, so raw HTML in Render output is not rendered. Chapter uses none.

### Spike G: gnoweb surface
- Tabs: Content (Render output), State (stored state), Source, Actions (`$help`) and Run (`$run`).
- Actions lists every exported function with its doc comment, a form for the arguments, a Key/Address box and a mode switch ("Full Security": build, `gnokey sign`, `gnokey broadcast`; "Fast": one `maketx call`). It prints the ready-made gnokey command. It also has an expression evaluator for read-only calls such as `OfficeHolder("org","office")`.
- A function link is `/r/<addr>/chapter$help&func=Commit`. The ballot helper still prints the full command because the generated one has `-args $''` placeholders and a high default gas fee.

## Local end-to-end and deploy check (Phase 3 and 5 prep)

- 2026-12-07. `scripts/e2e-local.sh` passed on gnodev v1.8.1: org, election, 6 voters, 3 candidates, roll frozen and attested, 6 seals, 6 openings, certified Elected, office holder read back with `vm/qeval`. Five attacks were refused with their exact panic messages: roll edit after nomination, reveal before voting closes, wrong salt, double reveal, early certify.
- gnodev makes no empty blocks by default (`-empty-blocks=false`), so block time stands still without transactions. The script passes `-empty-blocks`. Source: `gnodev local -h`.
- `scripts/redeploy.sh` was tested on the same gnodev node with a fresh key: it copied both packages, swapped the namespace to that key's address, dropped test files, and deployed. `vm/qrender` on the new path returned the home page. A second election then ran on that copy.
- Deploy cost on gnodev (gas price 1 ugnot per 1000 gas): `p/electionlogic` 18,340,230 gas and 39,031 bytes (about 3.9 GNOT deposit); `r/chapter` 63,731,105 gas and 57,880 bytes (about 5.8 GNOT deposit). The first realm attempt with 50,000,000 gas wanted ran out of gas; the script now defaults to 70,000,000.
- Per-call gas used on gnodev, 6-voter election (storage delta in bytes): CreateOrg 6.10M (2,987); CreateElection 8.05M (7,139); AddVoters with 6 addresses 12.53M (16,345); FreezeRoll 11.75M (88); Nominate 9.95M to 11.29M (3,225 to 5,251); AttestRoll 8.74M to 9.17M (20 to 48); Commit 9.91M to 10.13M (112 to 137); Reveal 11.39M to 12.10M (64); Certify 9.90M (1,088).

## Security checklist pass (gno-security-guide sections 8 and 9)

- 2026-12-07. All 11 exported crossing functions (CreateOrg, CreateElection, AddVoters, RemoveVoter, FreezeRoll, Cancel, Nominate, AttestRoll, Commit, Reveal, Certify) take `cur realm`, start with `cur.IsCurrent()`, and authorise with `cur.Previous().Address()`. No `address` parameter is used for authorisation.
- Intentionally permissive: `FreezeRoll` and `Certify` may be called by anyone, by design (brief section 7, rules 2 and 10). They only do what the timetable already allows.
- Getters (`OfficeHolder`, `IsOnRoll`, `RollHash`, `ElectionResult`) are pure reads and return value copies. No exported function returns a pointer. No `realm` value is stored. `unsafe` is used once, for the Render base path, never for authorisation. No coins are handled, so no `IsUserCall()` payment guard is needed.

## Onyx deployment

- 2026-12-07. Deployer key `chapter-deployer` (made in gnokey by Monarch; the agent never saw the passphrase or recovery phrase), address `g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp`, funded with 300 GNOT.
- `gno.land/p/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/electionlogic`: simulated 14,400,638 gas, deployed at height 1,696,929, tx `t7IKFxEermWh87B1CDLFOaXf7all6mGp6IIKTZ4pxXI=`.
- `gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter`: simulated 50,622,677 gas, deployed at height 1,697,055, tx `ccBT+xoWFPyWXhy/8pr4tHFYgKxMhv7LfcWK+KB8iLo=`.
- Gas on Onyx was lower than on gnodev (14.4M versus 18.3M, 50.6M versus 63.7M). No CLA signature was needed.
- Checked with `gnokey query vm/qrender -data "gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter:"`, which returns the home page. Live gnoweb page: https://onyx.testnets.gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter (gnoweb marks it as a "Community realm"). `https://latest.testnets.gno.land/...` redirects (HTTP 302).

## Seeded demo election on Onyx

- 2026-12-07. `scripts/seed-testnet.sh` ran election 1 of org `chapter-demo` ("Chapter Demo Union (demo wallets, not real voters)"), office `class-rep`, with 12 demo wallets and a demo officer. Monarch funded the demo officer with 40 GNOT; every other key is a throwaway demo key outside the repo.
- Result: certified Elected, 8 of 12 opened votes, 12 sealed and 12 opened, quorum 6, roll hash `ea500055b1d5af1f1ccd0bd25cbc528f9c124bc7ab6ac242e1f92a5fd21501eb` attested by all 3 candidates. Certify tx `qKW42A/Rh/T7DLEt/LOcZaZYtGaZZ9yHRnov0LdqeUs=` at height 1,697,453. Page: https://onyx.testnets.gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter:org/chapter-demo/e/1
- Five attacks were refused on Onyx with their exact messages: roll edit after nomination, reveal before voting closes, wrong salt, double reveal, early certify. Outputs are in `docs/demo-onyx/`. gnokey simulates before it broadcasts (`-simulate test` is the default, docs/resources/gas-fees.md), so a refused call never reaches a block and has no tx hash. That is the expected behaviour: the chain refuses it before it costs anything.
- Two problems on the way, both fixed in the scripts: (1) the Onyx RPC dropped a connection (EOF) during a simulation; `tx` now retries only failures in the simulation step, where nothing was broadcast, and funding skips voters already funded. (2) The first `FreezeRoll` ran when block time had just reached the nomination start and was refused; `wait_until` now waits 3 seconds past the target. A second call froze the roll, and the run resumed with `continue_election`.
- Gnoscan: not checked. Gnoweb at onyx.testnets.gno.land shows the pages and state, which is enough for the README links.

## Adena wallet in the ballot helper

- 2026-12-08. Question: how does a static page connect to Adena and send a realm call?
- Sources: https://docs.adena.app/integrations/ (detect-wallet, establish-connection, get-account-info, get-network-info, network/add-a-custom-network, network/switch-network, transactions/sign-and-send-a-transaction, detect-events, errors). Request types read in the source: `onbloc/adena-wallet` `packages/adena-extension/src/inject/types/transactions.ts` (`TransactionParams` is `messages`, `memo`, `networkInfo`, `arguments`, with no gas fields), and `gnolang/gno-js-client` `MsgCall` (`caller`, `send`, `max_deposit`, `pkg_path`, `func`, `args`).
- Result: the page uses `window.adena`. Connect is `AddEstablish("Chapter")`, then `GetNetwork`; if the chain is not `onyx-1`, `SwitchNetwork("onyx-1")`, and on `UNADDED_NETWORK`, `AddNetwork({chainId, chainName, rpcUrl})` first. `GetAccount().data.address` fills "Your address". Sending is `DoContract({messages:[{type:"/vm.m_call", value:{...}}], memo, networkInfo})`. Adena estimates gas and shows the fee in its own window. Responses are matched on `type`, as the errors page advises, since numeric codes are reused.
- Tests: `web/test.mjs` checks the request shape and the plain-language results (93 checks). In the browser, a mock `window.adena` walked through connect, add network, switch, account, seal and open; the request matched the types above, a realm panic showed as "The realm refused it: reveal is not open.", and a form address that differs from the wallet account is stopped before sending. Not yet tested with the real extension; the built-in browser pane has no extensions.
- The page still makes no network calls itself. Adena signs and broadcasts. Without Adena the page works as before and the gnokey command stays.

### Wallet connection required, and why Adena did not open (2026-12-08)

- Report from Monarch: pressing Connect Adena did not bring up the extension.
- Adena's manifest runs its content script on `<all_urls>` at the default time (after the page loads). The content script inserts `<script src="chrome-extension://.../inject.js">`, which defines `window.adena`. Source: `onbloc/adena-wallet` `packages/adena-extension/manifest.json` and `src/content.ts`.
- Likely causes: (1) the Claude app's built-in browser pane, which runs no extensions, so `window.adena` never exists and the old button opened adena.app; (2) the page's `script-src 'self'` policy, which some browsers may apply to the inserted tag. Fixes: `script-src` now also allows `chrome-extension:` and `moz-extension:`; the page waits up to 1.5 s for `window.adena` before saying it is missing; the missing state explains where Adena can run instead of silently opening adena.app; account and network listeners are registered after connecting, since `window.adena` may appear late.
- Design change (Monarch's decision): a connected wallet is required to vote. "Your address" is read-only and filled from the wallet, the Seal and Open buttons stay disabled until Adena is connected, and an account or network switch in Adena clears the form. The gnokey command remains under "Use gnokey instead" for keys kept in gnokey.
- Assets now carry `?v=3` so browsers fetch new CSS and JS after an update (a stale cached stylesheet hid the wallet bar's style during testing).
- Tested with a mock `window.adena` injected 500 ms after load: missing state, Check again, connect, account switch, seal and send. `node web/test.mjs`: 93 passed.

### Officer adds named candidates; voters pick from a list (2026-12-10)

- Decision (Monarch, scope change): voters should not have to find candidate addresses. The officer (the organisation's founder) now adds candidates with `AddCandidate(cur, org, electionID, candidate address, name)` during Nomination. Self-nomination (`Nominate`) is removed. Candidate addresses stay on chain, so `OfficeHolder` still returns an address and candidates still attest the roll. The sealed-vote format is unchanged, so `docs/test-vector.json` still holds.
- Rules and their panic messages: officer only (`only the officer can do this`); Nomination only (`nomination is not open`); candidate on the roll (`candidate is not on the roll`), once (`already a candidate`); name 1 to 64 characters with no newline (`name: ...` from `electionlogic.ValidateText`) and unique in the election (`candidate name already used`). Tests: `TestNominationRules`, `TestAttackOfficerAsCandidate`, `TestAttackVoterAddsCandidate`, plus the updated filetests.
- How voters get the list without the helper making network calls: during Voting and Reveal the election page shows a "Vote in this election" link to the hosted helper with `?org=..&e=..&c=<address>:<name>` per candidate. The realm percent-encodes every byte outside the URL unreserved set (`queryEscape` in `render.gno`), and `Chapter.parseCandidates` in `web/chapter.js` decodes it. `web/test.mjs` decodes the exact link from the `render_phases` golden output, including a name with `*`, `|` and `&`, so encoder and decoder are checked against each other (100 checks pass).
- Address type: `address.IsValid()` is the same check `AddVoters` already uses (`checkNewVoter`).
- Gas on gnodev (local E2E, 6 voters): AddCandidate 9.6M to 11.3M, 3,176 to 5,203 bytes. Local E2E passed with three named demo candidates.
- Deployment: packages on chain cannot be replaced, so the changed realm goes to `gno.land/r/<addr>/chapter/v2` (`REALM_SUFFIX=/v2` in `scripts/redeploy.sh`, which also rewrites the staged `gnomod.toml` module line). Gno ignores a `/vN` suffix when matching the package name, so the package stays `chapter` (CLAUDE.md section 4). `p/electionlogic` is unchanged and is not redeployed.
- Privacy note added to the README limits: candidate names are public and permanent on chain.

### Mainnet deployment rule and the network in the vote link (2026-12-11)

- The hackathon organisers changed the rules on 11 Dec 2026: builds must be deployed on Gno.land mainnet (chain ID `gnoland-1`, RPC `https://rpc.gno.land/`) by Fri 18 Dec 2026 01:00 UTC, from the key used on testnet. Source: the organisers' update, pasted by Monarch.
- Checked on mainnet with `gnokey query`: chain `gnoland-1` at height 2,215,875; gas price `1ugnot` per 1000 gas; storage price `100ugnot` per byte; `p/nt/avl/v0`, `p/nt/seqid/v0`, `p/nt/ufmt/v0` and `p/nt/markdown/sanitize/v0` exist. The deployer address `g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp` had no mainnet account yet (`auth/accounts` returned null), so it had received no GNOT at the time of the check.
- GPAS on Onyx (https://gpas.onyx.testnets.gno.land/) lists `gno.land/p/g1knx.../electionlogic` and `gno.land/r/g1knx.../chapter` as passed (verdicts 2026-12-07).
- Change: the vote link now carries `net=<chain ID>` and `r=<realm path>`. The realm reads them from `runtime.ChainID()` (`chain/runtime`, found in `gnovm/stdlibs/chain/runtime/native.gno`) and `unsafe.CurrentRealm().PkgPath()`. The helper switches network only to a chain and realm listed in `NETWORKS` in `web/chapter.js`, so a crafted link cannot send votes to a look-alike realm. In filetests `runtime.ChainID()` is empty, so the golden link shows `net=&r=...`; a link with an unlisted network shows an error in the helper instead of a candidate list. `web/test.mjs`: 104 checks pass. Realm tests and lint pass; the 100-voter filetest moved from 489,817,610 to 489,905,015 gas and from 332,628 to 332,632 bytes.

### Audit fixes (2026-12-12)

- Full audit in `docs/audit.md`. Fixed: the helper's gnokey command now asks for 20,000,000 gas (Reveal measured at up to 12.1M; the old 10M ran out); results, tie lists, the office page, the organisation page and the ballots page show the candidate's name beside the address; the realm's About page no longer says "testnet demo only", since the same code goes to mainnet; the Voting and Reveal advice no longer mentions a vote link when there are no candidates; `ValidateText` no longer shadows the `max` builtin and the unused `MaxStatementLen` is gone; the helper keeps the result of a send when the account changes mid-send, and marks the salt saved only after the file is made; `expect_fail` turns off the "already means it went through" retry rule; the seed script checks the officer's balance first.
- Checks: `gno fmt -diff` and `gno lint` clean; 18 pure tests, 38 realm tests and 4 filetests pass; `node web/test.mjs` 106 pass; `scripts/e2e-local.sh` passed and its page shows "Elected: Demo candidate Ada \(v1\) (`g1wcp94...`)". In the browser, with a stand-in for `window.adena` that switches account before answering, the send result still showed and no script error was raised.
- 100-voter filetest after the fixes: 490,477,232 gas and 332,643 bytes.
- Bash check: a `local` variable set in `expect_fail` is visible to `tx` inside `$( )` and does not leak after the function returns.

## 12 Dec 2026: organiser page (web/organise.html)

- Question: can the election head run setup in the browser without gnokey, while the voter roll stays?
- How tested: `node web/test.mjs` (124 pass). New checks: timetable rules in the same order as `electionlogic.ValidateTimetable`, name rules as `ValidateText` (64 characters, one line, counted in characters), voter batches of 100 (`MaxAddressesPerCall`), and the organiser's ballot link equal byte for byte to the realm's vote link in the render_phases golden output. Browser run at localhost:8090 with a stand-in `window.adena`: CreateElection, AddVoters (officer's own address left out), two AddCandidate calls, duplicate name and officer-as-candidate refused before Adena opens, share links built, no JS errors, no sideways scroll at 375px.
- Result: works against the current v2 realm; no realm change or redeploy needed.
- Not verified: whether real Adena passes the call's return value back in `DoContract`'s answer. The page reads the election number from it when present (`("4" string)`), otherwise it asks the election head to type the number from the organisation page.
- Source: Adena DoContract response as used in web/wallet.js; r/chapter MaxAddressesPerCall.
