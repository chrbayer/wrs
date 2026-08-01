#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""FUT-49 §7.14 — waehlen verschiedene Personas in DERSELBEN Lage verschiedene Partner?

    WRS_SIM_BIN=exports/wrs_sim_XXX python3 tools/run_persona_divergence.py <arm-verzeichnis>

**Warum dieser Aufbau und nicht der uebliche.** Die bisherigen Laeufe rotieren die Persona ueber vier
SEEDS — damit wechseln Karte und Charakter gemeinsam, und ein Unterschied laesst sich keinem von beiden
zuschreiben. Hier bleibt der Seed FEST: dieselbe Karte, dieselben Startpositionen, dieselben Nachbarn.
Nur die Persona->Slot-Zuordnung rotiert. Viermal steht also dieselbe Position mit einem anderen
Charakter da.

Das ist die Messung, die ToDo #12 als die richtige fuer Persona-Fragen bestimmt hat — Verhalten pro
Entscheidung statt Siegrate — und die bei #108/#110 zugunsten von Zitatquoten vergessen wurde.

⚠ **Grenze:** ab der ersten abweichenden Entscheidung laufen die Partien auseinander. Belastbar
verglichen werden koennen deshalb vor allem die FRUEHEN Entscheidungen (erster Antrag, erster Pakt);
spaetere Unterschiede sind womoeglich blosse Divergenz und keine Persona-Wirkung. Die Auswertung
(`analyze_persona_divergence.py`) weist das getrennt aus.

⚠ Maschine ruhig halten — llama.cpp ist single-slot. Fortsetzbar: fertige Rotationen werden
uebersprungen.
"""
import subprocess, json, os, sys, time

SC = "/tmp/claude-1000/-home-chrbayer-wrs/5b96bf16-1e2f-4c39-88e8-f40f7157e680/scratchpad"
PROJ = "/home/chrbayer/wrs"
BIN = os.environ.get("WRS_SIM_BIN", PROJ + "/exports/wrs_sim")

PERSONAS = ["warlord", "merchant", "warden", "opportunist"]
SEED = 42                      # FEST — das ist der ganze Punkt
MAXT, MAP, VICTORY = 100, "small", "dom60"

arm = sys.argv[1] if len(sys.argv) > 1 else "persona-div"
BASE = "%s/%s" % (SC, arm)
os.makedirs(BASE, exist_ok=True)
manifest_path = BASE + "/manifest.json"
manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else []
done = {m["rotation"] for m in manifest}

for i in range(4):
    if i in done:
        print("skip rot%d (done)" % i, flush=True)
        continue
    rot = PERSONAS[i:] + PERSONAS[:i]
    tactics = ",".join("LLM:" + p for p in rot)
    tag = "rot%d" % i
    out = "%s/%s" % (BASE, tag)
    xdg = "%s/xdg/%s" % (BASE, tag)
    os.makedirs(xdg + "/godot/app_userdata/Weltraumschlacht", exist_ok=True)
    env = dict(os.environ, XDG_DATA_HOME=xdg)
    t0 = time.time()
    print("=== %s  seed=%d (FEST)  slots=%s ===" % (tag, SEED, rot), flush=True)
    subprocess.run([BIN, "--headless", "--", "--sim", "--players=4", "--tactics=" + tactics,
                    "--games=1", "--map=" + MAP, "--seed=%d" % SEED, "--max-turns=%d" % MAXT,
                    "--victory=" + VICTORY, "--allied-victory=1", "--out=" + out],
                   cwd=PROJ, env=env, check=False)
    manifest.append({"tag": tag, "rotation": i, "seed": SEED, "slot_persona": rot, "out": out,
                     "xdg": xdg, "max_turns": MAXT, "map": MAP, "victory": VICTORY,
                     "secs": round(time.time() - t0, 1)})
    json.dump(manifest, open(manifest_path, "w"), indent=1)
    print("--- %s done in %.1f min ---" % (tag, (time.time() - t0) / 60.0), flush=True)
print("PERSONA_DIVERGENCE_ALL_DONE", flush=True)
