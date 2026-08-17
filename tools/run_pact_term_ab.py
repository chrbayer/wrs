#!/usr/bin/env python3
"""FUT-49 Stufe 4 / ToDo #174 — what does giving a pact an END DATE do to the game?

FOUR arms out of ONE binary, separated by ablation switches, so the two halves of the stage can be told
apart. That pattern comes from AL-84/AL-90, where a single arm would have left "which half did it?"
unanswerable:

    base        WRS_ABLATE=pact_term,varied_terms   the world before Stufe 4: no pact ever ends by
                                                    itself, both AI branches send notice 5 / no term
    term_only   WRS_ABLATE=varied_terms             AL-94 alone: every pact runs ALLIANCE_TERM_DEFAULT
                                                    turns and then expires
    full        (none)                              AL-94 + AL-95: the heuristic states its own two
                                                    contract numbers from where it stands
    full_strict WRS_ABLATE=strict_term_refusal      as `full`, but `term_too_long` refuses ANY offer
                                                    longer than the short rung instead of only a LONG one

Slot-rotated (BALANCE §17a): four cyclic tactic orders, so no persona is tied to a start position. A
fixed order produced +-6pp of pure artefact in earlier work at p<0.05.

RUSH is in the roster as an INTERNAL CONTROL: `_can_use_diplomacy` excludes it, so its win rate must not
move between arms. If it does, something other than the pact term is moving.

⚠ QUESTIONS FIXED BEFORE THE RUN (otherwise the analysis becomes a search for what looks good):

  Q1 VALIDATION — does `base` reproduce the code as it stood BEFORE the stage? Not "the last documented
     series": those absolute figures predate #139/#169/#172 and are no longer the baseline, which is a
     trap this run walked into once. The reference is a binary built from the previous commit, run on the
     same seeds — see tools/ note in ANALYSIS.md. If the switches do not restore the old world, nothing
     below is interpretable.
  Q2 THE DATE ALONE (term_only vs base). Expected direction: MORE pacts (they end and re-form), pact
     lifetimes capped near the default term, terminations falling as a share of endings because the
     expiry takes them over. Open and genuinely uncertain: SHARED WINS. A shared win needs the bloc
     intact and standing SHARED_WIN_MIN_HOLD_TURNS; a 20-turn ceiling could cut them, which would make
     the stage a balance change and not only a fix.
  Q3 THE VARIED NUMBERS (full vs term_only). Expected: shorter pacts, because AL-84's entry floor means
     the heuristic is nearly always the BIGGER side when it proposes, and the bigger side asks for SHORT.
  Q4 HOW HARD SHOULD `term_too_long` BITE (full vs full_strict)? ⚠ The first version of this question
     read "it should fire ~never, since both sides run the same rule" and was WRONG on its face: the two
     sides compute the ratio from opposite ends and through different fog, so a partner that reads the
     board as even proposes the MIDDLE rung to someone who wants SHORT. The strict reading refused those
     too (2493 refusals, shared wins 297 -> 251 in the first run). The shipped rule refuses only the LONG
     rung; this arm is what tells the two apart instead of guessing.
  Q5 CONTROLS THAT MUST NOT MOVE: RUSH's win rate, and the game-length distribution (§7.9's "Entwarnung"
     found holding pacts do not lengthen games; a ceiling should not either).

Usage:  GAMES=400 python3 tools/run_pact_term_ab.py
"""
import subprocess, json, os, sys, time

BASE = os.environ.get("OUT_BASE", os.path.expanduser("~/wrs-sim/pact-term-174"))
ARMS_ENV = os.environ.get("ARMS", "")
BIN = os.environ.get("WRS_SIM_BIN", "/home/chrbayer/wrs/exports/wrs_sim")
TACTICS = ["BALANCED", "FORTRESS", "ECONOMY", "RUSH"]
GAMES = int(os.environ.get("GAMES", "400"))       # per rotation per arm -> 1600 per arm
MAXT = int(os.environ.get("MAXT", "80"))
MAP = os.environ.get("MAP", "small")

ARMS = [
    ("base", "pact_term,varied_terms"),
    ("term_only", "varied_terms"),
    ("full", ""),
    ("full_strict", "strict_term_refusal"),
]
# ⚠ ToDo #177 reuses this runner with its own two arms; ARMS="name=switches;name=switches" overrides.
if ARMS_ENV:
    ARMS = [(a.split("=", 1)[0], a.split("=", 1)[1]) for a in ARMS_ENV.split(";") if a]

os.makedirs(BASE, exist_ok=True)
manifest_path = BASE + "/manifest.json"
manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else []
done = {(m["rot"], m["arm"]) for m in manifest}

# All arms run CONCURRENTLY: the simulator is single-threaded per process and the arms are fully
# independent (own seed, own output directory), so this changes only the wall clock. Deliberately NOT
# splitting the games within an arm — the paired comparison depends on every arm seeing the same seeds.
jobs = []
for rot in range(4):
    order = TACTICS[rot:] + TACTICS[:rot]
    for arm, ablate in ARMS:
        if (rot, arm) in done:
            print("skip rot%d/%s (done)" % (rot, arm), flush=True)
            continue
        tag = "rot%d-%s" % (rot, arm)
        out = "%s/%s" % (BASE, tag)
        os.makedirs(out, exist_ok=True)
        env = dict(os.environ)
        if ablate:
            env["WRS_ABLATE"] = ablate
        else:
            env.pop("WRS_ABLATE", None)
        print("=== %s  slots=%s  ablate=%r (started) ===" % (tag, order, ablate), flush=True)
        proc = subprocess.Popen([BIN, "--headless", "--", "--sim", "--players=4",
                                 "--tactics=" + ",".join(order), "--games=%d" % GAMES,
                                 "--map=" + MAP, "--seed=%d" % (1000 + rot * 100),
                                 "--max-turns=%d" % MAXT, "--victory=dom60", "--allied-victory=1",
                                 "--heuristic-diplomacy=1", "--out=" + out],
                                env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        jobs.append((tag, rot, arm, order, out, proc, time.time()))

for tag, rot, arm, order, out, proc, t0 in jobs:
    proc.wait()
    if not os.path.exists(out + "/summary.json"):
        sys.exit("ABORT: %s produced no summary" % tag)
    manifest.append({"rot": rot, "arm": arm, "slots": order, "out": out, "games": GAMES,
                     "secs": round(time.time() - t0, 1)})
    json.dump(manifest, open(manifest_path, "w"), indent=1)
    print("--- %s done in %.1f min ---" % (tag, (time.time() - t0) / 60.0), flush=True)
print("PACT_TERM_AB_ALL_DONE", flush=True)
