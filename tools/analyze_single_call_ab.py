#!/usr/bin/env python3
"""ToDo #17 — Zwei-Stufen (Arm A) gegen Ein-Aufruf (Arm B). Verdient Stage 1 seine Extra-Latenz?

Arm A sind die vier dom60-Spiele aus docs/sim-runs/objective-ab-conquest-dom60 (bereits gefahren),
Arm B der Lauf von tools/run_single_call_ab.py — gleiche Seeds, gleiche Persona->Slot-Rotationen,
gleicher Prompt, gleicher Vorher-Stand des Codes. Verglichen wird gepaart je Seed.

    python3 tools/analyze_single_call_ab.py [<armB-dir>]

⚠ ZWEI Vorbehalte, die in die Zahlen eingebaut sind:

1. **Seed 42 fliegt aus dem LATENZ-Vergleich.** Beide Arme sind dort kontaminiert — Arm A durch eine
   Einzelaufruf-Probe waehrend des Laufs, Arm B durch zwei run_checks.sh-Durchlaeufe (55 Godot-Prozesse
   fuer `parse`, und der `exit`-Schritt schickt eine echte Anfrage an :8001, waehrend llama-server mit
   --threads 16 laeuft). Fuer Verhalten und Legalitaet bleibt Seed 42 brauchbar, die haengen nicht an
   der Wandzeit.
2. **Latenz wird RUNDENWEISE verglichen, nie gepoolt.** Die Antwortzeit waechst mit dem Prompt, und der
   waechst mit dem Reich: in einem ungestoerten Arm-A-Spiel von 4 978 ms (Runde 0-4) auf 8 291 ms
   (Runde 30-34), waehrend prompt_chars von 24 526 auf 28 304 steigt. Ein gepoolter Mittelwert vergleicht
   dann Spiellaengen statt Aufruf-Architekturen.
"""
import json, os, sys, glob, collections, statistics

ARCH = "docs/sim-runs/objective-ab-conquest-dom60"
BDIR = sys.argv[1] if len(sys.argv) > 1 else \
    "/tmp/claude-1000/-home-chrbayer-wrs/5b96bf16-1e2f-4c39-88e8-f40f7157e680/scratchpad/single-ab"
LATENCY_SKIP = {42}          # siehe Vorbehalt 1
WIN = 5                      # Rundenfenster fuer den gepaarten Latenzvergleich


def load(path, arm, seed):
    out = []
    if not os.path.exists(path):
        return out
    for line in open(path):
        line = line.strip()
        if not line:
            continue
        try:
            d = json.loads(line)
        except Exception:
            continue
        d["_arm"], d["_seed"] = arm, seed
        out.append(d)
    return out


rows = []
for p in sorted(glob.glob(ARCH + "/s*-dom60/llm_eval.jsonl")):
    seed = int(os.path.basename(os.path.dirname(p)).split("-")[0][1:])
    rows += load(p, "two-stage", seed)
manifest_path = BDIR + "/manifest.json"
if not os.path.exists(manifest_path):
    sys.exit("Arm B fehlt: %s (laeuft der Lauf noch?)" % manifest_path)
for m in json.load(open(manifest_path)):
    tag = "s%d-single" % m["seed"]
    p = os.path.join(BDIR, "xdg", tag, "godot/app_userdata/Weltraumschlacht/llm_eval.jsonl")
    if not os.path.exists(p):
        p = os.path.join(BDIR, tag, "llm_eval.jsonl")     # archivierte Ablage
    rows += load(p, "single", m["seed"])

ARMS = ["two-stage", "single"]
seeds_a = {r["_seed"] for r in rows if r["_arm"] == "two-stage"}
seeds_b = {r["_seed"] for r in rows if r["_arm"] == "single"}
paired = sorted(seeds_a & seeds_b)
print("Entscheidungen: %d   gepaarte Seeds: %s%s\n" % (
    len(rows), paired, "  (unvollstaendig — Arm B laeuft noch)" if seeds_b < seeds_a else ""))


def sel(arm, seeds):
    return [r for r in rows if r["_arm"] == arm and r["_seed"] in seeds]


def total_ms(r):
    return r.get("stage1_ms", 0) + r.get("stage2_ms", 0)


# ── 1. Latenz, gepaart je Seed und Rundenfenster ─────────────────────────────
lat_seeds = [s for s in paired if s not in LATENCY_SKIP]
print("== 1. Latenz je Entscheidung, gepaart nach Seed UND Rundenfenster ==")
if not lat_seeds:
    print("   (noch keine unkontaminierten Paare)")
else:
    print("   Seeds: %s   (Seed 42 ausgeschlossen, s. Vorbehalt 1)" % lat_seeds)
    print("   %-10s%12s%12s%12s%10s" % ("Runden", "zwei-stufig", "ein-Aufruf", "Differenz", "n"))
    deltas = []
    for w in range(0, 45, WIN):
        a = [total_ms(r) for r in sel("two-stage", lat_seeds) if w <= r["turn"] < w + WIN]
        b = [total_ms(r) for r in sel("single", lat_seeds) if w <= r["turn"] < w + WIN]
        if not a or not b:
            continue
        ma, mb = statistics.median(a), statistics.median(b)
        deltas.append((ma - mb) / ma * 100.0)
        print("   %-10s%12.0f%12.0f%11.0f%%%10d" % ("%d-%d" % (w, w + WIN - 1), ma, mb,
                                                    (ma - mb) / ma * 100.0, min(len(a), len(b))))
    if deltas:
        print("   → Ein-Aufruf spart im Median %.0f%% der Antwortzeit je Entscheidung" % statistics.median(deltas))
    print()
    print("   %-8s%14s%14s%12s" % ("Seed", "zwei-stufig", "ein-Aufruf", "Ersparnis"))
    for s in lat_seeds:
        a = [total_ms(r) for r in sel("two-stage", [s])]
        b = [total_ms(r) for r in sel("single", [s])]
        if a and b:
            print("   %-8d%14.0f%14.0f%11.0f%%" % (s, statistics.median(a), statistics.median(b),
                                                   (statistics.median(a) - statistics.median(b)) / statistics.median(a) * 100.0))

# ── 2. Legalitaet: kauft Stage 1 korrekte Orders? ────────────────────────────
print("\n== 2. Legalitaet — der Kernvorwurf an den Ein-Aufruf ==")
cats = ["attacks", "expansions", "production", "reinforce", "shields", "stations"]
print("%-12s%8s%12s%12s%10s%12s" % ("arm", "n", "vorgeschl.", "verworfen", "Quote", "fallback%"))
for arm in ARMS:
    rs = sel(arm, paired)
    if not rs:
        continue
    p = sum(sum((r.get("orders", {}).get("proposed") or {}).values()) for r in rs)
    d = sum(sum((r.get("orders", {}).get("dropped") or {}).values()) for r in rs)
    fb = 100.0 * sum(1 for r in rs if r.get("fallback")) / len(rs)
    print("%-12s%8d%12d%12d%9.1f%%%12.1f" % (arm, len(rs), p, d, 100.0 * d / max(1, p), fb))
print("\n  je Kategorie (Verwurfsquote):")
print("  %-14s%14s%14s" % ("", "zwei-stufig", "ein-Aufruf"))
for c in cats:
    line = ["  %-14s" % c]
    for arm in ARMS:
        rs = sel(arm, paired)
        p = sum((r.get("orders", {}).get("proposed") or {}).get(c, 0) for r in rs)
        d = sum((r.get("orders", {}).get("dropped") or {}).get(c, 0) for r in rs)
        line.append("%13s " % ("%.1f%% (%d)" % (100.0 * d / p, p) if p else "—"))
    print("".join(line))

# ── 3. Persona-Differenzierung: ueberlebt sie ohne den heissen 0.7-Durchgang? ─
print("\n== 3. Persona-Differenzierung — was der heisse Stage-1-Durchgang leisten soll ==")
print("Arm B faehrt EINE Temperatur (die kalte Order-Temperatur). Wenn Stage 1 die Persona traegt,")
print("muessen die Profile hier flacher werden.")
for arm in ARMS:
    rs = sel(arm, paired)
    if not rs:
        continue
    print("\n  %s:" % arm)
    print("  %-13s%7s%30s%11s" % ("persona", "n", "posture-Mix", "att/Zug"))
    for p in sorted({r.get("persona") for r in rs}):
        pr = [r for r in rs if r.get("persona") == p]
        pm = collections.Counter((r.get("doctrine") or {}).get("posture", "?") for r in pr)
        top = "  ".join("%s %.0f%%" % (k[:3], 100.0 * v / len(pr)) for k, v in pm.most_common(4))
        att = statistics.mean([(r.get("orders", {}).get("accepted") or {}).get("attacks", 0) for r in pr])
        print("  %-13s%7d%30s%11.2f" % (p, len(pr), top, att))
    # Spannweite der Angriffsrate = wie weit die Personas ueberhaupt auseinanderliegen
    rates = []
    for p in sorted({r.get("persona") for r in rs}):
        pr = [r for r in rs if r.get("persona") == p]
        rates.append(statistics.mean([(r.get("orders", {}).get("accepted") or {}).get("attacks", 0) for r in pr]))
    print("  → Spannweite Angriffe/Zug: %.2f (%.2f–%.2f)" % (max(rates) - min(rates), min(rates), max(rates)))

# ── 4. Doktrin + Diplomatie insgesamt ────────────────────────────────────────
print("\n== 4. Verhalten insgesamt (aendert der Umbau das Spiel?) ==")
print("%-12s%8s%26s%11s%11s%11s" % ("arm", "n", "posture-Mix", "att/Zug", "diplo%", "spricht%"))
for arm in ARMS:
    rs = sel(arm, paired)
    if not rs:
        continue
    pm = collections.Counter((r.get("doctrine") or {}).get("posture", "?") for r in rs)
    top = "  ".join("%s %.0f%%" % (k[:3], 100.0 * v / len(rs)) for k, v in pm.most_common(3))
    att = statistics.mean([(r.get("orders", {}).get("accepted") or {}).get("attacks", 0) for r in rs])
    dip = 100.0 * sum(1 for r in rs if r.get("diplomacy")) / len(rs)
    chat = 100.0 * sum(1 for r in rs if r.get("chat")) / len(rs)
    print("%-12s%8d%26s%11.2f%11.1f%11.1f" % (arm, len(rs), top, att, dip, chat))

# ── 5. reason-Text: das sichtbare Nebenprodukt von Stage 1 ───────────────────
print("\n== 5. `reason`-Text (das Log-Nebenprodukt, das Stage 1 mitliefert) ==")
for arm in ARMS:
    rs = sel(arm, paired)
    if not rs:
        continue
    lens = [len(str((r.get("doctrine") or {}).get("reason", ""))) for r in rs]
    empty = 100.0 * sum(1 for x in lens if x < 20) / len(lens)
    print("  %-12s median %4.0f Zeichen   praktisch leer (<20): %.1f%%" % (arm, statistics.median(lens), empty))
