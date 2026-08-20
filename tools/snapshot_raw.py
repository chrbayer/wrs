#!/usr/bin/env python3
"""Was der Parser WEGWIRFT — die Kennzahl, die `snapshot_ab.py analyze` nicht liefern kann.

⚠ Warum es dieses zweite Werkzeug gibt. Die Gültigkeit der GEPARSTEN Züge ist zu 100 % tautologisch:
`LlmAiController` verwirft einen Vorschlag genau dann, wenn die Quelle nicht dem Spieler gehört, das
Ziel nicht angreifbar ist, die Quelle schon eine Flotte losgeschickt hat oder nicht genug Schiffe da
sind — also exakt die Fälle, die man hinterher prüfen würde. Wer den Zugsatz auszählt, misst den
Parser. Gemessen werden muss, was das Modell VORGESCHLAGEN hat und was davon durchkam.

Die Regeln unten sind aus `llm_ai_controller.gd` und `AiController._build_fleet_order` nachgebildet.
Weichen sie ab, ist die Zahl falsch — darum steht neben jeder Regel, woher sie stammt, und die
Gegenprobe ist: akzeptiert(hier) == fleet_orders(Zugsatz) für jeden Lauf.

Aufruf:  tools/snapshot_raw.py --raw=<datei.json> --runs=<snapshot-LABEL.jsonl> [--boards=DIR]
"""

import argparse
import collections
import json
import os
import re

EVAL_LOG = os.path.expanduser(
    "~/.local/share/godot/app_userdata/Weltraumschlacht/llm_eval.jsonl")
PROMPT_LOG = os.path.expanduser(
    "~/.local/share/godot/app_userdata/Weltraumschlacht/llm_log.txt")


def extract_raw(runs_path):
    """Die Stufe-2-Rohtexte zu einem Lauf einsammeln.

    ⚠ Die Zuordnung wird BEWIESEN, nicht angenommen — und der naheliegende Beweis taugt NICHT.
    Eine erste Fassung nahm die LETZTEN n eval-Eintraege und pruefte die (Runde, Spieler)-Folge.
    Das ging still schief, sobald ein zweites Modell gelaufen war: jedes Modell bekommt DIESELBEN
    12 Bretter in DERSELBEN Reihenfolge, also ist diese Folge fuer alle Modelle identisch und die
    Pruefung gegenueber dem Modellwechsel blind. Ausgewertet wurde dann der zuletzt gelaufene Satz,
    egal welches Label man angab — beide Modelle lieferten auf die Zeichen genau dieselbe Tabelle.
    Deshalb ankert die Zuordnung hier an den `stage2_ms` des Laufs: 46 Zahlen, die das MODELL
    erzeugt hat, nicht der Aufbau.
    """
    runs = [json.loads(l) for l in open(runs_path)]
    evall = [json.loads(l) for l in open(EVAL_LOG) if l.strip()]
    sig = [r.get("stage2_ms") for r in runs]
    if any(v is None for v in sig):
        raise SystemExit("Lauf ohne `stage2_ms` — ohne Fingerabdruck ist die Zuordnung nicht sicher")
    ev = None
    for k in range(len(evall) - len(runs), -1, -1):
        if [x.get("stage2_ms") for x in evall[k:k + len(runs)]] == sig:
            ev = evall[k:k + len(runs)]
            break
    if ev is None:
        raise SystemExit("kein eval-Fenster passt zu den stage2_ms dieses Laufs — Abbruch")
    want = [(int(re.search(r"_t(\d+)\.json", r["board"]).group(1)), r["slot"]) for r in runs]
    got = [(int(x["turn"]), int(x["player"])) for x in ev]
    if want != got:
        raise SystemExit("eval-Folge passt nicht zu den Laeufen — Zuordnung unsicher, Abbruch")
    raw = open(PROMPT_LOG, encoding="utf-8", errors="replace").read()
    pat = re.compile(r"===== turn (\d+) player (\d+) STAGE2 RESPONSE @ ([0-9T:-]+) =====\n"
                     r"(.*?)(?:\n=====|\Z)", re.S)
    blocks = [b for b in pat.findall(raw)
              if str(ev[0]["ts"])[:19] <= b[2] <= str(ev[-1]["ts"])[:19]]
    out, bi = [], 0
    for r, x in zip(runs, ev):
        if bi < len(blocks) and (int(blocks[bi][0]), int(blocks[bi][1])) == (
                int(x["turn"]), int(x["player"])):
            out.append({"board": r["board"], "slot": r["slot"], "persona": r["persona"],
                        "fallback": bool(x.get("fallback")), "body": blocks[bi][3]})
            bi += 1
    if bi != len(blocks):
        raise SystemExit("%d Bloecke blieben uebrig — Zuordnung unsicher, Abbruch"
                         % (len(blocks) - bi))
    print("Rohtexte eingesammelt: %d von %d Laeufen (Bloecke restlos)" % (len(out), len(runs)))
    return out

ATTACK_GARRISON = 4      # LlmPromptBuilder.ATTACK_GARRISON
ATTACK_FRACTION = 0.75   # LlmPromptBuilder.ATTACK_FRACTION
REINFORCE_GARRISON = 2   # llm_ai_controller.gd: _build_fleet_order(..., 0.75, 0.0, 2)
REINFORCE_FRACTION = 0.75


def board_state(boards_dir, name):
    return json.load(open(os.path.join(boards_dir, name)))["state"]


def known_to(state, pid):
    """Angreifbar = nicht eigen (und nicht verbuendet, siehe `classify`).

    ⚠ Hier stand einmal die ERINNERTE Menge aus `system_memory` des Schnappschusses, und das war zu
    eng: `compute_ai_decisions` ruft `update_system_memory_for_player` AUF, bevor die KI entscheidet,
    das Gedaechtnis ist zur Entscheidungszeit also frischer als der gespeicherte Zustand. Die Folge
    waren Ablehnungen, die es nicht gab — die Engine hatte den Zug akzeptiert. Aufgefallen ist es nur
    an der Gegenprobe (`akzeptiert == fleet_orders`), die genau dafuer da ist.

    Seit LM-100 traegt die GRAMMATIK die legalen Ziele, gebaut aus dem Zustand zur Entscheidungszeit.
    Ein unbekanntes Ziel ist damit nicht mehr erzeugbar, und die Gedaechtnisbedingung hier nachzubauen
    hiesse nur, die eigene Veraltung mitzumessen. Bei Laeufen VOR LM-100 war die Kategorie echt —
    dort meldet die Gegenprobe eine Abweichung, und das ist dann der richtige Hinweis."""
    owner = {int(s["system_id"]): int(s.get("owner_id", -1)) for s in state["systems"]}
    return {sid for sid, o in owner.items() if o != pid}


def ally_ids(state, pid):
    out = set()
    for al in state.get("alliances", []) if isinstance(state.get("alliances"), list) else []:
        if str(al.get("status", "")) not in ("active", "terminating"):
            continue
        if int(al.get("player_a", -1)) == pid:
            out.add(int(al.get("player_b", -1)))
        elif int(al.get("player_b", -1)) == pid:
            out.add(int(al.get("player_a", -1)))
    return out


def classify(state, pid, data):
    """Ein Vorschlag, ein Urteil — in der REIHENFOLGE des Parsers, sonst zählt man den falschen Grund."""
    owned = {int(s["system_id"]): s for s in state["systems"] if int(s.get("owner_id", -1)) == pid}
    owner = {int(s["system_id"]): int(s.get("owner_id", -1)) for s in state["systems"]}
    allies = ally_ids(state, pid)
    attackable = {sid for sid in known_to(state, pid)
                  if owner.get(sid, -1) != pid and owner.get(sid, -1) not in allies}
    seen_sources = set()
    tally = collections.Counter()
    for kind in ("attacks", "expansions", "reinforce"):
        for mv in data.get(kind, []) or []:
            if not isinstance(mv, dict):
                tally["nicht_objekt"] += 1
                continue
            tally["vorgeschlagen"] += 1
            f_id = int(mv.get("from", -1))
            t_id = int(mv.get("to", -1))
            if f_id not in owned:
                tally["quelle_nicht_eigen"] += 1
                continue
            if f_id in seen_sources:
                tally["quelle_schon_belegt"] += 1
                continue
            if kind == "reinforce":
                if t_id not in owned or t_id == f_id:
                    tally["ziel_nicht_eigen"] += 1
                    continue
                gar, frac = REINFORCE_GARRISON, REINFORCE_FRACTION
            else:
                if t_id not in attackable:
                    tally["ziel_nicht_angreifbar"] += 1
                    continue
                gar, frac = ATTACK_GARRISON, ATTACK_FRACTION
            have_f = int(owned[f_id].get("fighter_count", 0))
            have_b = int(owned[f_id].get("bomber_count", 0))
            send_f = int(max(0, have_f - gar) * frac)
            send_b = int(have_b * (1.0 if (kind == "attacks" and mv.get("bombers")) else 0.0))
            if send_f <= 0 and send_b <= 0:
                tally["zu_schwach"] += 1
                continue
            tally["akzeptiert"] += 1
            seen_sources.add(f_id)
    return tally


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--raw", help="vorbereitete Rohtexte; ohne dies aus den Logs eingesammelt")
    ap.add_argument("--runs", required=True)
    ap.add_argument("--boards", default="docs/sim-runs/snapshot-ab/boards")
    a = ap.parse_args()

    raws = json.load(open(a.raw)) if a.raw else extract_raw(a.runs)
    runs = {(r["board"], r["slot"]): r for r in
            (json.loads(l) for l in open(a.runs))}

    total = collections.Counter()
    per_persona = collections.defaultdict(collections.Counter)
    per_slot = collections.defaultdict(collections.Counter)
    unparsable = 0
    mismatch = []

    fb = sum(1 for e in raws if e.get("fallback"))
    raws = [e for e in raws if not e.get("fallback")]
    if fb:
        print("⚠ %d Heuristik-Rueckfall/-Rueckfaelle ausgeschlossen — das war nicht das Modell\n" % fb)
    for e in raws:
        body = e["body"].strip()
        m = re.search(r"\{.*\}", body, re.S)
        if not m:
            unparsable += 1
            continue
        try:
            data = json.loads(m.group(0))
        except Exception:
            unparsable += 1
            continue
        st = board_state(a.boards, e["board"])
        t = classify(st, e["slot"], data)
        total.update(t)
        per_persona[e["persona"]].update(t)
        per_slot[e["slot"]].update(t)
        # ⚠ Gegenprobe: die nachgebildeten Regeln muessen auf denselben Zugsatz kommen wie die Engine.
        run = runs.get((e["board"], e["slot"]))
        if run and t["akzeptiert"] != run["counts"]["fleet_orders"]:
            mismatch.append((e["board"], e["slot"], t["akzeptiert"],
                             run["counts"]["fleet_orders"]))

    n = total["vorgeschlagen"]
    print("== Rohvorschlaege gegen den Parser — %d Antworten, %d Vorschlaege ==" % (len(raws), n))
    if unparsable:
        print("   %d Antworten ohne lesbares JSON" % unparsable)
    print("\n1. Was der Parser mit den Vorschlaegen macht (JE VORSCHLAG)")
    for k, name in (("akzeptiert", "akzeptiert"),
                    ("ziel_nicht_angreifbar", "Ziel nicht angreifbar (unbekannt/eigen/verbuendet)"),
                    ("quelle_nicht_eigen", "Quelle gehoert dem Spieler nicht"),
                    ("quelle_schon_belegt", "Quelle hat diese Runde schon gesendet"),
                    ("ziel_nicht_eigen", "Verstaerkungsziel nicht eigen"),
                    ("zu_schwach", "zu wenig Schiffe nach Garnison"),
                    ("nicht_objekt", "kein Objekt")):
        if total[k] or k == "akzeptiert":
            print("   %-48s %4d  (%4.1f %%)" % (name, total[k], 100.0 * total[k] / n if n else 0))

    print("\n2. ⚠ Gegenprobe gegen die Engine")
    if mismatch:
        print("   %d Laeufe weichen ab — die nachgebildeten Regeln stimmen NICHT:" % len(mismatch))
        for b, s, mine, engine in mismatch[:8]:
            print("      %-22s slot %d: hier %d, Engine %d" % (b, s, mine, engine))
    else:
        print("   alle %d Laeufe: akzeptiert == fleet_orders der Engine" % len(raws))

    print("\n3. Je Persona (slot-rotiert, darum lesbar)")
    for p, t in sorted(per_persona.items()):
        v = t["vorgeschlagen"]
        print("   %-12s Vorschlaege %3d  akzeptiert %3d (%4.1f %%)" % (
            p, v, t["akzeptiert"], 100.0 * t["akzeptiert"] / v if v else 0))

    print("\n4. ⚠ Slot-Kontrolle — laeuft die Quote je Slot auseinander, gehoert sie dem Slot")
    for s, t in sorted(per_slot.items()):
        v = t["vorgeschlagen"]
        print("   Slot %d       Vorschlaege %3d  akzeptiert %3d (%4.1f %%)" % (
            s, v, t["akzeptiert"], 100.0 * t["akzeptiert"] / v if v else 0))


if __name__ == "__main__":
    main()
