#!/usr/bin/env python3
"""
FUT-37 — LLM AI Eval-Log Analyser
Reads the JSONL eval log written by LlmAiController (one record per LLM turn,
LlmConfig.EVAL_LOG_PATH = user://llm_eval.jsonl) and prints aggregated stats:
fallback rate, latency, accepted/dropped order counts (illegal-order signal),
and the distribution of Stage-1 doctrine choices.

Usage:
    python3 analyze_llm_log.py llm_eval.jsonl [more.jsonl ...]
    python3 analyze_llm_log.py llm_eval.jsonl --player 1
    python3 analyze_llm_log.py llm_eval.jsonl --persona opportunist

The log lives in Godot's user data dir, e.g.
    ~/.local/share/godot/app_userdata/Weltraumschlacht/llm_eval.jsonl
"""

import sys
import json
import argparse
from collections import Counter, defaultdict

CATS = ("attacks", "expansions", "reinforce", "production")


def load(paths):
    recs = []
    for path in paths:
        with open(path) as f:
            for line in f:
                line = line.strip()
                if not line:
                    continue
                try:
                    recs.append(json.loads(line))
                except json.JSONDecodeError as e:
                    print(f"WARN: bad line in {path}: {e}", file=sys.stderr)
    return recs


def pct(n, d):
    return f"{100.0 * n / d:.1f}%" if d else "n/a"


def mean(xs):
    return sum(xs) / len(xs) if xs else 0.0


def analyse(recs):
    if not recs:
        print("no records")
        return
    n = len(recs)
    fallbacks = [r for r in recs if r.get("fallback")]
    ok = [r for r in recs if not r.get("fallback")]

    print(f"== LLM eval — {n} turn-records ==")
    print(f"Players:  {sorted({r.get('player') for r in recs})}")
    print(f"Personas: {sorted({r.get('persona') for r in recs})}")
    print(f"Turns:    {min(r.get('turn', 0) for r in recs)}..{max(r.get('turn', 0) for r in recs)}")
    print()

    # Fallbacks (the headline reliability number).
    print(f"Fallbacks: {len(fallbacks)}/{n} ({pct(len(fallbacks), n)})")
    if fallbacks:
        for reason, c in Counter(r.get("fallback_reason", "?") for r in fallbacks).most_common():
            print(f"  - {reason}: {c}")
    grammared = sum(1 for r in recs if r.get("grammar"))
    if grammared:
        print(f"Orders via GBNF grammar instance: {grammared}/{n}")
    print()

    # Latency.
    s1 = [r["stage1_ms"] for r in recs if "stage1_ms" in r]
    s2 = [r["stage2_ms"] for r in recs if "stage2_ms" in r]
    if s1 or s2:
        print("Latency (ms):")
        if s1:
            print(f"  Stage 1 doctrine: mean {mean(s1):.0f}  max {max(s1)}")
        if s2:
            print(f"  Stage 2 orders:   mean {mean(s2):.0f}  max {max(s2)}")
        print(f"  Per turn (sum):   mean {mean([a + b for a, b in zip(s1, s2)]) if s1 and s2 else 0:.0f}")
        print()

    # Transport / size — to correlate connection drops with prompt growth.
    pc = [r["prompt_chars"] for r in recs if "prompt_chars" in r]
    if pc:
        print(f"Prompt size (chars): mean {mean(pc):.0f}  max {max(pc)}  (grows with the empire)")
    calls = [c for r in recs for c in (r.get("calls") or [])]
    if calls:
        status = Counter(c.get("status") for c in calls)
        print(f"HTTP calls: {len(calls)}  status counts: " + ", ".join(f"{k}:{v}" for k, v in sorted(status.items(), key=lambda x: str(x[0]))))
        bad = [c for c in calls if c.get("status") != 200]
        if bad:
            req = [c.get("req_bytes", 0) for c in bad]
            ok_req = [c.get("req_bytes", 0) for c in calls if c.get("status") == 200] or [0]
            note = " -> bigger requests fail more" if mean(req) > mean(ok_req) * 1.1 else ""
            print(f"  non-200 calls: {len(bad)} (req bytes: failing mean {mean(req):.0f} vs OK {mean(ok_req):.0f}){note}")
            for st, c in Counter((c.get("stage"), c.get("status")) for c in bad).most_common():
                print(f"    {st[0]} status {st[1]}: {c}")
        rb = [c.get("resp_bytes", 0) for c in calls if c.get("status") == 200]
        if rb:
            print(f"  response bytes (200): mean {mean(rb):.0f}  max {max(rb)}")
    print()

    # Doctrine distribution (Stage 1 quality / variety).
    parsed = [r for r in ok if r.get("doctrine_parsed")]
    print(f"Doctrine parsed: {len(parsed)}/{len(ok)} of non-fallback turns ({pct(len(parsed), len(ok))})")
    if parsed:
        for field in ("posture", "production_stance"):
            dist = Counter(r["doctrine"].get(field, "?") for r in parsed)
            print(f"  {field}: " + ", ".join(f"{k}={v}" for k, v in dist.most_common()))
    print()

    # Order acceptance (the model-quality signal): proposed vs dropped per category.
    prop = defaultdict(int)
    drop = defaultdict(int)
    for r in ok:
        o = r.get("orders") or {}
        for c in CATS:
            prop[c] += (o.get("proposed") or {}).get(c, 0)
            drop[c] += (o.get("dropped") or {}).get(c, 0)
    tot_p = sum(prop.values())
    tot_d = sum(drop.values())
    print("Orders proposed → dropped (illegal/redundant):")
    for c in CATS:
        print(f"  {c:11s} proposed {prop[c]:4d}  dropped {drop[c]:4d}  ({pct(drop[c], prop[c])})")
    print(f"  {'TOTAL':11s} proposed {tot_p:4d}  dropped {tot_d:4d}  ({pct(tot_d, tot_p)} illegal)")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("paths", nargs="+", help="llm_eval.jsonl file(s)")
    ap.add_argument("--player", type=int, help="only this player id")
    ap.add_argument("--persona", help="only this persona")
    args = ap.parse_args()
    recs = load(args.paths)
    if args.player is not None:
        recs = [r for r in recs if r.get("player") == args.player]
    if args.persona:
        recs = [r for r in recs if r.get("persona") == args.persona]
    analyse(recs)


if __name__ == "__main__":
    main()
