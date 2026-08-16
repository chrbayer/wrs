#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""FUT-49 Stufe 4 / ToDo #174 — nutzt der LLM-Zweig die beiden Vertragszahlen, und BEGRUENDET er sie?

Wertet den gemischten Tisch aus `tools/run_mixed_table.py` aus und beantwortet genau die Fragen, die
dessen Docstring unter **2b** VOR dem Lauf festgelegt hat — (a) fuellen, (b) variieren, (c) begruenden,
(d) Richtung, (e) Ablauf als Entscheidungsmoment, (f) Kontrolle.

⚠ **Das Pruefkriterium ist (c), nicht (a).** §7.9 hat zweimal gemessen, dass jeder neue Term-Slot
reflexhaft gefuellt wird — eine hohe Fuellquote ist deshalb die Erwartung und kein Befund. Ein Term, der
benutzt wird, ohne in der Begruendung vorzukommen, ist Reflex; taucht er dort auf, ist er Entscheidung.

⚠ **Nur INNERHALB des Laufs.** Ohne Sampling-Seed (ToDo #173) ist ein Vergleich mit einem frueheren
LLM-Lauf nicht moeglich: zwei Laeufe derselben Fassung unterscheiden sich bereits in Entscheidungszahl
und Rundenzahl.

⚠ **Die Einheit der Unabhaengigkeit ist die PARTIE.** Anteile ueber alle Entscheidungen sind
beschreibend; bei acht Partien traegt keine Siegrate.

Usage:  python3 tools/analyze_pact_term_llm.py [BASE_DIR]
"""
import json, glob, os, sys, collections, re

BASE = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/wrs-sim/mixed174")

# Woerter, die eine Begruendung als "spricht ueber die Vertragszahlen" ausweisen. Bewusst breit und
# bewusst NUR fuer eine ANTEILSANGABE benutzt — die Zitate werden mitgedruckt, damit die Zahl nachpruefbar
# bleibt statt geglaubt werden zu muessen.
# ⚠ Die erste Fassung dieses Musters war ZU ENG und hat den interessantesten Fall verschluckt: eine
# VERLAENGERUNG ("renew ... before turn 31 expiry") nennt die Laufzeit, ohne das Wort "term" zu
# benutzen. 3 Treffer wurden so zu 6, und die zwei zusaetzlichen sind die einzigen, in denen das
# Ablaufdatum wirklich eine Entscheidung ausloest. Deshalb breit — und deshalb werden alle Treffer
# ausgedruckt, damit die Zahl nachlesbar ist statt geglaubt werden zu muessen.
TERM_WORDS = re.compile(r"\b(term|duration|expir|renew|notice|short pact|long pact"
                        r"|(?:ends?|ending)\s+(?:t|turn)\s*\d+"
                        r"|\d+\s*(?:t|turn)s?\b.*pact|pact.*\d+\s*(?:t|turn)s?)\b", re.I)
LEAVE_WORDS = re.compile(r"\b(expir|runs out|ends by itself|ends on its own|remaining|\d+\s*t left)\b", re.I)

RUNGS = {"term": {}, "notice": {}}


def eval_files():
    return sorted(glob.glob(BASE + "/xdg/*/godot/app_userdata/Weltraumschlacht/llm_eval.jsonl"))


def game_files():
    return sorted(glob.glob(BASE + "/s*/games.jsonl"))


negs = []          # jede negotiate-Aktion des Modells
by_persona = collections.defaultdict(list)
terminates = []
decisions = 0
for f in eval_files():
    tag = f.split("/xdg/")[1].split("/")[0]
    for line in open(f):
        r = json.loads(line)
        decisions += 1
        for a in r.get("diplomacy", []):
            if a.get("type") == "negotiate":
                a = dict(a, _tag=tag, _persona=r.get("persona", "?"), _turn=r.get("turn", -1))
                negs.append(a)
                by_persona[a["_persona"]].append(a)
            elif a.get("type") == "terminate":
                terminates.append(dict(a, _persona=r.get("persona", "?")))

print("=" * 78)
print("FUT-49 Stufe 4 (#174) — die beiden Vertragszahlen im LLM-Zweig")
print("  %d Entscheidungen, %d Spiele, %d negotiate-Aktionen" % (decisions, len(eval_files()), len(negs)))
print("=" * 78)

if not negs:
    print("\nKEINE negotiate-Aktion im Lauf — (a)-(e) sind damit unbeantwortbar, nicht negativ beantwortet.")
    sys.exit(0)

# (a) FUELLEN — und zwar aus dem ROHTEXT des Modells, nicht aus der geparsten Aktion.
#
# ⚠ Diese Unterscheidung ist der Unterschied zwischen einer Antwort und einer Tautologie: der Parser
# setzt bei fehlendem Feld die VORGABE ein (Stufe 4 / AL-96, absichtlich — die Ruhestellung muss ohne
# Wahl erreichbar sein). Wer die geparste Aktion zaehlt, findet deshalb IMMER 100 % gefuellt und MITTE
# als haeufigsten Wert, ganz gleich, ob das Modell je ein Feld geschrieben hat. Gezaehlt wird darum, was
# im `STAGE1 RESPONSE` wirklich steht.
raw_negs, raw_with_term = 0, 0
raw_rungs = {"term": collections.Counter(), "notice": collections.Counter()}
for lf in sorted(glob.glob(BASE + "/xdg/*/godot/app_userdata/Weltraumschlacht/llm_log.txt")):
    txt = open(lf, errors="replace").read()
    for blk in re.findall(r"STAGE1 RESPONSE[^\n]*\n(.*?)(?=\n=====|\Z)", txt, re.S):
        for m in re.finditer(r'\{[^{}]*"type"\s*:\s*"negotiate".*?\}', blk, re.S):
            raw_negs += 1
            obj = m.group(0)
            t = re.search(r'"term"\s*:\s*(\d+)', obj)
            n = re.search(r'"notice"\s*:\s*(\d+)', obj)
            if t or n:
                raw_with_term += 1
            if t:
                raw_rungs["term"][int(t.group(1))] += 1
            if n:
                raw_rungs["notice"][int(n.group(1))] += 1
print("\n(a) SLOTS im ROHTEXT GESETZT: %d von %d negotiate-Aktionen (%.0f %%)"
      % (raw_with_term, raw_negs, 100.0 * raw_with_term / raw_negs if raw_negs else 0.0))
print("    [§7.9: eine hohe Quote ist die ERWARTUNG, nicht der Befund — siehe (c)]")
print("    ⚠ Die geparste Aktion taugt hier NICHT: ein fehlendes Feld wird zur Vorgabe, also waere sie")
print("      per Konstruktion zu 100 %% gefuellt.")
print("    Rohtext-Verteilung  term: %s" % dict(raw_rungs["term"]))
print("    Rohtext-Verteilung notice: %s" % dict(raw_rungs["notice"]))

# (b) VARIIEREN — ein Wert ueberall heisst Dekoration.
for key, field in (("term", "term_rounds"), ("notice", "notice_rounds")):
    c = collections.Counter(a.get(field) for a in negs)
    print("\n(b) %-6s Verteilung der WIRKSAMEN Werte (Vorgabe eingerechnet): %s"
          % (key, dict(sorted(c.items(), key=lambda x: -x[1]))))
    if len(raw_rungs[key]) <= 1:
        print("    ⚠ Im ROHTEXT hoechstens EIN Wert — der Term ist Dekoration, genau der Vorwurf aus")
        print("      §3.1 gegen das feste 5. (Die Zeile darueber kann davon unberuehrt bunt aussehen.)")
    print("    je Persona:")
    for p in sorted(by_persona):
        cp = collections.Counter(a.get(field) for a in by_persona[p])
        print("      %-12s %s" % (p, dict(sorted(cp.items(), key=lambda x: -x[1]))))

# (c) BEGRUENDEN — DAS Pruefkriterium.
cited = [a for a in negs if TERM_WORDS.search(str(a.get("why", "")))]
print("\n(c) IN DER BEGRUENDUNG GENANNT: %d von %d (%.0f %%)   <<< das Pruefkriterium nach §7.9"
      % (len(cited), len(negs), 100.0 * len(cited) / len(negs)))
for a in cited[:20]:
    print("    [%s t%s term=%s notice=%s] %s"
          % (a["_persona"], a["_turn"], a.get("term_rounds"), a.get("notice_rounds"),
             str(a.get("why", ""))[:150]))
if not cited:
    print("    (keine — jede gesetzte Zahl ist damit Reflex, nicht Entscheidung)")

# (c2) ToDo #175 — wird die neue GROESSENANGABE an der Option zitiert?
#
# ⚠ Das ist die #115-Kennzahl: dort stieg die Zitatquote von 0 auf 5,1 %, als derselbe Fakt aus dem
# Sammelblock an die Option wanderte. Gesucht wird nicht das Token selbst (das schreibt niemand ab),
# sondern ein Groessenvergleich in der Begruendung.
SIZE_WORDS = re.compile(r"\b(\d+(?:\.\d+)?x\b|larger|bigger|smaller|outsize|twice|half our|our size"
                        r"|\d+\s*systems?\s*(?:to|vs|against)\s*(?:their|our|my)\s*\d+)", re.I)
sized = [a for a in negs if SIZE_WORDS.search(str(a.get("why", "")))]
print("\n(c2) GROESSENVERGLEICH in der Begruendung: %d von %d (%.0f %%)   [#175, Vergleichswert #115: 5,1 %%]"
      % (len(sized), len(negs), 100.0 * len(sized) / len(negs)))
for a in sized[:10]:
    print("    [%s t%s term=%s] %s" % (a["_persona"], a["_turn"], a.get("term_rounds"),
                                       str(a.get("why", ""))[:150]))

# (d) RICHTUNG — §3s Behauptung, am Modell geprueft.
print("\n(d) RICHTUNG je Persona (LANG = will gebunden werden, KURZ = will die Haende frei):")
print("    ⚠ Ohne die Brettlage je Entscheidung ist das nur eine Persona-Signatur, keine Lagepruefung.")
for p in sorted(by_persona):
    c = collections.Counter(a.get("term_rounds") for a in by_persona[p])
    n = sum(c.values())
    hi = max(c, key=lambda k: c[k]) if c else None
    print("    %-12s n=%-3d haeufigste Laufzeit %s (%.0f %%)" % (p, n, hi, 100.0 * c[hi] / n if n else 0))

# (e) ABLAUF ALS ENTSCHEIDUNGSMOMENT
cite_exp = [t for t in terminates if LEAVE_WORDS.search(str(t.get("why", "")))]
print("\n(e) KUENDIGUNGEN, die die RESTLAUFZEIT nennen: %d von %d" % (len(cite_exp), len(terminates)))
for t in cite_exp[:8]:
    print("    [%s] %s" % (t["_persona"], str(t.get("why", ""))[:150]))

# (f) KONTROLLE — Integration und die neue Absage.
ev = collections.Counter()
refusals = collections.Counter()
cross = 0
for f in game_files():
    for line in open(f):
        g = json.loads(line)
        for e in g["events"]:
            if e.get("type") != "alliance_event":
                continue
            ev[e["event"]] += 1
            if e["event"] == "cancelled" and e.get("reason"):
                refusals[e["reason"]] += 1
print("\n(f) KONTROLLE — Bündnisereignisse ueber alle Partien: %s" % dict(ev))
print("    Absagegruende der Heuristik: %s" % dict(refusals))
print("    Pakte durch ABLAUF beendet: %d, durch Kuendigung: %d"
      % (ev.get("expired", 0), ev.get("dissolved", 0)))
