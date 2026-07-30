#!/usr/bin/env python3
"""ToDo #45 — wirkt der Fix? Bilden sich jetzt mehr/andere Bündnisse?

Der Vorher-Arm ist bereits gefahren und archiviert: die vier dom60-Spiele in
docs/sim-runs/objective-ab-conquest-dom60. Dieses Skript fährt dieselben vier Aufstellungen
(gleiche Seeds, gleiche Persona->Slot-Rotationen, gleiche Rundengrenze, gleiche Karte) noch einmal
mit dem gefixten Stand.

Sauber vergleichbar, weil zwischen dem Vorher-Lauf (b7e8e76) und jetzt genau EINE verhaltensrelevante
Änderung liegt: der #45-Fix in diplomacy_id_sets(). Der Ein-Aufruf-Arm aus #17 ist per Default aus und
sein Zwei-Stufen-Prompt wurde byte-identisch verifiziert; alles Übrige sind Tests und Dokumente.

Anders als der Vorher-Lauf nutzt dieser das exportierte BINARY statt des Quellmodus — die
4.7.1-Templates sind installiert, und das Binary entkoppelt den Lauf von live editierten .gd
(SIM-07). Der Code darin ist derselbe Commit.

⚠ Die Maschine muss dabei ruhig bleiben: llama.cpp läuft single-slot.
"""
import subprocess, json, os, time

SC = "/tmp/claude-1000/-home-chrbayer-wrs/5b96bf16-1e2f-4c39-88e8-f40f7157e680/scratchpad"
PROJ = "/home/chrbayer/wrs"
BIN = PROJ + "/exports/wrs_sim"
BASE = SC + "/alli-ab"
PERSONAS = ["warlord", "merchant", "warden", "opportunist"]
SEEDS = [42, 43, 44, 45]
MAXT, MAP, VICTORY = 40, "small", "dom60"   # exakt die Vorher-Aufstellung

os.makedirs(BASE, exist_ok=True)
manifest_path = BASE + "/manifest.json"
manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else []
done = {m["seed"] for m in manifest}

for i, seed in enumerate(SEEDS):
    if seed in done:
        print("skip s%d (done)" % seed, flush=True)
        continue
    rot = PERSONAS[i:] + PERSONAS[:i]
    tactics = ",".join("LLM:" + p for p in rot)
    tag = "s%d-fixed" % seed
    out = "%s/%s" % (BASE, tag)
    xdg = "%s/xdg/%s" % (BASE, tag)
    os.makedirs(xdg + "/godot/app_userdata/Weltraumschlacht", exist_ok=True)
    env = dict(os.environ, XDG_DATA_HOME=xdg)
    t0 = time.time()
    print("=== %s  slots=%s ===" % (tag, rot), flush=True)
    subprocess.run([BIN, "--headless", "--", "--sim", "--players=4", "--tactics=" + tactics,
                    "--games=1", "--map=" + MAP, "--seed=%d" % seed, "--max-turns=%d" % MAXT,
                    "--victory=" + VICTORY, "--out=" + out],
                   cwd=PROJ, env=env, check=False)
    manifest.append({"tag": tag, "seed": seed, "arm": "fixed", "slot_persona": rot, "out": out,
                     "xdg": xdg, "max_turns": MAXT, "map": MAP, "victory": VICTORY,
                     "secs": round(time.time() - t0, 1)})
    json.dump(manifest, open(manifest_path, "w"), indent=1)
    print("--- %s done in %.1f min ---" % (tag, (time.time() - t0) / 60.0), flush=True)
print("ALLIANCE_EFFECT_AB_ALL_DONE", flush=True)
