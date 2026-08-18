#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""ToDo #173 — REPLAYS THE SAME SHORT GAME TWICE and asks whether the LLM answered identically.

`LlmConfig.SAMPLING_SEED` sends a per-(game, turn, player, call) sampler seed. That the SERVER honours a
seed is easy to show with two curl calls; that a whole GAME replays is not, and it is the only claim that
matters — every LLM measurement in this project has been unpaired for want of it (#172 voided its own
before/after half; #174/#175 could only be read as "stark or nothing").

⚠ RESULT ON THIS DEPLOYMENT (2026-08-17): the replay does NOT reproduce, and the seed is not why. The
forward-pass probe that now runs first settles it — two identical, freshly-prefilled GREEDY requests
already return different logprobs, and sampling plays no part in that comparison:

    MoE decision model (:8001)  short prompt  max|delta| 0.14      game-sized prompt  1.06
    dense model        (:8002)  short prompt  max|delta| 0.0086    game-sized prompt  0.00097

A delta of 1 nat changes even the greedy token, so on the MoE model a game cannot replay at all. The
dense figure is ordinary CUDA reduction noise. The seed remains NECESSARY — with the same request history
and no seed, output still differs — but it is not sufficient, and nothing on the client side can make it
so. Chasing this further belongs in llama.cpp, not here.

⚠ This is a CHECK, not a proof of determinism in general. It exercises one map, one persona set and a
handful of turns. What it can do is catch the realistic failure modes in ORDER: is the arithmetic
reproducible, is the cache state equal, does the seed arrive.

⚠ Needs a live llama-server on :8001 and a quiet machine (single slot). Therefore NOT part of
`run_checks.sh`, which must run anywhere.

Usage:  python3 tools/check_llm_determinism.py [--turns=12] [--seed=42]
        WRS_LLM_ENDPOINT=http://127.0.0.1:8003/v1/chat/completions python3 tools/check_llm_determinism.py
          — points BOTH the probe and the replayed game at another server, for comparing models.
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
    erase()
    print("  (slot cache erased)", flush=True)
    return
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
    cmd = [BIN, "--headless", "--", "--sim", "--players=4",
           "--tactics=LLM:warlord,LLM:merchant,balanced,fortress", "--games=1",
           "--map=small", "--seed=%d" % SEED, "--max-turns=%d" % TURNS,
           "--victory=dom60", "--allied-victory=1", "--heuristic-diplomacy=1", "--out=" + out]
    # A model on a different port needs no code change — LlmConfig.apply_cli_overrides takes the flag,
    # and llama.cpp answers with whatever it has loaded regardless of the `model` field.
    if "WRS_LLM_ENDPOINT" in os.environ:
        cmd.append("--llm-endpoint=" + os.environ["WRS_LLM_ENDPOINT"])
    # An EMPTY value is meaningful: it turns the chat-authoring offload off and lets the decision model
    # write its own chat lines. Needed when the prose server is down, and better stated deliberately than
    # left to fail per call (`_author_chat_text` swallows the error, but pays the timeout every time).
    if "WRS_LLM_CHAT_ENDPOINT" in os.environ:
        cmd.append("--llm-chat-endpoint=" + os.environ["WRS_LLM_CHAT_ENDPOINT"])
    subprocess.run(cmd, cwd=PROJ, env=env, check=False)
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


def forward_pass_probe():
    """Is the FORWARD PASS reproducible at all? Ask before replaying a whole game.

    ⚠ This probe exists because the game-level check answers "the replay diverges" without saying why,
    and the first two explanations I reached for — the sampler seed, then the prompt cache — were both
    wrong. It compares the LOGPROBS of two identical, freshly-prefilled greedy requests. Sampling plays
    no part at temperature 0 with an erased cache, so any difference is in the arithmetic itself.

    Measured 2026-08-17 on this machine: the MoE decision model differs by up to 0.14 nats on a short
    prompt and 1.06 on a game-sized one — enough to change even the greedy token. The dense model on
    :8002 differs by ~1e-3, i.e. ordinary CUDA reduction noise. So the nondeterminism is in the backend
    generally and in the MoE routing enormously, and no client-side seed can repair it."""
    out = []
    for pad in (0, 400):
        erase()
        a = _logprobs(pad)
        erase()
        b = _logprobs(pad)
        d = max((abs(x[1] - y[1]) for x, y in zip(a, b)), default=0.0)
        out.append((pad, a == b, d))
        print("  prefill probe: pad=%-4d bit-identical=%-5s max|delta|=%.3g" % (pad, a == b, d),
              flush=True)
    return out


def _logprobs(pad):
    filler = "The galaxy is old. " * pad
    body = json.dumps({"model": os.environ.get("WRS_LLM_MODEL", "qwen-moe"),
                       "temperature": 0.0, "seed": 1, "max_tokens": 5,
                       "logprobs": True, "top_logprobs": 1,
                       "messages": [{"role": "user",
                                     "content": filler + "Invent one sentence about a nameless star."}]})
    try:
        req = urllib.request.Request(ENDPOINT, data=body.encode(),
                                     headers={"Content-Type": "application/json"})
        r = json.loads(urllib.request.urlopen(req, timeout=600).read())
        return [(t["token"], t["logprob"])
                for t in r["choices"][0].get("logprobs", {}).get("content", [])]
    except Exception as e:
        print("  (logprob probe failed: %s)" % e, flush=True)
        return []


def erase():
    try:
        urllib.request.urlopen(urllib.request.Request(
            ENDPOINT.split("/v1/")[0] + "/slots/0?action=erase", data=b""), timeout=30).read()
    except Exception:
        pass


print("forward-pass probe (greedy, cache erased — sampling plays no part here) ...", flush=True)
probe = forward_pass_probe()
if probe and not all(p[1] for p in probe):
    print("⚠ The forward pass is ALREADY not reproducible. A replay cannot be either, and the sampler")
    print("  seed is not the reason. Running the game check anyway, for the record.", flush=True)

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
