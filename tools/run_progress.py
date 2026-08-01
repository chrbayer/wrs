#!/usr/bin/env python3
"""Fortschritt eines laufenden LLM-Simulationslaufs, ohne ihn zu stören.

    python3 tools/run_progress.py <lauf-verzeichnis> [anzahl-spiele]

Beispiel:
    python3 tools/run_progress.py /tmp/claude-1000/.../scratchpad/s2voll

Liest nur Dateien — kein GPU-Zugriff, keine Godot-Instanz, beliebig oft aufrufbar. Das ist wichtig:
llama.cpp läuft single-slot, und alles, was nebenher Rechenzeit zieht, verfälscht die Latenzmessung
(siehe reference_llm_single_slot).

Die Gesamt-ETA setzt voraus, wie viele Spiele der Lauf umfasst — Standard 4 (die vier zyklischen
Persona-Rotationen, mit denen hier gemessen wird). Andere Laufgroesse als zweites Argument uebergeben.

Erkennt ein fertiges Spiel daran, dass `games.jsonl` NICHT leer ist — die Datei wird beim Start angelegt
und erst am Spielende beschrieben, ihre bloße Existenz sagt also nichts.
"""
import json, os, sys, glob, datetime

if len(sys.argv) < 2:
    sys.exit(__doc__)
base = sys.argv[1].rstrip("/")
total_games = int(sys.argv[2]) if len(sys.argv) > 2 else 4
if not os.path.isdir(base):
    sys.exit("kein Verzeichnis: %s" % base)

now = datetime.datetime.now()
tags = sorted(os.path.basename(os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(p)))))
              for p in glob.glob(base + "/xdg/*/godot/app_userdata/Weltraumschlacht/llm_eval.jsonl"))
if not tags:
    sys.exit("noch keine Daten in %s" % base)

done_total = 0
done_mins = []      # Laufzeiten fertiger Spiele, fuer den Schnitt
cur_eta = None      # Restzeit des laufenden Spiels
for tag in tags:
    ev = "%s/xdg/%s/godot/app_userdata/Weltraumschlacht/llm_eval.jsonl" % (base, tag)
    rows = []
    for line in open(ev):
        line = line.strip()
        if line:
            try:
                rows.append(json.loads(line))
            except Exception:
                pass
    if not rows:
        continue
    rows.sort(key=lambda d: d["ts"])
    turn = max(r["turn"] for r in rows)
    start = datetime.datetime.fromisoformat(rows[0]["ts"])
    last = datetime.datetime.fromisoformat(rows[-1]["ts"])
    idle = (now - last).total_seconds()
    gj = "%s/%s/games.jsonl" % (base, tag)
    finished = os.path.exists(gj) and os.path.getsize(gj) > 0
    # Bei einem FERTIGEN Spiel ist die Laufzeit start->letzte Entscheidung. `now` zu nehmen liess die
    # Zahl nach dem Ende weiterwachsen, sodass ein vor Stunden beendetes Spiel immer laenger aussah.
    mins = max(0.1, ((last if finished else now) - start).total_seconds() / 60.0)
    # ⚠ Eine Systemsuspendierung sieht wie ein extrem langsamer Lauf aus: die Wanduhr laeuft weiter,
    # das Spiel nicht. Gemessen wurde eine Luecke von 12646 s (Maschine schlief 3,5 h), was die Restzeit
    # auf 12 Stunden schaetzen liess — beinahe der Abbruch eines gesunden Laufs. Deshalb wird die Rate
    # aus dem MEDIAN der Abstaende zwischen Entscheidungen gebildet, den ein einzelner Ausreisser nicht
    # bewegt, und lange Luecken werden ausgewiesen statt eingerechnet.
    deltas = []
    for a, b in zip(rows, rows[1:]):
        d = (datetime.datetime.fromisoformat(b["ts"])
             - datetime.datetime.fromisoformat(a["ts"])).total_seconds()
        if d >= 0:
            deltas.append(d)
    stalled = sum(d for d in deltas if d > 600)
    if deltas:
        deltas_sorted = sorted(deltas)
        med = deltas_sorted[len(deltas_sorted) // 2]
        active_mins = (med * len(deltas)) / 60.0
        if stalled > 600:
            print("  %-12s ⚠ %.0f min Stillstand (Suspend?) — Rate aus dem Median gerechnet"
                  % ("", stalled / 60.0))
            mins = max(0.1, active_mins)

    # Noch lebende LLM-Spieler: wer in der letzten VOLLSTAENDIGEN Runde entschieden hat. Die hoechste
    # Runde laeuft gerade und ist unvollstaendig — dort zu zaehlen meldet zu wenige Spieler.
    ref = turn - 1 if any(r["turn"] == turn - 1 for r in rows) else turn
    alive = len({r["player"] for r in rows if r["turn"] == ref})

    if finished:
        done_total += 1
        done_mins.append(mins)
        print("  %-12s FERTIG   Runde %3d, %4d Entscheidungen, %.0f min, am Ende %d Spieler" % (
            tag, turn, len(rows), mins, alive))
    else:
        eta = (100 - turn) / (turn / mins) if turn > 0 else 0
        cur_eta = eta
        warn = "   ⚠ seit %.0f min keine Entscheidung" % (idle / 60.0) if idle > 600 else ""
        print("  %-12s läuft    Runde %3d/100, %4d Entsch., %.0f min, noch ~%.0f min, %d Spieler aktiv%s" % (
            tag, turn, len(rows), mins, eta, alive, warn))

log = None
for cand in glob.glob(os.path.dirname(base) + "/*.log"):
    if os.path.basename(base) in open(cand).read(2000):
        log = cand
        break

# Gesamt-ETA: Restzeit des laufenden Spiels plus Schnitt der fertigen fuer jedes noch nicht begonnene.
# Der Schnitt ist der ehrlichste Schaetzer, den wir haben — die Spiellaengen schwanken hier stark
# (15 bis 147 min gemessen), die Zahl ist also grob und wird als solche ausgewiesen.
started = len(tags)
remaining_unstarted = max(0, total_games - started)
avg = (sum(done_mins) / len(done_mins)) if done_mins else (cur_eta or 0)
total_eta = (cur_eta or 0) + remaining_unstarted * avg
print("\n  %d von %d Spielen fertig%s" % (done_total, total_games, (", Log: " + log) if log else ""))
if done_total >= total_games:
    print("  Lauf abgeschlossen.")
elif total_eta > 0:
    fertig = now + datetime.timedelta(minutes=total_eta)
    print("  Gesamt noch ~%.0f min (~%.1f h), fertig gegen %s%s" % (
        total_eta, total_eta / 60.0, fertig.strftime("%H:%M"),
        "" if done_mins else "  — grob, noch kein Spiel als Referenz"))
