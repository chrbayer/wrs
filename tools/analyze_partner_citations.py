#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""ToDo #108 — greift das Modell die vier Angaben an der Partner-Option auf?

    python3 tools/analyze_partner_citations.py <lauf-verzeichnis> [...]

**Warum diese Messung das Abnahmekriterium ist.** In diesem Projekt hat sich zweimal gezeigt, dass ich
die Wirkung an der falschen Stelle vermutet habe. Bei LM-95 wurde ein **Etikett** an der Option
0× in 141 Entscheidungen zitiert, dieselbe Information als **Zahl** dann 5,1 %. Die Platzierung war
nicht der wirksame Teil — die Quantifizierung war es.

#108 geht einen Schritt weiter: nicht mehr eine Zahl, sondern eine **Folge** („macht 4 Sterne frei",
„es blieben 2", „setzt p1 zwischen zwei Fronten"). Ob eine Folge abgewogen wird oder wieder nur
danebensteht, ist offen — und genau deshalb wird es gezählt statt geglaubt.

Gezählt wird über die Begründungen (`doctrine.reason`) der Züge, in denen eine DIPLOMATIE-Aktion
vorkam. Nur dort ist die Partner-Option überhaupt im Prompt gewesen; über alle Züge zu mitteln würde
die Quote mit Zügen verdünnen, in denen es nichts zu zitieren gab.

⚠ Ein Treffer ist kein Beweis, dass die Angabe die Entscheidung getragen hat — nur, dass sie
angekommen ist. Das ist dieselbe Grenze wie bei LM-95 und wird dort auch so ausgewiesen.
"""
import json, os, sys, glob, re, collections

# Vier Angaben, je mit den Wörtern, die eine Begründung benutzen WÜRDE, wenn sie darauf aufbaut.
# Bewusst inhaltlich statt wörtlich: das Modell schreibt "frees up my western border", nicht die
# Prompt-Zeile ab. Wer nur den exakten Wortlaut sucht, misst Papageien statt Verstehen.
FACETS = [
    ("Sicherheit (Front frei)", r"\bfree(s|d|ing)?\b.{0,24}\b(border|front|flank|system)|"
                                r"\b(border|front|flank)\b.{0,24}\bfree"),
    ("Preis (was bleibt)",      r"\bgrow(th)?\s*room|\broom to (grow|expand)|"
                                r"\bno(where| room| unclaimed)|\bboxed in|\bhemmed"),
    ("Hebel (Rivale in Zange)", r"\btwo[- ]front|\bsecond front|\bboth sides|\bpincer|\bvice\b|"
                                r"\bsurround(ed|ing)?\b.{0,20}p[0-9]|p[0-9].{0,24}\bbetween\b"),
    ("Sicht (Bücher öffnen)",   r"\bshared vision|\bsee (their|his|its) (whole|full|rest)|"
                                r"\breveal.{0,16}(their|ally|partner)|\bopens? (their|the) books"),
]
DIPLO = ("negotiate", "approve", "affirm", "terminate", "cancel")


def rows_for(base):
    out = []
    for ev in glob.glob(base + "/**/llm_eval.jsonl", recursive=True):
        for line in open(ev):
            line = line.strip()
            if not line:
                continue
            try:
                out.append(json.loads(line))
            except Exception:
                pass
    return out


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    for base in sys.argv[1:]:
        rows = rows_for(base.rstrip("/"))
        diplo_rows = [r for r in rows
                      if any(str(a.get("type")) in DIPLO for a in r.get("diplomacy", []))]
        print("=== %s ===" % os.path.basename(base.rstrip("/")))
        print("   %d Entscheidungen, davon %d mit einer Diplomatie-Aktion" % (len(rows), len(diplo_rows)))
        if not diplo_rows:
            print("   (nichts zu zaehlen)\n")
            continue
        per_kind = collections.Counter()
        for r in diplo_rows:
            for a in r.get("diplomacy", []):
                per_kind[str(a.get("type"))] += 1
        print("   Aktionen: %s" % ", ".join("%s %d" % kv for kv in sorted(per_kind.items())))
        for label, pat in FACETS:
            rx = re.compile(pat, re.I)
            hits = [r for r in diplo_rows if rx.search(str(r.get("doctrine", {}).get("reason", "")))]
            print("   %-26s %3d von %3d  (%4.1f %%)" % (
                label, len(hits), len(diplo_rows), 100.0 * len(hits) / len(diplo_rows)))
            for r in hits[:2]:
                print("        z.B. T%-3d p%d: %s" % (
                    r["turn"], r["player"],
                    str(r.get("doctrine", {}).get("reason", ""))[:120]))
        # Der Kontrast: Dominanz war bisher der Grund fuer praktisch alles.
        dom = sum(1 for r in diplo_rows
                  if re.search(r"dominan", str(r.get("doctrine", {}).get("reason", "")), re.I))
        print("   %-26s %3d von %3d  (%4.1f %%)  <- Vergleichswert" % (
            "Dominanz (alter Grund)", dom, len(diplo_rows), 100.0 * dom / len(diplo_rows)))
        print()


if __name__ == "__main__":
    main()
