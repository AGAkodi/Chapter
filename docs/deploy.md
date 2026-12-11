# Deploying Chapter to Onyx

Network (checked 2026-12-07 on https://docs.gno.land/resources/gnoland-networks/): Onyx / Test17, chain ID `onyx-1`, RPC `https://rpc.onyx.testnets.gno.land:443`. Gas price 1 ugnot per 1000 gas and a 100 GNOT deposit cap per transaction (queried with `gnokey query auth/gasprice` and `params/vm:p:default_deposit`).

Run these in WSL (`wsl -d Ubuntu`) from the repo folder, `/mnt/c/Users/akodi/desktop/workspace/Chapter`. gnokey asks for your key's password. The scripts never read it.

`-simulate only` refuses an account that has never received funds ("unknown address"), so fund the key first.

## What it costs

Measured on gnodev with the same code and the same gas price:

| Step | Gas used | Storage deposit |
|---|---|---|
| `p/electionlogic` | 18.3M (fee about 0.02 GNOT) | 39,031 bytes, about 3.9 GNOT |
| `r/chapter` | 63.7M (fee about 0.07 GNOT) | 57,880 bytes, about 5.8 GNOT |
| Demo election, 12 demo wallets | about 10M to 12.5M per call | about 6 GNOT in total, plus 2 GNOT sent to each demo voter |

Plan for about 10 GNOT for the deploy and 40 GNOT for the demo election.

## 1. Fund the key

Get test GNOT for your key at https://faucet.gno.land (the Faucet Hub linked from the docs). Check the balance:

```sh
gnokey query bank/balances/<your-address> -remote https://rpc.onyx.testnets.gno.land:443
```

## 2. Simulate, then deploy the pure package

```sh
scripts/redeploy.sh <your-key> <your-address>
```

This simulates `p/electionlogic` only. If `GAS USED` is above 25,000,000, set `GAS_WANTED_P` to the suggested figure and `GAS_FEE_P` to the printed fee plus 1 ugnot. Then deploy it:

```sh
STEP=p MODE=deploy scripts/redeploy.sh <your-key> <your-address>
```

If it fails with a CLA error, sign at `gno.land/r/sys/cla` and retry.

## 3. Simulate, then deploy the realm

The realm imports the pure package, so it can be simulated only once step 2 is on the chain. Wait about 10 seconds, then:

```sh
STEP=r scripts/redeploy.sh <your-key> <your-address>
STEP=r MODE=deploy scripts/redeploy.sh <your-key> <your-address>
```

A changed realm cannot replace the one already on chain. Deploy it at a new path with `REALM_SUFFIX`, for example `REALM_SUFFIX=/v2 STEP=r MODE=deploy scripts/redeploy.sh <your-key> <your-address>`, which deploys `gno.land/r/<your-address>/chapter/v2`. Simulate first with the same command without `MODE=deploy`.

The default is 70,000,000 gas wanted and 70000ugnot. Raise them with `GAS_WANTED_R` and `GAS_FEE_R` if the simulation says so. If the realm is refused, look up its exact path on https://gpas.latest.testnets.gno.land.

## 4. Check

```sh
gnokey query vm/qrender -data "gno.land/r/<your-address>/chapter:" -remote https://rpc.onyx.testnets.gno.land:443
```

## 5. Seed the demo election

```sh
NS=<your-address> scripts/seed-testnet.sh keys
```

This makes 13 throwaway demo keys in `~/.chapter-keys-onyx` (outside the repo) and prints the demo officer's address and a `gnokey maketx send` command. Run that command with your key to send the officer 40 GNOT. Then:

```sh
NS=<your-address> scripts/seed-testnet.sh run
```

It funds the 12 demo voters from the officer, runs a full election (about 20 minutes), runs the attack demonstrations, and saves every output in `demo-output/onyx/` for the video.

## 6. Mainnet (gnoland-1)

The hackathon rules changed on 11 Dec 2026: a build must be live on Gno.land mainnet to be judged. Mainnet is chain ID `gnoland-1`, RPC `https://rpc.gno.land:443`. On 11 Dec the gas price was 1 ugnot per 1000 gas (`gnokey query auth/gasprice`) and storage cost 100 ugnot per byte (`params/vm:p:storage_price`). The libraries Chapter imports (`p/nt/avl/v0`, `p/nt/seqid/v0`, `p/nt/ufmt/v0`, `p/nt/markdown/sanitize/v0`) are on mainnet.

Deploy from the same key as on testnet, because that is the address the organisers fund. Mainnet has nothing at Chapter's paths yet, so deploy the plain `chapter` path, with no `REALM_SUFFIX`. Expect about 9.7 GNOT of storage deposit for both packages and about 0.1 GNOT of gas; a demo election needs a few GNOT more. Check the balance first:

```sh
gnokey query bank/balances/<your-address> -remote https://rpc.gno.land:443
```

Then simulate and deploy each package, the pure package first:

```sh
export CHAINID=gnoland-1 REMOTE=https://rpc.gno.land:443
STEP=p scripts/redeploy.sh <your-key> <your-address>
STEP=p MODE=deploy scripts/redeploy.sh <your-key> <your-address>
STEP=r scripts/redeploy.sh <your-key> <your-address>
STEP=r MODE=deploy scripts/redeploy.sh <your-key> <your-address>
```

The page is then at `https://gno.land/r/<your-address>/chapter`. The vote link on each election page names its chain ID and realm (`net=` and `r=`), and the helper accepts only the networks and realms listed in `NETWORKS` in `web/chapter.js`, so one hosted helper serves testnet and mainnet.
