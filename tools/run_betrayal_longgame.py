#!/usr/bin/env python3
"""Verrat messbar machen — die an #45 gehängte Hälfte von #15, und die Voraussetzung für #13.

**Warum dieser Aufbau.** Über die bisherigen Läufe (40 Runden, kein gemeinsamer Sieg) kamen je Arm nur
6-10 `terminate`-Aktionen zusammen — unter ~30 Ereignissen trägt keine Persona-Aufschlüsselung. Zwei
Gründe, beide hier adressiert:

1. **Rundengrenze 40 war zu kurz.** Bündnisse stehen im Schnitt ab Runde 5,5, aber die Endspiel-Lage,
   in der ein Verrat sich auszahlt, trat in keinem einzigen Spiel ein — alle acht liefen in die Grenze
   (`winner = -1`). Hier: `--max-turns=100`.
2. **Ohne gemeinsamen Sieg gibt es die Entscheidung nicht.** LM-45/AL-69 beschreiben Verrat als die
   persona-getriebene Wahl zwischen Alleinsieg und geteiltem Sieg ("solo > shared > Patt"). Mit
   `allied_victory` AUS existiert kein geteilter Sieg, den man in einen Alleinsieg verwandeln könnte —
   die Wahl kann gar nicht auftreten. Hier: `--allied-victory=1`.

Dieselben vier Seeds und Persona->Slot-Rotationen wie die Vorläufer, damit die Startposition über die
vier Rotationen kontrolliert ist (BALANCE §17a) und sich die Zahlen einordnen lassen. Kein A/B: dies ist
ein **Ereignis-Sammellauf**, der zuerst die Frage beantwortet, ob genug passiert, um überhaupt etwas
aufzuschlüsseln.

⚠ Deutlich teurer als die Vorläufer (bis 100 statt 40 Runden). Der Lauf ist über `manifest.json`
fortsetzbar: nach einem Abbruch einfach erneut starten, fertige Seeds werden übersprungen.
⚠ Maschine ruhig halten — llama.cpp ist single-slot.

Das Arm-Verzeichnis ist das erste Argument (Default "betrayal"), damit derselbe Aufbau fuer mehrere
Arme gefahren werden kann — genutzt fuer den Vergleich vor/nach der `affirm`-Option (#95).
"""
import subprocess, json, os, sys, time

SC = "/tmp/claude-1000/-home-chrbayer-wrs/5b96bf16-1e2f-4c39-88e8-f40f7157e680/scratchpad"
PROJ = "/home/chrbayer/wrs"
# Binary ueber WRS_SIM_BIN festnagelbar — eine Abnahme muss den Stand messen, fuer den sie gedacht ist,
# nicht den, zu dem der Baum inzwischen geworden ist (SIM-07 andersherum gelesen).
BIN = os.environ.get("WRS_SIM_BIN", PROJ + "/exports/wrs_sim")
BASE = SC + "/" + (sys.argv[1] if len(sys.argv) > 1 else "betrayal")   # Arm-Verzeichnis
PERSONAS = ["warlord", "merchant", "warden", "opportunist"]
SEEDS = [42, 43, 44, 45]
MAXT, MAP, VICTORY = 100, "small", "dom60"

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
    tag = "s%d-long" % seed
    out = "%s/%s" % (BASE, tag)
    xdg = "%s/xdg/%s" % (BASE, tag)
    os.makedirs(xdg + "/godot/app_userdata/Weltraumschlacht", exist_ok=True)
    env = dict(os.environ, XDG_DATA_HOME=xdg)
    t0 = time.time()
    print("=== %s  slots=%s  max_turns=%d  allied_victory=on ===" % (tag, rot, MAXT), flush=True)
    subprocess.run([BIN, "--headless", "--", "--sim", "--players=4", "--tactics=" + tactics,
                    "--games=1", "--map=" + MAP, "--seed=%d" % seed, "--max-turns=%d" % MAXT,
                    "--victory=" + VICTORY, "--allied-victory=1", "--out=" + out],
                   cwd=PROJ, env=env, check=False)
    manifest.append({"tag": tag, "seed": seed, "arm": "long-allied", "slot_persona": rot, "out": out,
                     "xdg": xdg, "max_turns": MAXT, "map": MAP, "victory": VICTORY,
                     "allied_victory": True, "secs": round(time.time() - t0, 1)})
    json.dump(manifest, open(manifest_path, "w"), indent=1)
    print("--- %s done in %.1f min ---" % (tag, (time.time() - t0) / 60.0), flush=True)
print("BETRAYAL_LONGGAME_ALL_DONE", flush=True)
