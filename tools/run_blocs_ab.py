#!/usr/bin/env python3
"""ToDo #126 / AL-72 — do BLOCS make the alliance a decision, or only a bigger version of the same one?

Paired A/B, same shape as run_objective_ab.py: identical seed AND identical persona->slot assignment in
both arms, only `--blocs` differs. Pairing cancels the start-slot confound for the ARM comparison
(BALANCE §17a); the cyclic persona rotations control it for anything said about personas.

⚠ Why the metrics here are COARSE, unlike every other run in this series. Four runs in a row (#115, #117,
#123) measured per-decision rates and watched the fix shrink its own denominator until the crosstab had no
power left. The bloc question does not need per-decision rates: it asks whether alliances behave
differently in aggregate — how many form, how long they hold, how often they break, how the game ends.
Those denominators are games and pacts, and they do not collapse when the prompt changes.

Run with `--allied-victory=1`: a bloc's payoff IS the shared win, so switching it off would test the
module in the one setting where it has least to offer.
"""
import subprocess, json, os, time

SC = "/tmp/claude-1000/-home-chrbayer-wrs/5b96bf16-1e2f-4c39-88e8-f40f7157e680/scratchpad"
BASE = SC + "/" + os.environ.get("RUN_TAG", "blocs-ab")
BIN = os.environ.get("WRS_SIM_BIN", "/home/chrbayer/wrs/exports/wrs_sim_blocs")
PERSONAS = ["warlord", "merchant", "warden", "opportunist"]
PLAYERS = int(os.environ.get("PLAYERS", "4"))
# With more slots than personas one persona necessarily repeats. Build the slot list to LENGTH = PLAYERS by
# cycling the four, then rotate THAT list per seed: every slot then sees every list position exactly once
# across PLAYERS seeds, so the duplicate is spread evenly instead of sitting in one slot all run.
SLOTS = [PERSONAS[i % len(PERSONAS)] for i in range(PLAYERS)]
SEEDS = [int(x) for x in os.environ.get("SEEDS", ",".join(str(42 + i) for i in range(PLAYERS))).split(",")]
ARMS = [("blocs", "1"), ("pairs", "0")]
MAXT = int(os.environ.get("MAXT", "60"))
MAP = "small"

os.makedirs(BASE, exist_ok=True)
manifest_path = BASE + "/manifest.json"
manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else []
done = {(m["seed"], m["arm"]) for m in manifest}

for i, seed in enumerate(SEEDS):
    rot = SLOTS[i % PLAYERS:] + SLOTS[:i % PLAYERS]   # cyclic: each slot sees each list position once
    tactics = ",".join("LLM:" + p for p in rot)
    for arm, flag in ARMS:
        if (seed, arm) in done:
            print("skip s%d/%s (done)" % (seed, arm), flush=True)
            continue
        tag = "s%d-%s" % (seed, arm)
        out = "%s/%s" % (BASE, tag)
        xdg = "%s/xdg/%s" % (BASE, tag)
        os.makedirs(xdg + "/godot/app_userdata/Weltraumschlacht", exist_ok=True)
        env = dict(os.environ, XDG_DATA_HOME=xdg)
        t0 = time.time()
        print("=== %s  slots=%s ===" % (tag, rot), flush=True)
        subprocess.run([BIN, "--headless", "--", "--sim", "--players=%d" % PLAYERS,
                        "--tactics=" + tactics, "--games=1", "--map=" + MAP,
                        "--seed=%d" % seed, "--max-turns=%d" % MAXT, "--victory=dom60",
                        "--allied-victory=1", "--blocs=" + flag, "--out=" + out],
                       env=env, check=False)
        manifest.append({"seed": seed, "arm": arm, "blocs": flag == "1", "slot_persona": rot,
                         "players": PLAYERS,
                         "out": out, "xdg": xdg, "max_turns": MAXT, "map": MAP,
                         "secs": round(time.time() - t0, 1)})
        json.dump(manifest, open(manifest_path, "w"), indent=1)
        print("--- %s done in %.1f min ---" % (tag, (time.time() - t0) / 60.0), flush=True)
print("BLOCS_AB_ALL_DONE", flush=True)
