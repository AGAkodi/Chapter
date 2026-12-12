# Demo video script

Target length: 2:00 or less. The narration is about 280 words, which is just under two minutes at a calm pace. Record the screen first, then read the narration over the edit.

The video follows one small election from start to finish: the problem, what Chapter does about it, the election head setting it up, a voter sealing and opening a vote, the count, one refused attack, and the limits.

## Script

### 0:00 to 0:14 · The problem

**Screen:** the landing page hero, then slowly scroll to the "Demo election" section.

**Caption:** Who checks the election?

**Say:**
> Student union and club elections are often followed by allegations: the date moved, the voter list changed at the last minute, or nobody could check the count. Members have to trust whoever ran it.

### 0:14 to 0:26 · What Chapter does

**Screen:** the "What the realm enforces" section of the landing page.

**Caption:** Rules in code, on Gno.land

**Say:**
> Chapter puts those rules in a Gno.land realm. The timetable is fixed. The voter list freezes before nomination. Votes are sealed, then opened in public, and anyone can certify the count.

### 0:26 to 0:56 · The election head sets it up

**Screen:** `organise.html`. Connect Adena with the Head account. Type the office, show the five times, press **Create the election**, approve in Adena. Paste three voter addresses, press **Add these voters**, approve. Cut to nomination: add two candidates by name, approve each. Show the **Share** card and press **Copy election page link**.

**Caption:** 1 Create · 2 Voters · 3 Candidates · 4 Share

**Say:**
> The election head opens Run an election and connects the Adena wallet. They name the office and set five times: nomination, voting and opening votes. Those times cannot change later. They paste the members' wallet addresses. Only these people can vote. When nomination opens, they add each candidate with the name voters will see. Then they copy one link and share it with the members.

### 0:56 to 1:24 · A voter seals, then opens

**Screen:** open the shared election page on gnoweb. Point at the phase, the roll hash and the candidates. Click **Vote in this election**. The ballot helper opens with the names in the dropdown. Switch Adena to Voter A, connect, pick a candidate, press **New salt**, press **Download my salt**, press **Seal my vote**, then **Seal with Adena**, approve in Adena. Cut to the reveal window: **Open my vote** tab, pick the same candidate, paste the salt from the saved file, press **Open my vote**, then **Open with Adena**, approve.

**Caption:** Seal now · open later

**Say:**
> A member opens the link, connects their wallet and picks a name. The helper makes a salt and seals the vote, so only a hash goes on the chain. They keep the salt; without it the vote cannot be opened. When voting closes, they open their vote with the same salt. The realm checks it against the seal. After that, the vote is public.

### 1:24 to 1:42 · The count

**Screen:** a terminal running the one `Certify` command from the Voter C account. Then the election page shows **Elected**, the winner's name and the opened-vote count. Then the Ballots table. Then the office page with **Current holder**.

**Caption:** Anyone can certify

**Say:**
> After the reveal deadline, anyone can certify. Here a voter does it, not the election head. The page shows the winner, every opened vote, and the new office holder, which other Gno.land apps can check.

### 1:42 to 1:54 · The rules hold

**Screen:** the clip of the election head pressing **Add these voters** again after nomination opened. The page shows the refusal: "roll can only change before nomination starts". Optional quick cut: the wrong-salt refusal, "vote does not match the sealed hash".

**Caption:** Refused by the realm

**Say:**
> Even the election head cannot break the rules. Adding a voter after nomination opens is refused by the realm itself.

### 1:54 to 2:00 · Limits and links

**Screen:** the landing page "Limits" section, then the end card: `agakodi.github.io/Chapter` and `github.com/AGAkodi/Chapter`.

**Caption:** Not a secret ballot. Not audited. Start small.

**Say:**
> Chapter is not a secret ballot, and it is new. Start with small elections.

## Before recording

**Accounts.** In Adena, on the Onyx testnet, make four accounts: Head, Voter A, Voter B, Voter C. Send each about 2 test GNOT from your deployer. The Head account must not be one of the voters.

**Organisation.** Create a new organisation for the video on the Run an election page, under "This is a new organisation", for example `demo-video` named "Demo Video Club". Do this before you start the clock below.

**Timetable.** Real time is about 25 minutes, cut down to two. Let T be the time you press Create.

| Step | Time | What you record |
|---|---|---|
| Nomination opens | T + 4 min | Before this, add the three voters |
| Nomination closes | T + 10 min | Add Voter A and Voter B as candidates, then record the refused voter edit |
| Voting opens | T + 11 min | |
| Voting closes | T + 17 min | Voters A, B and C each seal a vote. Keep every salt file |
| Opening votes closes | T + 23 min | All three open their votes |
| After T + 23 min | | Voter C runs `Certify` |

Set the quorum to 2. Testnet block time can run a little ahead of your clock, so leave a minute of margin and do not cut the windows shorter.

**Certify command.** Run it from Voter C's key in gnokey, or from any key you hold in gnokey (replace the organisation and the election number):

```sh
gnokey maketx call -pkgpath gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter/v2 \
  -func Certify -args demo-video -args 1 \
  -gas-fee 20000ugnot -gas-wanted 20000000 -broadcast \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 <key>
```

**Screen.** Record at 1920 by 1080 with the browser at 125% zoom. Hide the bookmarks bar and close other tabs. Use the light theme so the pages match the site.

**Rehearse once.** Run the whole flow once before the real take. Check that Adena shows the realm's refusal text when you add a voter after nomination opens, and note the exact wording on screen.

## If the testnet is down during recording

Use the certified demo election for the count section: [election 5 on Onyx](https://onyx.testnets.gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter/v2:org/chapter-demo/e/5). For the refusal shot, show the saved output in `docs/demo-onyx/attack-roll-edit.txt`. Say in the narration that these were recorded earlier. The demo election uses 12 demo wallets, not real voters.

## Writing rules this script follows

- Disputed elections are described as allegations.
- It never says the ballot is secret. It says votes are public after they are opened.
- No claims of speed or scale. The limits are stated at the end.
