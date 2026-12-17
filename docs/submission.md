# DoraHacks submission text

Copy each block into the matching DoraHacks field. Once Chapter is live on mainnet, add the two mainnet lines at the very top of Details, as the organisers asked, and save.

## Name

Chapter

## One-line description

Election rules for small organisations, enforced by a Gno.land realm: fixed timetable, frozen voter roll, sealed votes, public certification.

## Links

- Mainnet realm: https://gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter
- Repository: https://github.com/AGAkodi/Chapter
- Live realm on Onyx testnet: https://onyx.testnets.gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter/v2
- Certified demo election: https://onyx.testnets.gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter/v2:org/chapter-demo/e/5
- Ballot helper and site: https://chapter-gnome.vercel.app/
- Run an election (election head page): https://chapter-gnome.vercel.app/organise.html
- Demo video: https://youtu.be/DPdYIxg0TGY

## Details

Mainnet deployment link: https://gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter
Mainnet realm or package path: gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter

**What it is**

Chapter runs elections for small organisations such as student unions, departments and clubs. Student and association elections are often followed by allegations of a moved date, a voter list changed at the last minute, or a count nobody could check. Chapter puts those rules in a Gno.land realm so they cannot be bent by whoever runs the election.

**How an election works**

1. A founder creates the organisation and an election with a fixed timetable: roll editing, nomination, voting, reveal. The dates cannot be changed later.
2. The officer adds voters. The roll freezes when nomination opens, and its hash is shown on the election page.
3. The officer adds candidates from the roll, each with a name. Candidates attest that they checked the roll hash. The officer can do steps 1 to 3 on the Run an election page with the Adena wallet, then share the election link.
4. Voters seal their vote: they send only a hash of their choice and a secret salt. The ballot helper builds the hash in the browser and the Adena wallet signs it. Voters pick a candidate by name from the election page's vote link, so nobody copies an address.
5. In the reveal phase voters open their vote with the salt. The realm checks it against the sealed hash.
6. Anyone can certify the count once reveal closes. The result is stored, and other realms can import `OfficeHolder` to check who holds the office.

**What the realm refuses**

Editing the roll after it froze, voting by someone not on the roll, voting outside the voting window, opening a vote with the wrong salt, opening it twice, the officer voting or standing, a non-officer adding candidates, and certifying early. Each refusal is a tested panic with a fixed message. Five of them were also run against the live testnet realm, and their outputs are in the repository.

**Gno parts**

- `p/electionlogic`: pure package with the phase rules, the vote hash and the count.
- `r/chapter`: realm with state in `avl.Tree`, `cur realm` access checks, events, Markdown pages for every phase, and `OfficeHolder` for other realms.
- Tests: unit tests, attack tests and filetests for each page, including a 100-voter election with recorded gas and storage.

**Honest limits**

Votes are public after reveal and tied to addresses; Chapter does not provide ballot secrecy, and vote buying and coercion remain possible. Opening votes shows a running tally, and unopened votes do not count. A voter who loses the salt cannot open their vote. Block time is approximate, so deadlines are too. The officer decides who is on the roll. The demo election uses demo wallets, not real voters. Candidate names are public and permanent on chain. Chapter is new and has not had an independent security audit, so it suits low-stakes elections first. The full list is in the README.

## Tech stack

Gno, Gno.land, gnoweb, Adena wallet, plain HTML, CSS and JavaScript (no build step, no network calls from the helper).
