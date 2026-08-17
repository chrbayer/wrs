#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""ToDo #173 — REPLAYS THE SAME SHORT GAME TWICE and asks whether the LLM answered identically.

`LlmConfig.SAMPLING_SEED` sends a per-(game, turn, player, call) sampler seed. That the SERVER honours a
seed is easy to show with two curl calls; that a whole GAME replays is not, and it is the only claim that
matters — every LLM measurement in this project has been unpaired for want of it (#172 voided its own
before/after half; #174/#175 could only be read as "stark or nothing").

⚠ This is a CHECK, not a proof of determinism in general. It exercises one map, one persona set and a
handful of turns. What it can do is catch the realistic failure modes: the seed not reaching the server,
`cache_prompt`/KV reuse perturbing the numerics, or the game itself diverging for reasons of its own.

⚠ Needs a live llama-server on :8001 and a quiet machine (single slot). Therefore NOT part of
`run_checks.sh`, which must run anywhere.

Usage:  python3 tools/check_llm_determinism.py [--turns=12] [--seed=42]
"""
import subprocess, os, sys, re, glob, shutil, json, urllib.request

PROJ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.environ.get("WRS_SIM_BIN", PROJ + "/exports/wrs_sim")
BASE = os.environ.get("OUT_BASE", os.path.expanduser("~/wrs-sim/determinism-173"))
TURNS = 12
SEED = 42
for a in sys.argv[1:]:
    if a.startswith("--turns="):
        TURNS = int(a.split("=")[1])
    elif a.startswith("--seed="):
        SEED = int(a.split("=")[1])

HDR = re.compile(r"===== turn (\d+) player (\d+) STAGE1 RESPONSE @ [^=]*=====")
ENDPOINT = os.environ.get("WRS_LLM_ENDPOINT", "http://127.0.0.1:8001/v1/chat/completions")


def prime():
    """Put the server's prompt cache into the SAME state before each run.

    ⚠ This is the whole reason the first version of this check failed. A seed makes one request
    reproducible only if its predecessors were the same: llama.cpp reuses the KV cache of whatever it
    answered last, and a partially-reused prefix produces slightly different logits — invisible under
    greedy decoding, decisive at temperature 0.7. Measured directly: same seed and same history →
    identical output; same seed with ONE unrelated request in between → different output; greedy with
    the same interruption → identical, which is what proves the effect is in the sampling and not in
    the arithmetic.

    Run B therefore started with run A's entire game in the cache while run A had started with
    something else. One fixed warm-up request before each run makes the immediate predecessor the same.
    ⚠ MEASURED: priming is NOT enough. The cache holds far more than the last request, so one warm-up
    does not equalise the state. The slot-erase route is what would, and this server answers it with
    501 — it needs `--slot-save-path <dir>` at launch. Until then the only reliable recipe is to
    restart llama-server between arms."""
    try:
        req = urllib.request.Request(ENDPOINT.split("/v1/")[0] + "/slots/0?action=erase", data=b"",
                                     headers={"Content-Type": "application/json"})
        urllib.request.urlopen(req, timeout=30).read()
        print("  (slot cache erased)", flush=True)
        return
    except Exception:
        print("  (no slot-erase route — start llama-server with --slot-save-path to enable it;"
              " falling back to a warm-up, which is known NOT to be sufficient)", flush=True)
    body = json.dumps({"model": "qwen-moe", "temperature": 0.0, "seed": 1, "max_tokens": 8,
                       "cache_prompt": True,
                       "messages": [{"role": "user", "content": "warm up: reply with the word ready."}]})
    try:
        req = urllib.request.Request(ENDPOINT, data=body.encode(),
                                     headers={"Content-Type": "application/json"})
        urllib.request.urlopen(req, timeout=120).read()
    except Exception as e:
        print("  (priming failed: %s)" % e, flush=True)


def run(tag):
    out = "%s/%s" % (BASE, tag)
    xdg = "%s/xdg/%s" % (BASE, tag)
    shutil.rmtree(out, ignore_errors=True)
    shutil.rmtree(xdg, ignore_errors=True)
    os.makedirs(xdg + "/godot/app_userdata/Weltraumschlacht", exist_ok=True)
    os.makedirs(out, exist_ok=True)
    env = dict(os.environ, XDG_DATA_HOME=xdg)
    subprocess.run([BIN, "--headless", "--", "--sim", "--players=4",
                    "--tactics=LLM:warlord,LLM:merchant,balanced,fortress", "--games=1",
                    "--map=small", "--seed=%d" % SEED, "--max-turns=%d" % TURNS,
                    "--victory=dom60", "--allied-victory=1", "--heuristic-diplomacy=1",
                    "--out=" + out], cwd=PROJ, env=env, check=False)
    return xdg


def responses(xdg):
    """(turn, player) -> raw Stage-1 body. Later blocks would overwrite earlier ones, but a single game
    writes each key once — an overwrite here would itself be a finding."""
    path = glob.glob(xdg + "/godot/app_userdata/Weltraumschlacht/llm_log.txt")
    if not path:
        return {}
    txt = open(path[0], errors="replace").read()
    hits = list(HDR.finditer(txt))
    out = {}
    for i, h in enumerate(hits):
        body = txt[h.end(): hits[i + 1].start() if i + 1 < len(hits) else len(txt)]
        out[(int(h.group(1)), int(h.group(2)))] = body.strip()
    return out


print("run A ...", flush=True)
prime()
a = responses(run("runA"))
print("run B ...", flush=True)
prime()
b = responses(run("runB"))

print("\n%d decisions in A, %d in B" % (len(a), len(b)))
only_a = sorted(set(a) - set(b))
only_b = sorted(set(b) - set(a))
shared = sorted(set(a) & set(b))
same = [k for k in shared if a[k] == b[k]]
diff = [k for k in shared if a[k] != b[k]]

print("shared decisions: %d   identical: %d   differing: %d" % (len(shared), len(same), len(diff)))
if only_a or only_b:
    print("⚠ only in A: %s" % only_a[:10])
    print("⚠ only in B: %s" % only_b[:10])

# ⚠ The FIRST divergence is the informative one — everything after it is downstream of a different board
# and would be different even under a perfect sampler.
if diff:
    k = min(diff)
    print("\nfirst divergence at turn %d, player %d:" % k)
    print("  A: %s" % a[k][:300].replace("\n", " "))
    print("  B: %s" % b[k][:300].replace("\n", " "))

ok = not diff and not only_a and not only_b and len(shared) > 0
print("\nRESULT %s — %s" % ("PASS" if ok else "FAIL",
      "the game replays identically" if ok else "the replay diverges (see above)"))
sys.exit(0 if ok else 1)
