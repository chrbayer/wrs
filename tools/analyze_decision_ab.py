#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""ToDo #181 — Auswertung von tools/decision_ab.py: Entscheidungsqualität je Modell.

    python3 tools/analyze_decision_ab.py <verzeichnis-mit-answers-*.jsonl>

Beantwortet genau die fünf Fragen, die im Runner-Docstring VOR dem Lauf festgelegt sind, und nichts
sonst. Jede Kennzahl steht mit ihrem Nenner da, damit man sie nachrechnen kann.

⚠ Einheit ist die ANFRAGE (das Brett), nicht der Aufruf: bei `reps` Wiederholungen je Brett wären
Aufrufe verbundene Beobachtungen, und ein Anteil über sie hinweg wäre zu eng (siehe die wiederholte
Lehre „gepoolte Rate ist nie ein Befund").
"""
import json, glob, os, sys, re, collections, statistics

BASE = sys.argv[1] if len(sys.argv) > 1 else "docs/sim-runs/decision-ab-181"
# Vorgerechnete Größen, die im Prompt AN DER OPTION stehen. Nennt die Begründung eine davon, hat das
# Modell gelesen, was ihm hingelegt wurde (#115: 0 % aus dem Sammelblock, 5,1 % an der Option).
CITED = re.compile(r"\b(estDef\d+|CAN-TAKE|size>=|hit-me|said-no|frees\d+|keeps\d+|reveals\d+|"
                   r"TRAP-no-room|VIABLE|PAIRING|prod\d+)", re.I)
TERMARG = re.compile(r"(short|long)\s*(?:term|notice|pact)|"
                     r"(?:term|notice|pact).{0,25}(flexib|quick exit|break|betray|option open|commit|"
                     r"stabil|balanc|secure shared win)", re.I)


def load(path):
    out = collections.defaultdict(list)
    for line in open(path):
        r = json.loads(line)
        out[r["i"]].append(r)
    return out


def body(rec):
    """Geparstes Antwortobjekt oder None. Ein Fehlschlag hier IST ein Befund, kein Ausfall."""
    if "content" not in rec:
        return None
    try:
        return json.loads(rec["content"])
    except Exception:
        m = re.search(r"\{.*\}", rec["content"], re.S)
        if not m:
            return None
        try:
            return json.loads(m.group(0))
        except Exception:
            return None


rows = {}
for f in sorted(glob.glob(BASE + "/answers-*.jsonl")):
    label = os.path.basename(f)[len("answers-"):-len(".jsonl")]
    rows[label] = load(f)
if not rows:
    sys.exit("keine answers-*.jsonl in " + BASE)

labels = sorted(rows)
W = "%-34s" + " %14s" * len(labels)
print("=" * (34 + 15 * len(labels)))
print("ToDo #181 — Entscheidungsqualität je Modell, gleicher Brettsatz")
print("⚠ misst die ENTSCHEIDUNG, nicht ihre Folgen")
print("=" * (34 + 15 * len(labels)))
print(W % ("", *labels))

stat = {}
for lb in labels:
    d = rows[lb]
    boards = len(d)
    calls = sum(len(v) for v in d.values())
    errs = sum(1 for v in d.values() for r in v if "error" in r)
    parsed = [(i, r, body(r)) for i, v in d.items() for r in v]
    bad = sum(1 for _, _, b in parsed if b is None)
    trunc = sum(1 for _, r, _ in parsed if r.get("finish") == "length")
    # 1) Selbstkonsistenz je BRETT: sind alle Wiederholungen identisch?
    cons = [len({r.get("content", "") for r in v}) == 1 for v in d.values() if len(v) > 1]
    # 3) Zitatquote je Brett (mindestens eine Wiederholung zitiert)
    cited = 0
    seek_true = 0
    acted = 0
    contra = 0
    termset = termarg = 0
    for i, v in d.items():
        bs = [body(r) for r in v]
        bs = [b for b in bs if b]
        if not bs:
            continue
        if any(CITED.search(str(b.get("reason", ""))) for b in bs):
            cited += 1
        if any(b.get("seek_ally") is True for b in bs):
            seek_true += 1
        if any(b.get("diplomacy") for b in bs):
            acted += 1
        for b in bs:
            for a in (b.get("diplomacy") or []):
                if a.get("type") == "negotiate" and b.get("seek_ally") is False:
                    contra += 1
                if a.get("type") == "negotiate" and ("term" in a or "notice" in a):
                    termset += 1
                    if TERMARG.search(str(a.get("why", ""))):
                        termarg += 1
    # ⚠ Zusaetzlich JE AUFRUF, nicht nur "mindestens eine von reps Wiederholungen". Die
    # Brett-Aggregation haengt an der Wiederholungszahl: mit mehr Wiederholungen steigt jedes "irgendeine
    # tat X" automatisch. Die Rate je Aufruf ist davon unabhaengig und macht Arme mit ungleichem `reps`
    # vergleichbar. Beide werden berichtet, weil sie verschiedene Fragen beantworten.
    calls_ok = [b for _, _, b in parsed if b]
    c_seek = sum(1 for b in calls_ok if b.get("seek_ally") is True)
    c_act = sum(1 for b in calls_ok if b.get("diplomacy"))
    c_cite = sum(1 for b in calls_ok if CITED.search(str(b.get("reason", ""))))
    ptok = [r.get("ptok") for v in d.values() for r in v if r.get("ptok")]
    secs = [r["secs"] for v in d.values() for r in v if "secs" in r]
    stat[lb] = {
        "Bretter": boards, "Aufrufe": calls,
        "Fehler (HTTP/Timeout)": errs,
        "unparsebar": bad,
        "abgeschnitten (length)": trunc,
        "gleiche Antwort trotz Seedwechsel": "%d/%d" % (sum(cons), len(cons)) if cons else "-",
        "zitiert Vorgerechnetes": "%d/%d" % (cited, boards),
        "seek_ally true": "%d/%d" % (seek_true, boards),
        "Zug mit Diplomatie-Aktion": "%d/%d" % (acted, boards),
        "#180-Widerspruch": contra,
        "Laufzeit gesetzt / begruendet": "%d / %d" % (termset, termarg),
        "— je AUFRUF —": "",
        "zitiert (je Aufruf)": "%d/%d" % (c_cite, len(calls_ok)) if calls_ok else "-",
        "seek_ally true (je Aufruf)": "%d/%d" % (c_seek, len(calls_ok)) if calls_ok else "-",
        "Aktion (je Aufruf)": "%d/%d" % (c_act, len(calls_ok)) if calls_ok else "-",
        "Prompt-Token (Median)": int(statistics.median(ptok)) if ptok else "-",
        "s je Aufruf (Median)": round(statistics.median(secs), 1) if secs else "-",
    }
for k in stat[labels[0]]:
    print(W % (k, *[stat[lb][k] for lb in labels]))
print("\nHinweise:")
print("  · 'gleiche Antwort trotz Seedwechsel' = alle Wiederholungen eines Bretts wortgleich, OBWOHL")
print("    jede einen anderen Seed hatte. Das ist ANTWORTVIELFALT, NICHT die Reproduktionsrate —")
print("    die braucht denselben Seed (decision_ab.py --fixed-seed).")
print("  · '#180-Widerspruch' zaehlt `negotiate`, waehrend `seek_ally` false ist — der Parser")
print("    verwirft solche Aktionen lautlos.")
