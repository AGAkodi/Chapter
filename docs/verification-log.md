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
- Result (gno test): works. gnodev check pending until the gnodev binary finishes downloading.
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
