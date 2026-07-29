#!/usr/bin/env python3
"""ToDo #17 arm B — verdient Stage 1 seine Extra-Latenz?

Arm A ist bereits gefahren: die vier dom60-Spiele des #15-Laufs (`tools/run_objective_ab.py`), also
dieselben Seeds, dieselben Persona->Slot-Rotationen, derselbe Prompt. Dieses Skript fährt genau diese
vier Aufstellungen noch einmal mit `--llm-single-call`: Doktrin und Orders in EINEM grammatik-
beschraenkten Aufruf statt in zwei.

Verglichen wird (tools/analyze_single_call_ab.py):
  Latenz     — was faellt weg, wenn der zweite Aufruf entfaellt
  Legalitaet — Ausschussquote proposed/dropped (macht das die Grammatik oder die Doktrin?)
  Persona    — bleibt die Differenzierung ohne den heissen 0.7-Durchgang erhalten?
  Verhalten  — posture-Mix, Angriffe/Zug, Diplomatie-Volumen

WICHTIG: der Zwei-Stufen-Prompt ist im Arbeitsbaum byte-identisch zu HEAD geprueft, sonst waere Arm A
nicht vergleichbar. Ausserdem muss der Lauf ALLEIN auf der GPU liegen — der llama.cpp-Server ist
single-slot, jede Nebenlast verfaelscht die Latenzmessung (siehe reference_llm_single_slot).
"""
import subprocess, json, os, time

SC = "/tmp/claude-1000/-home-chrbayer-wrs/5b96bf16-1e2f-4c39-88e8-f40f7157e680/scratchpad"
RT = SC + "/rt17"          # eigene Quellkopie MIT dem Ein-Aufruf-Code
BASE = SC + "/single-ab"
PERSONAS = ["warlord", "merchant", "warden", "opportunist"]
SEEDS = [42, 43, 44, 45]
MAXT, MAP, VICTORY = 40, "small", "dom60"   # exakt die Arm-A-Aufstellung

os.makedirs(BASE, exist_ok=True)
manifest_path = BASE + "/manifest.json"
manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else []
done = {m["seed"] for m in manifest}

for i, seed in enumerate(SEEDS):
    if seed in done:
        print("skip s%d (done)" % seed, flush=True)
        continue
    rot = PERSONAS[i:] + PERSONAS[:i]        # dieselbe zyklische Rotation wie in run_objective_ab.py
    tactics = ",".join("LLM:" + p for p in rot)
    tag = "s%d-single" % seed
    out = "%s/%s" % (BASE, tag)
    xdg = "%s/xdg/%s" % (BASE, tag)
    os.makedirs(xdg + "/godot/app_userdata/Weltraumschlacht", exist_ok=True)
    env = dict(os.environ, XDG_DATA_HOME=xdg)
    t0 = time.time()
    print("=== %s  slots=%s ===" % (tag, rot), flush=True)
    subprocess.run(["godot", "--headless", "--path", RT, "res://scenes/simulation.tscn", "--",
                    "--sim", "--players=4", "--tactics=" + tactics, "--games=1",
                    "--map=" + MAP, "--seed=%d" % seed, "--max-turns=%d" % MAXT,
                    "--victory=" + VICTORY, "--llm-single-call", "--out=" + out],
                   cwd=RT, env=env, check=False)
    manifest.append({"seed": seed, "arm": "single", "slot_persona": rot, "out": out,
                     "xdg": xdg, "max_turns": MAXT, "map": MAP, "victory": VICTORY,
                     "secs": round(time.time() - t0, 1)})
    json.dump(manifest, open(manifest_path, "w"), indent=1)
    print("--- %s done in %.1f min ---" % (tag, (time.time() - t0) / 60.0), flush=True)
print("SINGLE_CALL_AB_ALL_DONE", flush=True)
