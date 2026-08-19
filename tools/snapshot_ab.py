#!/usr/bin/env python3
"""Schnappschuss-Durchgang je Modell (ToDo #182, Schicht B).

Jedes Modell bekommt DIESELBEN eingefrorenen Bretter vorgelegt und entscheidet EINE Runde darauf.
Die drei anderen Spieler bleiben Heuristik: nur der gemessene Slot unterscheidet sich, alles andere
ist Kontrolle.

⚠ SLOT-ROTIERT, und das ist keine Kür. Eine feste Persona→Slot-Belegung erzeugt nachweislich
Scheineffekte von mehreren Prozentpunkten (BALANCE §17a), weil die Startlage des Slots mitgemessen
wird. Darum sitzt jede Persona per lateinischem Quadrat gleich oft in jedem Slot.

⚠ WAS GEMESSEN WIRD, und warum nicht das Naheliegende:
  Die Materialbilanz nach einer Runde ist verlockend, aber kurzsichtig — ein Zug, der eine Runde
  lang verliert, kann richtig sein. Sie wird darum berichtet, aber NICHT als Qualitätsmaß verkauft.
  Das eigentliche Maß ist die GÜLTIGKEIT der Befehle auf genau diesem Brett: sie hängt nicht am
  Horizont, ist am Brett gepaart und trifft genau das, was ein entartetes Modell falsch macht
  (ein System greift sich selbst an, eine Flotte startet aus fremdem Besitz).

⚠ Der Parser füllt Vorgaben auf. Was hier gezählt wird, ist also, was NACH dem Parser noch übrig
  ist — nicht der Rohtext des Modells. Für den Rohtext ist `decision_ab.py` zuständig.

Aufruf:
    tools/snapshot_ab.py run     --label=llama33 [--boards=DIR] [--out=DIR]
    tools/snapshot_ab.py analyze --label=llama33 [--out=DIR]
"""

import argparse
import json
import os
import subprocess
import sys
import time

PERSONAS = ["warlord", "merchant", "warden", "opportunist"]
BOARDS_DIR = "docs/sim-runs/snapshot-ab/boards"
OUT_DIR = "docs/sim-runs/snapshot-ab"
LLM_TACTIC = 7  # Player.AiTactic.LLM
EVAL_LOG = os.path.expanduser(
    "~/.local/share/godot/app_userdata/Weltraumschlacht/llm_eval.jsonl")


def board_files(boards_dir):
    return sorted(
        os.path.join(boards_dir, f)
        for f in os.listdir(boards_dir)
        if f.startswith("snap_") and f.endswith(".json")
    )


def live_slots(state):
    """Slots, die überhaupt entscheiden können. Ein eliminierter Spieler wird übersprungen —
    ihn zu messen hieße, allen Modellen dieselbe leere Runde als Erfolg gutzuschreiben."""
    out = []
    for i, p in enumerate(state["players"]):
        if p.get("is_eliminated"):
            continue
        if any(int(s.get("owner_id", -1)) == i for s in state["systems"]):
            out.append(i)
    return out


def validate_orders(state, pid, orders):
    """Die Prüfungen spiegeln `GameSession.apply_decisions` — ohne die Engine anzufassen.

    ⚠ Zwei verschiedene Sorten Fehler, und sie dürfen nicht in eine Zahl fallen:
      VERWORFEN  wird der Befehl von der Engine still übersprungen (Quelle nicht in Besitz, leer).
      UNSINNIG   kommt er durch und richtet Unfug an (Ziel = Quelle, Ziel unbekannt → Flug auf (0,0)).
    Nur die zweite Sorte kostet den Spieler wirklich etwas, die erste ist ein Leerzug.
    """
    owned = {int(s["system_id"]): s for s in state["systems"] if int(s.get("owner_id", -1)) == pid}
    all_ids = {int(s["system_id"]) for s in state["systems"]}
    station_ids = {int(st["station_id"]) for st in state.get("stations", [])}
    tally = {k: 0 for k in ("total", "ok", "source_not_owned", "empty", "self_target",
                            "unknown_target", "overask")}
    for o in orders.get("fleet_orders", []):
        tally["total"] += 1
        src = int(o.get("source_id", -1))
        tgt = int(o.get("target_id", -1))
        f = int(o.get("fighters", 0))
        b = int(o.get("bombers", 0))
        if src not in owned:
            tally["source_not_owned"] += 1
            continue
        have_f = int(owned[src].get("fighter_count", 0))
        have_b = int(owned[src].get("bomber_count", 0))
        if min(f, have_f) + min(b, have_b) <= 0:
            tally["empty"] += 1
            continue
        if f > have_f or b > have_b:
            tally["overask"] += 1
        if tgt == src:
            tally["self_target"] += 1
            continue
        # Stationen tragen einen Versatz; alles andere muss ein bekanntes System sein.
        if tgt not in all_ids and tgt not in station_ids and tgt < 1000:
            tally["unknown_target"] += 1
            continue
        tally["ok"] += 1
    return tally


def run(args):
    boards = board_files(args.boards)
    if not boards:
        sys.exit("keine Bretter in %s" % args.boards)
    os.makedirs(args.out, exist_ok=True)
    result_path = os.path.join(args.out, "snapshot-%s.jsonl" % args.label)

    done = set()
    if os.path.exists(result_path):  # fortsetzbar: ein abgebrochener Lauf kostet nur den Rest
        for line in open(result_path):
            r = json.loads(line)
            done.add((r["board"], r["slot"]))

    todo = []
    for bi, path in enumerate(boards):
        state = json.load(open(path))["state"]
        for slot in live_slots(state):
            if (os.path.basename(path), slot) not in done:
                # Lateinisches Quadrat: Persona hängt an (Slot + Brettindex), nie fest am Slot.
                todo.append((path, slot, PERSONAS[(slot + bi) % len(PERSONAS)]))

    print("%d Läufe offen (%d Bretter)" % (len(todo), len(boards)), flush=True)
    tmp_snap = os.path.join(args.tmp, "snap_ab.json")
    tmp_orders = os.path.join(args.tmp, "orders_ab.json")

    with open(result_path, "a") as out:
        for n, (path, slot, persona) in enumerate(todo, 1):
            envelope = json.load(open(path))
            state = envelope["state"]
            state["players"][slot]["ai_tactic"] = LLM_TACTIC
            state["players"][slot]["llm_persona"] = persona
            json.dump(envelope, open(tmp_snap, "w"))
            if os.path.exists(tmp_orders):
                os.remove(tmp_orders)

            t0 = time.time()
            proc = subprocess.run(
                ["godot", "--headless", "scenes/simulation.tscn", "--", "--sim", "--games=1",
                 "--seed=1000", "--replay-snapshot=" + tmp_snap, "--dump-orders=" + tmp_orders],
                capture_output=True, text=True, timeout=1800)
            secs = round(time.time() - t0, 1)

            after = ""
            for line in proc.stdout.splitlines():
                if line.startswith("[replay] snap") and "->" in line:
                    after = line

            orders = {}
            if os.path.exists(tmp_orders):
                orders = json.load(open(tmp_orders)).get(str(slot), {})

            # ⚠ Der Controller faellt bei JEDEM Fehler (Timeout, kaputtes JSON, unmoegliche IDs)
            # STILL auf die Heuristik zurueck. Ohne diesen Marker steht eine Heuristik-Runde in den
            # Ergebnissen, als haette das Modell entschieden — und ein langsames Modell saehe damit
            # BESSER aus, weil die Heuristik fuer es einspringt. Der Marker steht im eval-Log.
            ev = {}
            try:
                with open(EVAL_LOG) as fh:
                    for line in fh:
                        pass
                    ev = json.loads(line)
            except Exception:
                pass

            rec = {
                "label": args.label,
                "board": os.path.basename(path),
                "slot": slot,
                "persona": persona,
                "seconds": secs,
                "counts": {k: len(orders.get(k, [])) for k in
                           ("fleet_orders", "patrol_orders", "intercept_orders",
                            "production_changes", "station_actions", "diplomacy_actions")},
                "validity": validate_orders(state, slot, orders),
                "replay_line": after,
                "fallback": bool(ev.get("fallback")),
                "stage2_ms": ev.get("stage2_ms"),
                "single_call": bool(ev.get("single_call")),
                # Ein leerer Zugsatz ist ein BEFUND, kein Fehlschlag — aber er darf nicht wie ein
                # gültiger Zug aussehen. Darum ausdrücklich markiert.
                "empty_turn": sum(len(orders.get(k, [])) for k in
                                  ("fleet_orders", "patrol_orders", "production_changes")) == 0,
            }
            out.write(json.dumps(rec) + "\n")
            out.flush()
            print("[%3d/%3d] %-22s slot %d %-12s %5.1fs  Flotten=%d gültig=%d/%d" % (
                n, len(todo), rec["board"], slot, persona, secs,
                rec["counts"]["fleet_orders"], rec["validity"]["ok"],
                rec["validity"]["total"]), flush=True)
    print("geschrieben:", result_path)


def analyze(args):
    path = os.path.join(args.out, "snapshot-%s.jsonl" % args.label)
    recs = [json.loads(l) for l in open(path)]
    if not recs:
        sys.exit("leer: %s" % path)
    fb = [r for r in recs if r.get("fallback")]
    recs = [r for r in recs if not r.get("fallback")]
    print("== %s — %d Entscheidungen auf %d Brettern ==" % (
        args.label, len(recs), len({r["board"] for r in recs})))
    if fb:
        print("   ⚠ %d Runde(n) als Heuristik-Rueckfall AUSGESCHLOSSEN: %s" % (
            len(fb), ", ".join("%s slot %d (%s, stage2 %s ms)" % (
                r["board"], r["slot"], r["persona"], r.get("stage2_ms")) for r in fb)))

    # ⚠ HIER STAND EINE GÜLTIGKEITSTABELLE, und sie war zu 100 % tautologisch. `LlmAiController`
    # verwirft einen Vorschlag genau dann, wenn Quelle nicht eigen / Ziel nicht angreifbar / Quelle
    # belegt / zu wenig Schiffe — also exakt die Fälle, die man hinterher prüfen würde. Sie kann auf
    # dem GEPARSTEN Zugsatz nie etwas anderes als 100 % ergeben. Die Zahl, auf die es ankommt, ist
    # was das Modell VORGESCHLAGEN hat und was davon durchkam: `tools/snapshot_raw.py`.
    tot = sum(r["validity"]["total"] for r in recs)
    print("\n1. Befehle gesamt: %d (Gültigkeit steht hier bewusst NICHT —" % tot)
    print("   sie wäre parserbedingt immer 100 %%; siehe tools/snapshot_raw.py)")

    print("\n2. Leere Runden — JE ENTSCHEIDUNG, nicht gepoolt")
    empt = sum(1 for r in recs if r["empty_turn"])
    print("   %d von %d (%.1f %%) Entscheidungen ohne einen einzigen Zug" % (
        empt, len(recs), 100.0 * empt / len(recs)))

    print("\n3. Aktivität je Entscheidung (Median)")
    for k in ("fleet_orders", "patrol_orders", "production_changes", "diplomacy_actions"):
        v = sorted(r["counts"][k] for r in recs)
        print("   %-20s Median %d, Summe %d" % (k, v[len(v) // 2], sum(v)))

    print("\n4. ⚠ Slot-Kontrolle — eine Zahl, die je Slot auseinanderläuft, gehört dem SLOT")
    for slot in sorted({r["slot"] for r in recs}):
        s = [r for r in recs if r["slot"] == slot]
        t = sum(r["validity"]["total"] for r in s)
        e = sum(1 for r in s if r["empty_turn"])
        print("   Slot %d: n=%2d  Befehle=%3d  leere Runden=%d" % (slot, len(s), t, e))

    print("\n5. ⚠ Persona-Kontrolle — slot-rotiert, also hier ablesbar")
    for p in PERSONAS:
        s = [r for r in recs if r["persona"] == p]
        if not s:
            continue
        t = sum(r["validity"]["total"] for r in s)
        e = sum(1 for r in s if r["empty_turn"])
        print("   %-12s n=%2d  Befehle=%3d  leere Runden=%d" % (p, len(s), t, e))

    sec = sorted(r["seconds"] for r in recs)
    print("\n6. Zeit je Entscheidung: Median %.1f s, gesamt %.1f min" % (
        sec[len(sec) // 2], sum(sec) / 60.0))


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    for name in ("run", "analyze"):
        p = sub.add_parser(name)
        p.add_argument("--label", required=True)
        p.add_argument("--boards", default=BOARDS_DIR)
        p.add_argument("--out", default=OUT_DIR)
        p.add_argument("--tmp", default=os.environ.get("CLAUDE_JOB_DIR", "/tmp") + "/tmp")
    args = ap.parse_args()
    os.makedirs(args.tmp, exist_ok=True)
    (run if args.cmd == "run" else analyze)(args)


if __name__ == "__main__":
    main()
