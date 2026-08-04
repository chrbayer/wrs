#!/usr/bin/env python3
"""ToDo #126 / AL-72 — do BLOCS make the alliance a decision, or only a bigger version of the same one?

Paired A/B, same shape as run_objective_ab.py: identical seed AND identical persona->slot assignment in
both arms, only `--blocs` differs. Pairing cancels the start-slot confound for the ARM comparison
(BALANCE §17a); the cyclic persona rotations control it for anything said about personas.

⚠ Why the metrics here are COARSE, unlike every other run in this series. Four runs in a row (#115, #117,
#123) measured per-decision rates and watched the fix shrink its own denominator until the crosstab had no
power left. The bloc question does not need per-decision rates: it asks whether alliances behave
differently in aggregate — how many form, how long they hold, how often they break, how the game ends.
Those denominators are games and pacts, and they do not collapse when the prompt changes.

Run with `--allied-victory=1`: a bloc's payoff IS the shared win, so switching it off would test the
module in the one setting where it has least to offer.
"""
import subprocess, json, os, time, shutil, sys, urllib.request

# ⚠ A suspended machine kills the llama server, and the engine then falls back to the HEURISTIC AI for
# every turn — quietly, one push_warning per turn, while the run keeps going and the games keep landing in
# the manifest looking exactly like LLM games. It happened on 2026-08-03 and cost s43-blocs (53 % of its
# decisions heuristic) plus five and a half hours. The earlier incident (see the notes on run_progress.py)
# only distorted TIMING; this one silently swapped the thing being measured.
#
# So both ends are guarded: refuse to START a game when the decision server is unreachable, and refuse to
# RECORD one that fell back. A contaminated game is worse than a missing one — a gap is visible.
FALLBACK_TOLERANCE = float(os.environ.get("FALLBACK_TOLERANCE", "0.02"))


def _server_up(url, timeout=5):
    try:
        with urllib.request.urlopen(url, timeout=timeout) as r:
            return r.status == 200
    except Exception:
        return False


def _require_servers():
    for port in (8001, 8002):
        if not _server_up("http://127.0.0.1:%d/health" % port):
            sys.exit("ABORT: llama server on :%d is not answering. Start it and re-run — the manifest "
                     "makes this resumable, finished games are skipped." % port)


def _fallback_rate(xdg):
    f = xdg + "/godot/app_userdata/Weltraumschlacht/llm_eval.jsonl"
    n = fb = 0
    if not os.path.exists(f):
        return 1.0, 0, 0
    for line in open(f, encoding="utf-8", errors="replace"):
        if not line.strip():
            continue
        try:
            d = json.loads(line)
        except Exception:
            continue
        n += 1
        fb += 1 if d.get("fallback") else 0
    return (fb / n if n else 1.0), fb, n

SC = "/tmp/claude-1000/-home-chrbayer-wrs/5b96bf16-1e2f-4c39-88e8-f40f7157e680/scratchpad"
BASE = SC + "/" + os.environ.get("RUN_TAG", "blocs-ab")
BIN = os.environ.get("WRS_SIM_BIN", "/home/chrbayer/wrs/exports/wrs_sim_blocs")
PERSONAS = ["warlord", "merchant", "warden", "opportunist"]
PLAYERS = int(os.environ.get("PLAYERS", "4"))
# With more slots than personas one persona necessarily repeats. Build the slot list to LENGTH = PLAYERS by
# cycling the four, then rotate THAT list per seed: every slot then sees every list position exactly once
# across PLAYERS seeds, so the duplicate is spread evenly instead of sitting in one slot all run.
SLOTS = [PERSONAS[i % len(PERSONAS)] for i in range(PLAYERS)]
SEEDS = [int(x) for x in os.environ.get("SEEDS", ",".join(str(42 + i) for i in range(PLAYERS))).split(",")]
# ToDo #130: ARMS=blocs runs the bloc arm only. The ablation control needs no pairwise arm — with
# blocs off there are no admissions to count, so that half would cost hours and answer nothing.
_ALL = [("blocs", "1"), ("pairs", "0")]
_want = os.environ.get("ARMS", "")
ARMS = [a for a in _ALL if a[0] in _want.split(",")] if _want else _ALL
MAXT = int(os.environ.get("MAXT", "60"))
MAP = "small"

os.makedirs(BASE, exist_ok=True)
manifest_path = BASE + "/manifest.json"
manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else []
done = {(m["seed"], m["arm"]) for m in manifest}

for i, seed in enumerate(SEEDS):
    rot = SLOTS[i % PLAYERS:] + SLOTS[:i % PLAYERS]   # cyclic: each slot sees each list position once
    tactics = ",".join("LLM:" + p for p in rot)
    for arm, flag in ARMS:
        if (seed, arm) in done:
            print("skip s%d/%s (done)" % (seed, arm), flush=True)
            continue
        tag = "s%d-%s" % (seed, arm)
        out = "%s/%s" % (BASE, tag)
        xdg = "%s/xdg/%s" % (BASE, tag)
        os.makedirs(xdg + "/godot/app_userdata/Weltraumschlacht", exist_ok=True)
        env = dict(os.environ, XDG_DATA_HOME=xdg)
        t0 = time.time()
        _require_servers()
        print("=== %s  slots=%s ===" % (tag, rot), flush=True)
        subprocess.run([BIN, "--headless", "--", "--sim", "--players=%d" % PLAYERS,
                        "--tactics=" + tactics, "--games=1", "--map=" + MAP,
                        "--seed=%d" % seed, "--max-turns=%d" % MAXT, "--victory=dom60",
                        "--allied-victory=1", "--blocs=" + flag, "--out=" + out],
                       env=env, check=False)
        rate, fb, ndec = _fallback_rate(xdg)
        if rate > FALLBACK_TOLERANCE:
            shutil.rmtree(out, ignore_errors=True)
            shutil.rmtree(xdg, ignore_errors=True)
            json.dump(manifest, open(manifest_path, "w"), indent=1)
            sys.exit("ABORT: %s fell back to the heuristic on %d of %d decisions (%.0f%%) — discarded, "
                     "not recorded. The decision server most likely died mid-game (a machine suspend does "
                     "it). Restart it and re-run; the %d finished games are skipped."
                     % (tag, fb, ndec, 100 * rate, len(manifest)))
        manifest.append({"seed": seed, "arm": arm, "blocs": flag == "1", "slot_persona": rot,
                         "players": PLAYERS, "fallbacks": fb, "decisions": ndec,
                         "out": out, "xdg": xdg, "max_turns": MAXT, "map": MAP,
                         "secs": round(time.time() - t0, 1)})
        json.dump(manifest, open(manifest_path, "w"), indent=1)
        print("--- %s done in %.1f min (%d decisions, %d fallbacks) ---"
              % (tag, (time.time() - t0) / 60.0, ndec, fb), flush=True)
print("BLOCS_AB_ALL_DONE", flush=True)
