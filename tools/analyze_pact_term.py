#!/usr/bin/env python3
"""FUT-49 Stufe 4 / ToDo #174 — read the four-arm run produced by run_pact_term_ab.py.

Answers exactly the questions that runner fixed BEFORE the run (Q1..Q5 in its docstring) and nothing
else. Every figure is pooled over the four slot rotations, which is what makes it a balance statement
(BALANCE §17a) rather than a start-position artefact.

⚠ The unit of independence is the GAME, not the decision. Per-game rates are therefore reported with the
number of games behind them, and pact-level figures are stated as such.

Usage:  python3 tools/analyze_pact_term.py [BASE_DIR]
"""
import json, glob, os, sys, collections, statistics

BASE = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/wrs-sim/pact-term-174")
ARMS = ["base", "term_only", "full", "full_strict"]


def load(arm):
    games = []
    for f in sorted(glob.glob("%s/rot*-%s/games.jsonl" % (BASE, arm))):
        for line in open(f):
            games.append(json.loads(line))
    return games


def pacts_of(g):
    """Every pact of one game as {formed, ended, how, terminator}. `how` is expired/dissolved/None."""
    out = {}
    for e in g["events"]:
        if e.get("type") != "alliance_event":
            continue
        ev = e.get("event")
        aid = e.get("alliance_id", "")
        if ev == "formed":
            out[aid] = {"formed": e["turn"], "ended": None, "how": None}
        elif ev in ("expired", "dissolved") and aid in out:
            out[aid]["ended"] = e["turn"]
            out[aid]["how"] = ev
    return list(out.values())


def stats(arm):
    games = load(arm)
    n = len(games)
    s = {"games": n}
    ev = collections.Counter()
    refusals = collections.Counter()
    terms = collections.Counter()
    lifetimes = []
    endings = collections.Counter()
    pact_games = 0
    three_bloc_games = 0
    for g in games:
        pl = 0
        allies_at_turn = collections.Counter()
        for e in g["events"]:
            if e.get("type") != "alliance_event":
                continue
            ev[e["event"]] += 1
            if e["event"] == "cancelled" and e.get("reason"):
                refusals[e["reason"]] += 1
            if e["event"] == "terminate_initiated" and e.get("reason"):
                terms[e["reason"]] += 1
            if e["event"] == "formed":
                pl += 1
                allies_at_turn[e["turn"]] += 1
        if pl:
            pact_games += 1
        # a turn on which three pacts stand at once is the cheap proxy for a bloc of three
        if any(v >= 3 for v in allies_at_turn.values()):
            three_bloc_games += 1
        for p in pacts_of(g):
            if p["ended"] is not None:
                lifetimes.append(p["ended"] - p["formed"])
                endings[p["how"]] += 1
            else:
                endings["stood_to_the_end"] += 1
    s["pacts"] = ev["formed"]
    s["pact_games"] = pact_games
    s["shared_wins"] = sum(1 for g in games if g.get("winner_shared"))
    s["timeouts"] = sum(1 for g in games if g.get("timed_out"))
    s["rush_wins"] = sum(1 for g in games if g.get("winner_tactic", "").lower() == "rush")
    s["avg_turns"] = round(statistics.mean(g["turns"] for g in games), 1)
    s["three_bloc_games"] = three_bloc_games
    s["events"] = ev
    s["refusals"] = refusals
    s["term_reasons"] = terms
    s["endings"] = endings
    s["lifetimes"] = lifetimes
    s["median_life"] = statistics.median(lifetimes) if lifetimes else None
    s["died_in_one"] = round(100.0 * sum(1 for x in lifetimes if x <= 1) / len(lifetimes), 1) if lifetimes else None
    return s


res = {a: stats(a) for a in ARMS}

print("=" * 78)
print("FUT-49 Stufe 4 (#174) — pact term, four arms out of one binary")
print("  base      = pre-Stufe-4 (WRS_ABLATE=pact_term,varied_terms)")
print("  term_only = AL-94 alone: every pact runs the default term")
print("  full      = AL-94 + AL-95: the heuristic states its own two numbers")
print("  full_strict = as full, but term_too_long also refuses a MIDDLE offer")
print("=" * 78)

W = "%-26s" + " %12s" * len(ARMS)
print(W % ("", *ARMS))


def row(label, key, fmt="%s"):
    vals = []
    for a in ARMS:
        v = res[a].get(key)
        vals.append(fmt % v if v is not None else "-")
    print(W % (label, *vals))

row("games", "games")
row("games with any pact", "pact_games")
row("pacts formed", "pacts")
row("shared wins", "shared_wins")
row("timeouts", "timeouts")
row("RUSH wins (CONTROL)", "rush_wins")
row("mean game length", "avg_turns", "%.1f")
row("median pact life", "median_life", "%.1f")
row("%% pacts dead in <=1t", "died_in_one", "%.1f%%")

print("\nHOW PACTS END (per pact)")
kinds = ["expired", "dissolved", "stood_to_the_end"]
print(W % ("", *ARMS))
for k in kinds:
    print(W % (k, *[res[a]["endings"].get(k, 0) for a in ARMS]))

print("\nREFUSAL REASONS (per cancelled offer)")
allr = sorted({k for a in ARMS for k in res[a]["refusals"]})
print(W % ("", *ARMS))
for k in allr:
    print(W % (k, *[res[a]["refusals"].get(k, 0) for a in ARMS]))

print("\nTERMINATION REASONS (per terminate_initiated)")
allt = sorted({k for a in ARMS for k in res[a]["term_reasons"]})
print(W % ("", *ARMS))
for k in allt:
    print(W % (k, *[res[a]["term_reasons"].get(k, 0) for a in ARMS]))

print("\nPACT LIFETIME DISTRIBUTION (share of ended pacts)")
buckets = [(0, 1), (2, 5), (6, 10), (11, 20), (21, 40), (41, 999)]
print(W % ("", *ARMS))
for lo, hi in buckets:
    cells = []
    for a in ARMS:
        lf = res[a]["lifetimes"]
        c = sum(1 for x in lf if lo <= x <= hi)
        cells.append("%d (%.0f%%)" % (c, 100.0 * c / len(lf)) if lf else "-")
    print(W % ("%d-%d t" % (lo, hi), *cells))
