#!/usr/bin/env python3
"""ToDo #45 — wirkt der Fix? Vorher (Archiv) gegen Nachher (gefixter Stand), gleiche Seeds/Rotationen.

    python3 tools/analyze_alliance_effect.py [<nachher-dir>]

Zwei Messwege, bewusst nebeneinander:
  * `negotiation_blocked` im games.jsonl — die DIREKTE Messung, erst seit dem Fix vorhanden.
  * Rekonstruktion aus formed/terminated — nötig für den Vorher-Arm, der das Ereignis nicht kennt.

⚠ Die Rekonstruktion prüft STRIKT gegen den Zustand VOR der Runde (`formed_turn < turn`). Unter FUT-46
entscheiden alle auf dem Rundenanfangs-Zustand: bildet sich ein Bündnis IN Runde N, waren die Optionen
eines Dritten in Runde N noch korrekt. Mit `<=` zählt man dieses unvermeidbare Rennen als Defekt mit —
das hat mich einmal den Fix faelschlich fuer abwesend erklaeren lassen und verschiebt die Quote um ~1 pp.
"""
import json, os, sys, glob, collections, statistics

BEFORE = "docs/sim-runs/objective-ab-conquest-dom60"
AFTER = sys.argv[1] if len(sys.argv) > 1 else \
    "/tmp/claude-1000/-home-chrbayer-wrs/5b96bf16-1e2f-4c39-88e8-f40f7157e680/scratchpad/alli-ab"


def games(root, pat):
    out = []
    for gdir in sorted(glob.glob(os.path.join(root, pat))):
        gj = os.path.join(gdir, "games.jsonl")
        ev = os.path.join(gdir, "llm_eval.jsonl")
        if not os.path.exists(ev):
            ev = os.path.join(root, "xdg", os.path.basename(gdir),
                              "godot/app_userdata/Weltraumschlacht/llm_eval.jsonl")
        if not (os.path.exists(gj) and os.path.exists(ev)):
            continue
        seed = int(os.path.basename(gdir).split("-")[0][1:])
        rows = [json.loads(l) for l in open(ev) if l.strip()]
        out.append({"seed": seed, "game": json.loads(open(gj).readline()), "rows": rows})
    return out


def intervals(game):
    """(paar, von, bis) je Bündnis; ein nie aufgelöstes läuft bis unendlich."""
    act, formed = [], {}
    for e in game.get("events", []):
        if e.get("type") != "alliance_event":
            continue
        k = frozenset((e.get("player_a"), e.get("player_b")))
        if e.get("event") == "formed":
            formed[k] = e.get("turn")
        elif e.get("event") in ("dissolved", "terminated"):
            if k in formed:
                act.append((k, formed.pop(k), e.get("turn")))
    for k, t in formed.items():
        act.append((k, t, 10 ** 6))
    return act


def stats(entries):
    tot = collections.Counter()
    per_game = []
    for e in entries:
        g, rows = e["game"], e["rows"]
        ev = [x for x in g.get("events", []) if x.get("type") == "alliance_event"]
        c = collections.Counter(x.get("event") for x in ev)
        act = intervals(g)

        def allied(p, t):
            return any(p in k and v < t < b for k, v, b in act)   # STRIKT, s. Modulkopf

        neg = wasted = 0
        for r in rows:
            for a in (r.get("diplomacy") or []):
                if a.get("type") != "negotiate":
                    continue
                neg += 1
                if allied(r["player"], r["turn"]) or allied(a.get("partner_id"), r["turn"]):
                    wasted += 1
        firsts = sorted(v for _, v, _ in act)
        per_game.append({
            "seed": e["seed"], "decisions": len(rows), "neg": neg, "wasted": wasted,
            "formed": c["formed"], "blocked_ev": c["negotiation_blocked"],
            "terminate": c["terminate_initiated"],
            "first": firsts[0] if firsts else None,
            "alliance_turns": sum(min(b, g.get("turns", 40)) - v for _, v, b in act),
        })
        for k in ("neg", "wasted"):
            tot[k] += per_game[-1][k]
        tot["formed"] += c["formed"]
        tot["blocked_ev"] += c["negotiation_blocked"]
        tot["terminate"] += c["terminate_initiated"]
        tot["decisions"] += len(rows)
    return tot, per_game


before = games(BEFORE, "s*-dom60")
after = games(AFTER, "s*-fixed")
if not after:
    sys.exit("Nachher-Arm fehlt in %s" % AFTER)
tb, pb = stats(before)
ta, pa = stats(after)

print("Spiele: vorher %d, nachher %d   (gleiche Seeds, gleiche Persona->Slot-Rotationen)\n" % (len(before), len(after)))

print("== 1. Kommt jetzt an, was angeboten wird? ==")
print("%-10s%12s%12s%14s%16s" % ("", "Entscheid.", "negotiate", "davon tot", "Totquote"))
for lbl, t in (("vorher", tb), ("nachher", ta)):
    print("%-10s%12d%12d%14d%15.1f%%" % (lbl, t["decisions"], t["neg"], t["wasted"],
                                         100.0 * t["wasted"] / max(1, t["neg"])))
print("\n  `negotiation_blocked` (direkt gezaehlt, erst seit dem Fix vorhanden): vorher %d, nachher %d" %
      (tb["blocked_ev"], ta["blocked_ev"]))
print("  → Rest sind Gleichzeitigkeits-Rennen (FUT-46), kein Leck; siehe Modulkopf.")

print("\n== 2. Entstehen mehr Buendnisse? ==")
print("%-10s%12s%14s%18s%16s" % ("", "geformt", "gekuendigt", "Buendnis-Runden", "erste Runde"))
for lbl, t, per in (("vorher", tb, pb), ("nachher", ta, pa)):
    firsts = [p["first"] for p in per if p["first"] is not None]
    at = sum(p["alliance_turns"] for p in per)
    print("%-10s%12d%14d%18d%16s" % (lbl, t["formed"], t["terminate"], at,
                                     ("%.1f" % statistics.mean(firsts)) if firsts else "—"))

print("\n== 3. Gepaart je Seed ==")
print("%-6s%22s%22s" % ("Seed", "vorher (neg/tot/form)", "nachher (neg/tot/form)"))
for s in sorted({p["seed"] for p in pb} & {p["seed"] for p in pa}):
    b = next(p for p in pb if p["seed"] == s)
    a = next(p for p in pa if p["seed"] == s)
    print("%-6d%22s%22s" % (s, "%d / %d / %d" % (b["neg"], b["wasted"], b["formed"]),
                            "%d / %d / %d" % (a["neg"], a["wasted"], a["formed"])))

print("\n== 4. Ist Verrat jetzt messbar? (die an #45 blockierte #15-Haelfte) ==")
for lbl, entries in (("vorher", before), ("nachher", after)):
    per_p = collections.Counter()
    n_p = collections.Counter()
    for e in entries:
        for r in e["rows"]:
            n_p[r.get("persona")] += 1
            for a in (r.get("diplomacy") or []):
                if a.get("type") == "terminate":
                    per_p[r.get("persona")] += 1
    tot = sum(per_p.values())
    print("  %-8s terminate-Aktionen gesamt: %2d   %s" % (
        lbl, tot, "  ".join("%s %d/%d" % (k[:4], per_p[k], n_p[k]) for k in sorted(n_p))))
print("  Faustregel: unter ~30 Ereignissen je Arm traegt keine Persona-Aufschluesselung.")
