#!/usr/bin/env python3
"""Persona map-dependence check (run A): identical to the archived seed-42 run but a DIFFERENT map
(seed 7), SAME pre-diplomacy binary (wrs_sim_perm). 24 permutations, dom75, cap 120, small map.
Route to LLM instance :8001 (set WRS_LLM_ENDPOINT). Isolate the eval log via XDG_DATA_HOME."""
import subprocess, json, os, itertools

BASE = "/home/chrbayer/wrs/sim-scratch/persona-seed7"
BIN = "/home/chrbayer/wrs/exports/wrs_sim_perm"
PROJ = "/home/chrbayer/wrs"
XDG = os.environ.get("XDG_DATA_HOME", "")
EVAL = os.path.join(XDG, "godot/app_userdata/Weltraumschlacht/llm_eval.jsonl") if XDG else ""
SEED, MAP, MAXT = 7, "small", 120

personas = ["warlord", "merchant", "warden", "opportunist"]
perms = list(itertools.permutations(personas))  # 24
os.makedirs(BASE, exist_ok=True)


def lc(p):
    return sum(1 for _ in open(p)) if p and os.path.exists(p) else 0


manifest = []
for i, perm in enumerate(perms):
    tactics = ",".join("LLM:" + p for p in perm)
    out = f"{BASE}/perm{i:02d}"
    start = lc(EVAL)
    print(f"=== perm {i+1}/24: slots={list(perm)} ===", flush=True)
    subprocess.run([BIN, "--headless", "--", "--sim", "--players=4",
        f"--tactics={tactics}", "--games=1", f"--map={MAP}", f"--seed={SEED}",
        f"--max-turns={MAXT}", "--victory=dom75", f"--out={out}"], cwd=PROJ, check=False)
    manifest.append({"perm": i, "slot_persona": list(perm), "out": out,
                     "eval_start": start, "eval_end": lc(EVAL)})
    json.dump(manifest, open(f"{BASE}/manifest.json", "w"), indent=2)
    print(f"--- perm {i+1}/24 done ---", flush=True)
print("PERSONA_SEED7_ALL_DONE", flush=True)
