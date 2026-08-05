#!/usr/bin/env python3
"""ToDo #143 — does the heuristic AI's alliance behaviour change the GAME?

Paired A/B on `--heuristic-diplomacy`, everything else identical: same seeds, same tactic->slot
assignment, four cyclic rotations so no persona is tied to a start position (BALANCE §17a — a fixed
tactic order produced +-6pp of pure artefact in earlier work, at p<0.05).

⚠ Why this can be a REAL series where the LLM ones could not: no inference server is involved, so a game
costs seconds instead of an hour. 160 games per arm is affordable, and win rates — useless at n=5 — become
worth reading. That is the whole reason the flag exists.

RUSH is in the roster deliberately: _can_use_diplomacy excludes it, so it is an internal control. If the
diplomacy arm moves RUSH's win rate too, something other than alliances is moving.
"""
import subprocess, json, os, sys, time

SC = "/tmp/claude-1000/-home-chrbayer-wrs/5b96bf16-1e2f-4c39-88e8-f40f7157e680/scratchpad"
BASE = SC + "/" + os.environ.get("RUN_TAG", "hdip-ab")
BIN = os.environ.get("WRS_SIM_BIN", "/home/chrbayer/wrs/exports/wrs_sim_hdip")
TACTICS = ["BALANCED", "FORTRESS", "ECONOMY", "RUSH"]
GAMES = int(os.environ.get("GAMES", "40"))          # per rotation per arm -> 160 per arm
MAXT = int(os.environ.get("MAXT", "80"))
MAP = os.environ.get("MAP", "small")

os.makedirs(BASE, exist_ok=True)
manifest_path = BASE + "/manifest.json"
manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else []
done = {(m["rot"], m["arm"]) for m in manifest}

for rot in range(4):
    order = TACTICS[rot:] + TACTICS[:rot]
    for arm, flag in [("diplo", "1"), ("none", "0")]:
        if (rot, arm) in done:
            print("skip rot%d/%s (done)" % (rot, arm), flush=True)
            continue
        tag = "rot%d-%s" % (rot, arm)
        out = "%s/%s" % (BASE, tag)
        os.makedirs(out, exist_ok=True)
        t0 = time.time()
        print("=== %s  slots=%s ===" % (tag, order), flush=True)
        r = subprocess.run([BIN, "--headless", "--", "--sim", "--players=4",
                            "--tactics=" + ",".join(order), "--games=%d" % GAMES,
                            "--map=" + MAP, "--seed=%d" % (1000 + rot * 100),
                            "--max-turns=%d" % MAXT, "--victory=dom60", "--allied-victory=1",
                            "--heuristic-diplomacy=" + flag, "--out=" + out],
                           capture_output=True, text=True)
        if not os.path.exists(out + "/summary.json"):
            sys.exit("ABORT: %s produced no summary\n%s" % (tag, r.stdout[-2000:]))
        manifest.append({"rot": rot, "arm": arm, "slots": order, "out": out, "games": GAMES,
                         "secs": round(time.time() - t0, 1)})
        json.dump(manifest, open(manifest_path, "w"), indent=1)
        print("--- %s done in %.1f min ---" % (tag, (time.time() - t0) / 60.0), flush=True)
print("HDIP_AB_ALL_DONE", flush=True)
