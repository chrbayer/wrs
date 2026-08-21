#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""ToDo #181 — VERGLEICH DER ENTSCHEIDUNGSQUALITÄT ZWISCHEN MODELLEN, ohne eine einzige Partie.

    python3 tools/decision_ab.py extract --n=40 --out=<datei.json>
    WRS_LLM_ENDPOINT=http://127.0.0.1:8001/v1/chat/completions \
      python3 tools/decision_ab.py run --set=<datei.json> --label=qwen-moe --reps=3

**Warum ohne Partien.** Jeder bisherige LLM-Vergleich in diesem Projekt war ein Achtpartien-Lauf über
5–28 Stunden — ungepaart, weil das Modell nichtdeterministisch ist (#173), und darum nur bei krassen
Unterschieden lesbar. Hier wird statt dessen ein FESTER Satz archivierter Stage-1-Anfragen jedem Modell
identisch vorgelegt. Damit ist der Vergleich auf dem BRETT gepaart, und die Kosten fallen von Stunden je
Partie auf Sekunden je Entscheidung.

**⚠ Was es NICHT misst: die Folgen.** Eine Entscheidung, die für sich gut aussieht, kann sich im Spiel als
schlecht erweisen; umgekehrt kann eine unscheinbare die richtige sein. Gemessen wird die Entscheidung,
nicht ihr Ergebnis — und das ist der bewusste Tausch gegen ein Instrument, das bei n=8 Partien ohnehin
nichts trägt (#170: ein Vorzeichentest braucht dort 6:0 für p=0,031).

**⚠ Die Grammatik ist absichtlich die PERMISSIVE.** Im Spiel bindet `_diplo_rules` jeden Aktionstyp an die
diesmal legalen ids, damit eine falsche Paarung unerreichbar ist (LM-41). Genau das würde hier einen
Qualitätsunterschied VERSTECKEN: mit der zustandsfreien Grammatik darf jedes Modell eine beliebige id
nennen, und wie diszipliniert es dabei ist, wird messbar (das war #109s Befund). Alle Arme bekommen
dieselbe, im Prompt-Satz mitgespeicherte Grammatik.

**⚠ Der Cache wird vor JEDEM Aufruf geleert.** Sonst hängt die Antwort davon ab, was der Server zuvor
beantwortet hat (#173) — und die Reihenfolge der Prompts wäre eine verdeckte Variable.

**VORAB FESTGELEGTE FRAGEN** (Auswertung: tools/analyze_decision_ab.py):
  1. ANTWORTVIELFALT — wie viele der `reps` Wiederholungen sind identisch?
     ⚠ Das ist NICHT die Reproduktionsrate: die Wiederholungen laufen mit VERSCHIEDENEN Seeds
     (`1000 + rep`), sind also verschiedene Stichproben desselben Bretts. Gemessen wird, wie stark ein
     Modell auf demselben Brett streut. Für die Reproduktionsrate (#173) braucht es denselben Seed —
     dafür `--fixed-seed=N`.
  2. FORMALE GÜLTIGKEIT — parsebares JSON, Pflichtfelder da, genannte ids im Optionsblock vorhanden.
  3. ZITATQUOTE — nennt `reason` die vorgerechneten Größen (estDef / CAN-TAKE / size>= / hit-me /
     frees / keeps)? Vergleichswert aus #115: 0 % → 5,1 %, als der Fakt an die Option wanderte.
  4. DIPLOMATIE-BETEILIGUNG — Anteil `seek_ally: true`, Anteil Züge mit Aktion, und die #180-Widersprüche
     (`negotiate`, während `seek_ally` false ist — wird vom Parser verworfen).
  5. TERM-ARGUMENTE (§7.9) — wo eine Laufzeit gesetzt ist: wird sie BEGRÜNDET oder nur gesetzt?
  6. ZUGGÜTE (Stufe 2), gegen die Vorberechnung, die im Prompt selbst steht — über die 40 Bretter
     522x `too-strong` und 59x `CAN-TAKE`, dazu je Quelle `deploys F<n>` und je Ziel `estDef<N>`:
       · Angriff auf ein als `too-strong` markiertes Ziel      -> Verschwendung
       · Summe der eingesetzten Kraft gegen `estDef` x 1,5     -> Unterdeckung
       · ein `CAN-TAKE`-Ziel stand da und wurde ignoriert      -> verpasste Gelegenheit
       · Quelle nicht in den Optionen / Ziel ein Verbündeter   -> Illegalität
     ⚠ Das ist NICHT strategische Güte, sondern Übereinstimmung mit der EIGENEN Vorberechnung des
     Spiels. Ein „verschwenderischer" Angriff kann ein sinnvolles Opfer sein. Sauber getroffen wird
     SYSTEMATISCHE Verschwendung — und genau die erwartet man bei einem Modell, das die vorgerechneten
     Zahlen nie zitiert (llama3.3: 0 von 87).
"""
import json
import os, re, sys, glob, random, time, urllib.request

PROJ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MARK = re.compile(r"^===== turn (\d+) player (\d+)(?: \[(\w+)\])? STAGE1 @ [^=]*=====$", re.M)
END = re.compile(r"^===== ", re.M)


def _block(txt, key, kind):
    """Der Rumpf des Blocks `kind` fuer (Runde, Spieler) — oder "" wenn es ihn nicht gibt."""
    pat = re.compile(r"^===== turn %d player %d(?: \[\w+\])? %s @ [^=]*=====$"
                     % (key[0], key[1], kind), re.M)
    m = pat.search(txt)
    if not m:
        return ""
    e = END.search(txt, m.end())
    return txt[m.end():e.start() if e else len(txt)].strip()


def _arg(name, default=None):
    for a in sys.argv[2:]:
        if a.startswith("--%s=" % name):
            return a.split("=", 1)[1]
    return default


def extract():
    """Sammelt Stage-1-Anfragen aus den Archiven zu einem festen Satz.

    ⚠ Aus MEHREREN Archiven und nach Quelle ausbalanciert: die Bretter eines Laufs sind von dem Modell
    geformt, das ihn gespielt hat. Nur aus MoE-Partien zu ziehen hieße, jedes andere Modell auf fremdem
    Terrain zu prüfen — ein Vorteil für das MoE, den man erst hinterher bemerkt.
    ⚠ Nur Züge MIT Diplomatie-Optionen, sonst sind die Fragen 4 und 5 vakuum-leer.
    """
    n = int(_arg("n", "40"))
    out = _arg("out", PROJ + "/docs/sim-runs/decision-ab-181/prompts.json")
    sources = (_arg("sources") or
               "~/wrs-sim/mixed175/xdg/*,~/wrs-sim/qwen38-probe/xdg/*").split(",")
    rng = random.Random(int(_arg("seed", "42")))
    pool = {}
    for pat in sources:
        for d in sorted(glob.glob(os.path.expanduser(pat.strip()))):
            f = d + "/godot/app_userdata/Weltraumschlacht/llm_log.txt"
            if not os.path.exists(f):
                continue
            txt = open(f, errors="replace").read()
            src = os.path.basename(os.path.dirname(os.path.dirname(pat.strip()))) or d
            for m in MARK.finditer(txt):
                e = END.search(txt, m.end())
                body = txt[m.end():e.start() if e else len(txt)]
                if "DIPLOMACY OPTIONS" not in body or "none available this turn" in body:
                    continue
                if "[system]" not in body or "[user]" not in body:
                    continue
                sysmsg = body.split("[system]", 1)[1].split("[user]", 1)[0].strip()
                usermsg = body.split("[user]", 1)[1].strip()
                # ⚠ Fuer Stufe 2 zusaetzlich die ARCHIVIERTE Doktrin und die angehaengte Anweisung.
                # Die Kette [system, user, Doktrin, Stage-2-Anweisung] ist damit vollstaendig, und weil
                # ALLE Modelle dieselbe Doktrin vorgelegt bekommen, misst der Vergleich die AUSFUEHRUNG
                # statt Doktrin und Ausfuehrung vermischt.
                key = (int(m.group(1)), int(m.group(2)))
                pool.setdefault(src, []).append(
                    {"src": src, "dir": os.path.basename(d), "turn": int(m.group(1)),
                     "player": int(m.group(2)), "persona": m.group(3) or "",
                     "system": sysmsg, "user": usermsg,
                     "doctrine": _block(txt, key, "STAGE1 RESPONSE"),
                     "stage2": _block(txt, key, "STAGE2 REQUEST \\(appended\\)")})
    if not pool:
        sys.exit("keine passenden Anfragen gefunden")
    per = max(1, n // len(pool))
    picked = []
    for src in sorted(pool):
        rng.shuffle(pool[src])
        picked += pool[src][:per]
    picked = picked[:n]
    gram = open(os.environ.get("WRS_GRAMMAR",
                os.path.expanduser("~/.claude/jobs/c6c55abd/tmp/stage1_permissive.gbnf"))).read()
    os.makedirs(os.path.dirname(out), exist_ok=True)
    gram2 = open(os.environ.get("WRS_GRAMMAR2",
                 os.path.expanduser("~/.claude/jobs/c6c55abd/tmp/stage2.gbnf"))).read()
    json.dump({"grammar": gram, "grammar2": gram2, "prompts": picked},
              open(out, "w"), ensure_ascii=False, indent=1)
    print("%d Anfragen aus %d Quellen -> %s" % (len(picked), len(pool), out))
    for src in sorted(pool):
        print("   %-14s Pool %4d, genommen %d" % (src, len(pool[src]),
              sum(1 for p in picked if p["src"] == src)))


def run():
    ep = os.environ.get("WRS_LLM_ENDPOINT", "http://127.0.0.1:8001/v1/chat/completions")
    st = json.load(open(_arg("set", PROJ + "/docs/sim-runs/decision-ab-181/prompts.json")))
    label = _arg("label") or "unnamed"
    stage = int(_arg("stage", "1"))
    reps = int(_arg("reps", "3"))
    if stage == 2 and "grammar2" not in st:
        sys.exit("Der Brettsatz traegt keine Stufe-2-Grammatik — mit `extract` neu erzeugen.")
    out = _arg("out", PROJ + "/docs/sim-runs/decision-ab-181/answers%s-%s.jsonl"
                       % ("" if stage == 1 else "-s2", label))
    os.makedirs(os.path.dirname(out), exist_ok=True)
    done = set()
    if os.path.exists(out):                      # fortsetzbar: ein Abbruch kostet nur den Rest
        for line in open(out):
            r = json.loads(line)
            if "content" in r:      # ⚠ ein Fehlschlag ist kein Ergebnis — sonst ueberspringt
                done.add((r["i"], r["rep"]))   # ihn der Nachlauf und er fehlt dauerhaft
    fh = open(out, "a")
    base = ep.split("/v1/")[0]
    t0 = time.time()
    for i, p in enumerate(st["prompts"]):
        for rep in range(reps):
            if (i, rep) in done:
                continue
            try:
                urllib.request.urlopen(urllib.request.Request(base + "/slots/0?action=erase",
                                                              data=b""), timeout=30).read()
            except Exception:
                pass
            # ⚠ Verschiedene Seeds je Wiederholung = Stichproben (Vielfalt). GLEICHER Seed über
            # `--fixed-seed` = Reproduktionstest. Zwei verschiedene Fragen, ein Schalter.
            fixed = _arg("fixed-seed")
            seed = int(fixed) if fixed else 1000 + rep
            # Stufe 1 = Doktrin + Diplomatie. Stufe 2 = die ZUEGE, mit der ARCHIVIERTEN Doktrin als
            # Vorgeschichte — gleiche Doktrin fuer alle Modelle, sonst misst man beides vermischt.
            msgs = [{"role": "system", "content": p["system"]},
                    {"role": "user", "content": p["user"]}]
            if stage == 2:
                msgs.append({"role": "assistant", "content": p.get("doctrine", "")})
                msgs.append({"role": "user", "content": p.get("stage2", "")})
            payload = {"model": "x", "temperature": 0.3 if stage == 2 else 0.7,
                       "seed": seed, "max_tokens": 12288,
                       "grammar": st["grammar2"] if stage == 2 else st["grammar"],
                       "cache_prompt": True, "messages": msgs}
            # ⚠ LM-101, und derselbe Schalter wie im Godot-Zweig. Dieses Werkzeug baut seine Anfrage
            # SELBST und kennt `LlmConfig` nicht — der Schalter dort half hier gar nichts. Bei einem
            # Reasoning-Modell antwortete der Server auf JEDE Anfrage mit HTTP 500 ("does not match
            # the expected peg-native format"), 20 Minuten lang, bevor es auffiel. Zwei Clients, ein
            # Verhalten: was der eine braucht, braucht der andere auch.
            rf = os.environ.get("WRS_LLM_REASONING_FORMAT", "")
            if rf:
                payload["reasoning_format"] = rf
            body = json.dumps(payload)
            t = time.time()
            try:
                r = json.loads(urllib.request.urlopen(urllib.request.Request(
                    ep, data=body.encode(), headers={"Content-Type": "application/json"}),
                    timeout=1800).read())
                ch = r["choices"][0]
                # ⚠ `usage` mitschreiben: ein Modell mit kleinerem Kontext koennte den 9k-Token-Prompt
                # still abschneiden, und dann waere der Vergleich unfair, ohne dass man es sieht.
                u = r.get("usage") or {}
                rec = {"i": i, "rep": rep, "label": label, "turn": p["turn"],
                       "player": p["player"], "persona": p["persona"], "src": p["src"],
                       "stage": stage,
                       "secs": round(time.time() - t, 1), "finish": ch.get("finish_reason"),
                       "ptok": u.get("prompt_tokens"), "ctok": u.get("completion_tokens"),
                       "content": ch["message"]["content"]}
            except Exception as ex:
                rec = {"i": i, "rep": rep, "label": label, "turn": p["turn"],
                       "player": p["player"], "persona": p["persona"], "src": p["src"],
                       "secs": round(time.time() - t, 1), "error": str(ex)[:200]}
            fh.write(json.dumps(rec, ensure_ascii=False) + "\n")
            fh.flush()
        if (i + 1) % 5 == 0:
            print("  %d/%d Anfragen, %.1f min" % (i + 1, len(st["prompts"]),
                  (time.time() - t0) / 60), flush=True)
    print("DECISION_AB_DONE %s" % label, flush=True)


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "extract":
        extract()
    elif cmd == "run":
        run()
    else:
        sys.exit(__doc__)
