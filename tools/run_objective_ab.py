#!/usr/bin/env python3
"""ToDo #15 — does the real OBJECTIVE line (AL-70) differentiate persona betrayal and target choice?

Paired A/B: identical seed AND identical persona->slot assignment in both arms, only --victory differs
(conquest = must eliminate everyone  vs  dom60 = win on production share without eliminating anyone).
Pairing cancels the start-slot confound for the ARM comparison (BALANCE §17a); the 4 cyclic persona
rotations control it for the PERSONA comparison.

Metrics are per-decision (llm_eval.jsonl), not win rate — seed-7 analysis showed win rate is too noisy
at feasible n because start position dominates.
"""
import subprocess, json, os, sys, time

SC = "/tmp/claude-1000/-home-chrbayer-wrs/5b96bf16-1e2f-4c39-88e8-f40f7157e680/scratchpad"
RT = SC + "/rt"
BASE = SC + "/obj-ab"
PERSONAS = ["warlord", "merchant", "warden", "opportunist"]
SEEDS = [42, 43, 44, 45]
ARMS = ["conquest", "dom60"]
MAXT = int(os.environ.get("MAXT", "40"))
MAP = "small"

os.makedirs(BASE, exist_ok=True)
manifest_path = BASE + "/manifest.json"
manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else []
done = {(m["seed"], m["arm"]) for m in manifest}

for i, seed in enumerate(SEEDS):
    rot = PERSONAS[i:] + PERSONAS[:i]          # cyclic rotation: each persona once per slot over the 4 seeds
    tactics = ",".join("LLM:" + p for p in rot)
    for arm in ARMS:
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
        subprocess.run(["godot", "--headless", "--path", RT, "res://scenes/simulation.tscn", "--",
                        "--sim", "--players=4", "--tactics=" + tactics, "--games=1",
                        "--map=" + MAP, "--seed=%d" % seed, "--max-turns=%d" % MAXT,
                        "--victory=" + arm, "--out=" + out],
                       cwd=RT, env=env, check=False)
        manifest.append({"seed": seed, "arm": arm, "slot_persona": rot, "out": out,
                         "xdg": xdg, "max_turns": MAXT, "map": MAP,
                         "secs": round(time.time() - t0, 1)})
        json.dump(manifest, open(manifest_path, "w"), indent=1)
        print("--- %s done in %.1f min ---" % (tag, (time.time() - t0) / 60.0), flush=True)
print("OBJECTIVE_AB_ALL_DONE", flush=True)
