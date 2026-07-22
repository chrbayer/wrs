#!/usr/bin/env python3
"""FUT-47 B — Notizqualität über mehrere Seeds auf dem Ereignis-Gate-Stand.

Aufruf:  python3 tools/analyze_notes.py <llm_log-s42.txt> <llm_log-s43.txt> ...
(Der Seed wird aus dem Dateinamen gelesen: "...s<N>...".)

Erzeugt die in FUT-47 B / LM-64 zitierten Zahlen — Konduktanteil, Karten- und Ledger-Echo,
Trust-Verteilung. Lag bis 2026-07-22 nur in einem Session-Scratchpad; ohne dieses Skript sind
die dokumentierten Messwerte nicht reproduzierbar.

Zwei Fragen, die ein einzelner Lauf nicht beantworten konnte:
  1. Hält die Konduktquote über verschiedene Spielverläufe, oder war Seed 42 ein Glücksfall?
  2. Ist "reliable" tot (Gate zu scharf) oder hatte es in Lauf 3 nur niemand verdient?
"""
import re
import sys
from collections import Counter

CONDUCT = re.compile(r"\b(promis|threat|offer|demand|betray|lied?|lie|bluff|truce|pact|deliver|sent|send|"
                     r"kept|broke|refus|ask|propos|respond|repl|coordinat|warn|aid|help|tribut|gift|commit|"
                     r"honou?r|silent|ignor)", re.I)
MAP = re.compile(r"\bS\d+\b|\bprod\d|\bproduction\b|\bgarrison\b|\btakeable\b|\bhigh[- ]prod\b|\bF\d+\b|"
                 r"\bweak\b|\bborder", re.I)
LEDGER = re.compile(r"attacked (me|us|you)?\s*\d+x|took \d+ system|attacked \d+x", re.I)

tot_notes, tot_trust, tot_writes, tot_resp = [], Counter(), 0, 0
print(f"{'Seed':6} {'Antw.':>6} {'Schreib':>8} {'unique':>7} {'Konduk':>7} {'Karte':>6} {'Ledger':>7}  Trust-Verteilung")
for path in sys.argv[1:]:
    seed = re.search(r"s(\d+)", path)
    txt = open(path, encoding="utf-8", errors="replace").read()
    resp = re.findall(r"STAGE1 RESPONSE.*?=====\n(.*?)(?=\n=====|\Z)", txt, re.S)
    notes, trust, writes = set(), Counter(), 0
    for r in resp:
        for t, w in re.findall(r'"trust"\s*:\s*"(\w+)"\s*,\s*"why"\s*:\s*"([^"]*)"', r):
            notes.add((t, w)); trust[t] += 1; writes += 1
    ws = [w for _, w in notes]
    n = len(ws) or 1
    c = sum(1 for w in ws if CONDUCT.search(w))
    m = sum(1 for w in ws if MAP.search(w) and not CONDUCT.search(w))
    l = sum(1 for w in ws if LEDGER.search(w) and not CONDUCT.search(w))
    print(f"{seed.group(1) if seed else '?':6} {len(resp):6} {writes:8} {len(ws):7} "
          f"{c*100//n:6}% {m*100//n:5}% {l*100//n:6}%  {dict(trust)}")
    tot_notes += list(notes); tot_trust += trust; tot_writes += writes; tot_resp += len(resp)

ws = [w for _, w in tot_notes]
n = len(ws) or 1
c = sum(1 for w in ws if CONDUCT.search(w))
m = sum(1 for w in ws if MAP.search(w) and not CONDUCT.search(w))
l = sum(1 for w in ws if LEDGER.search(w) and not CONDUCT.search(w))
print(f"\n{'GESAMT':6} {tot_resp:6} {tot_writes:8} {len(ws):7} {c*100//n:6}% {m*100//n:5}% {l*100//n:6}%  {dict(tot_trust)}")

print("\n--- alle 'reliable'-Notizen über alle Seeds ---")
rel = sorted({w for t, w in tot_notes if t == "reliable"})
for w in rel:
    print("   ", w[:130])
if not rel:
    print("    (keine — Gate mutmaßlich zu scharf, oder niemand hat Vertrauen verdient)")

print("\n--- Notizen ohne Konduktverb (das, was noch stört) ---")
for t, w in sorted(tot_notes):
    if not CONDUCT.search(w):
        print(f"    {t:9} {w[:120]}")
