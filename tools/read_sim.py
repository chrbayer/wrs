#!/usr/bin/env python3
"""Render an LLM sim run in human-readable form — the CHATS, diplomacy, doctrine
and outcome per game — so you can judge message *content*, not just frequency.

Usage:
    tools/read_sim.py <llm_eval.jsonl> [games.jsonl] [--reasons] [--game N]

  <llm_eval.jsonl>  the per-turn LLM eval log
                    (…/app_userdata/Weltraumschlacht/llm_eval.jsonl under the run's XDG_DATA_HOME)
  [games.jsonl]     optional: the run's games.jsonl (adds outcomes + eliminations)
  --reasons         also print each acting player's one-line doctrine reason
  --game N          only render game N (1-based)
"""
import json, sys, re

def load(p):
    return [json.loads(l) for l in open(p) if l.strip()]

# Mirror the in-game chat dedup (main.gd _chat_norm/_chat_is_duplicate): ids/numbers -> #, so repetition
# and id-swapped parroting collapse. Lets the transcript show what is actually DELIVERED, not just proposed.
def _norm(t):
    s = re.sub(r'[a-z]?[0-9]+', '#', t.lower())
    return re.sub(r'[^a-z#]+', ' ', s).strip()

# Word-level longest common substring — mirrors main.gd _chat_common_run (near-duplicate detection).
def _common_run(a, b):
    wa, wb = a.split(), b.split()
    if not wa or not wb:
        return 0
    best = 0
    prev = [0] * len(wb)
    for i in range(len(wa)):
        cur = [0] * len(wb)
        for j in range(len(wb)):
            if wa[i] == wb[j]:
                cur[j] = (prev[j-1] if j > 0 else 0) + 1
                best = max(best, cur[j])
        prev = cur
    return best

CHAT_DUP_MIN_RUN = 6

def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = [a for a in sys.argv[1:] if a.startswith("--")]
    if not args:
        print(__doc__); sys.exit(1)
    rows = load(args[0])
    games_data = load(args[1]) if len(args) > 1 else []
    show_reasons = "--reasons" in opts
    only_game = None
    for o in opts:
        if o.startswith("--game"):
            only_game = int(o.split("=")[-1]) if "=" in o else int(opts[opts.index(o)+0].split()[-1])
    # simpler --game N as two tokens:
    if "--game" in sys.argv:
        try: only_game = int(sys.argv[sys.argv.index("--game")+1])
        except Exception: pass

    # pid -> persona (fixed within a run)
    persona = {}
    for r in rows:
        persona.setdefault(int(r.get("player", -1)), r.get("persona", "?"))
    def who(pid):
        try:
            pid = int(pid)
        except (ValueError, TypeError):
            return str(pid)
        return f"{persona.get(pid,'?')}(p{pid})"

    # Segment eval rows into games by turn reset.
    games, cur, prev = [], [], 0
    for r in rows:
        t = int(r.get("turn", 0))
        if t < prev and cur:
            games.append(cur); cur = []
        cur.append(r); prev = t
    if cur: games.append(cur)

    def dip_str(a):
        t = a.get("type", "?"); i = a.get("id", "?")
        if t == "negotiate":
            extra = ""
            for k in ("offer_f","offer_b","demand_f","demand_b"):
                if a.get(k): extra += f" {k}={a[k]}"
            return f"propose ALLIANCE with {who(i)}{extra}"
        if t == "approve":   return f"ACCEPT offer {i}"
        if t == "cancel":    return f"decline offer {i}"
        if t == "terminate": return f"*** BETRAY / terminate alliance {i} ***"
        return f"{t} {i}"

    for gi, g in enumerate(games, 1):
        if only_game and gi != only_game:
            continue
        out = games_data[gi-1] if gi-1 < len(games_data) else None
        print(f"\n{'═'*70}\n  GAME {gi}" + (f"  (seed {out.get('seed')})" if out else "") + f"\n{'═'*70}")
        last_target = {}
        delivered = []   # (turn, sender, recipient, norm) — for the dedup mirror
        n_prop = n_deliv = 0
        for r in g:
            t = int(r.get("turn", 0)); pid = int(r.get("player", -1))
            doc = r.get("doctrine", {}) or {}
            # target shift
            tgt = doc.get("primary_target_owner", None)
            if tgt is not None and int(tgt) >= 0 and last_target.get(pid) != tgt:
                last_target[pid] = tgt
                print(f"  T{t:<3} {who(pid):<16} → now targets {who(tgt)}  [{doc.get('posture','?')}]")
            if show_reasons and doc.get("reason"):
                print(f"  T{t:<3} {who(pid):<16} · {doc.get('reason')}")
            for a in (r.get("diplomacy") or []):
                print(f"  T{t:<3} {who(pid):<16} ⚑ {dip_str(a)}")
            ch = r.get("chat")
            if ch and ch.get("text"):
                n_prop += 1
                to = int(ch.get("recipient_id", -1))
                nrm = _norm(ch["text"])
                wc = len(nrm.split())
                def _is_dup(d):
                    if t - d[0] > 15 or not ((d[1] == pid and d[2] == to) or d[2] == pid):
                        return False  # not within window / not same-pair or parrot
                    if d[3] == nrm:
                        return True   # exact normalized match
                    if wc >= CHAT_DUP_MIN_RUN:  # near-duplicate: long shared phrase
                        run = _common_run(nrm, d[3])
                        return run >= CHAT_DUP_MIN_RUN and run * 2 >= min(wc, len(d[3].split()))
                    return False
                dup = len(nrm) >= 4 and any(_is_dup(d) for d in delivered)
                dst = "ALL (broadcast)" if to < 0 else who(to)
                # Chat-text offload (FUT-37): when llama authored the line, qwen's original draft is kept as
                # "intent" — show it so you can judge the prose model's rewrite against the intent.
                intent = ch.get("intent", "")
                auth = (" [llama]" if ch.get("authored_big") else " [qwen-authored]") if ch.get("authored") else ""
                if dup:
                    print(f"  T{t:<3} ⨯ [DROPPED dup] {who(pid)} → {dst}: \"{ch['text']}\"")
                else:
                    n_deliv += 1
                    delivered.append((t, pid, to, nrm))
                    print(f"  T{t:<3} 💬 {who(pid):<14} → {dst}{auth}: \"{ch['text']}\"")
                    if intent and _norm(intent) != nrm:
                        print(f"       ↳ intent: \"{intent}\"")
        print(f"  … chat: {n_deliv} delivered / {n_prop} proposed (dedup dropped {n_prop-n_deliv})")
        if out:
            elim = out.get("elimination_turns") or []
            e = ", ".join(f"{who(i)} T{elim[i]}" for i in range(len(elim)) if elim[i] >= 0)
            w = out.get("winner", -1)
            res = f"{who(w)} WINS" if isinstance(w,int) and w>=0 else "TIMEOUT / draw"
            print(f"  {'─'*66}\n  → {res} at T{out.get('turns','?')}" + (f"  (eliminated: {e})" if e else ""))

if __name__ == "__main__":
    main()
