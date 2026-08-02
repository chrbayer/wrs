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
    # ⚠ KORRIGIERT 2026-08-02. Die erste Fassung verlangte das Wort "free" und uebersah damit, dass das
    # Modell meist "secure the flank" oder "without fearing a two-front war" schreibt. Nachgezaehlt von
    # Hand: 7 von 10 Zweckangaben waren echt ueber das Buendnis, gemeldet hatte das Skript 0-6,8 %.
    # Der Kopfkommentar oben sagt "inhaltlich statt woertlich" — und genau daran habe ich mich nicht
    # gehalten. Wer nach der eigenen Formulierung sucht, misst, ob das Modell nachplappert.
    ("Sicherheit (Front frei)", r"\b(secure|hold|cover|close|neutralize|protect)\w*\b.{0,30}\b(flank|front|border|rear|side)\b|"
                                r"\bfree(s|d|ing)?\b.{0,30}\b(border|front|flank|system|force|ship)|"
                                r"\b(border|front|flank)\b.{0,30}\bfree|"
                                r"\btwo[- ]front war|\bwithout fearing\b"),
    ("Preis (was bleibt)",      r"\bgrow(th)?\s*room|\broom to (grow|expand)|"
                                r"\bno(where| room| unclaimed)|\bboxed in|\bhemmed"),
    ("Hebel (Rivale in Zange)", r"\bsecond front|\bboth sides|\bpincer|\bvice\b|\bsqueez\w*|"
                                r"\bsurround(ed|ing)?\b.{0,20}p[0-9]|p[0-9].{0,24}\bbetween\b|"
                                r"\bgang(ing)? up\b.{0,30}p[0-9]|\bcoalition\b"),
    ("Sicht (Bücher öffnen)",   r"\bshared vision|\bsee (their|his|its) (whole|full|rest)|"
                                r"\breveal.{0,16}(their|ally|partner)|\bopens? (their|the) books"),
    # LM-96 (alliance_stakes) — gemessen 0 von 1103, ABER das war vor #110. Wenn Betraege ohne Begriff
    # der Grund waren, koennte dieselbe Information jetzt tragen, ohne dass sie angefasst wurde.
    ("Einsatz (LM-96: Dauer/Frist/Punkte)",
                                r"\bheld (for )?\d+|\bfor \d+ turns?\b|\bstill binds?|\bnotice period|"
                                r"\bsolo win (is worth|scores)|\b(one|1) point|\bpoints? more\b"),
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
        # ToDo #119 — zaehle ueber die Begruendung DIESER Entscheidung, nicht ueber die gemeinsame
        # Zug-Begruendung. Letztere handelt in 6 von 20 Faellen von etwas ganz anderem, was den Nenner
        # verdirbt. Faellt why weg (aeltere Binaries), wird auf die alte Quelle zurueckgefallen.
        def _text(r):
            whys = " ".join(str(a.get("why", "")) for a in r.get("diplomacy", []))
            return whys if whys.strip() else str(r.get("doctrine", {}).get("reason", ""))
        for label, pat in FACETS:
            rx = re.compile(pat, re.I)
            hits = [r for r in diplo_rows if rx.search(_text(r))]
            print("   %-26s %3d von %3d  (%4.1f %%)" % (
                label, len(hits), len(diplo_rows), 100.0 * len(hits) / len(diplo_rows)))
            for r in hits[:2]:
                print("        z.B. T%-3d p%d: %s" % (
                    r["turn"], r["player"],
                    _text(r)[:120]))
        # ToDo #112 — wurde die ausdrueckliche Ja/Nein-Entscheidung ueberhaupt getroffen, und wie?
        seek = [r for r in rows if "seek_ally" in r.get("doctrine", {})]
        if seek:
            yes = sum(1 for r in seek if r["doctrine"]["seek_ally"])
            print("   %-26s %3d von %3d Zuegen ja  (%4.1f %%)  <- seek_ally, Vorgabe ist NEIN" % (
                "Buendnis gesucht", yes, len(seek), 100.0 * yes / len(seek)))
            # ToDo #119 — die interessante Zahl ist das NEIN UNTER DRUCK: eine erwogene Ablehnung.
            pres = [r for r in seek if "ally_pressure" in r]
            if pres:
                pn = [r for r in pres if r["ally_pressure"]]
                no_p = sum(1 for r in pn if not r["doctrine"]["seek_ally"])
                yes_np = sum(1 for r in pres if not r["ally_pressure"] and r["doctrine"]["seek_ally"])
                print("   %-26s Druck lag an: %d Zuege | davon NEIN: %d (erwogene Ablehnung)" % (
                    "", len(pn), no_p))
                print("   %-26s ⚠ JA OHNE Druck: %d — das waere der Reflex" % ("", yes_np))
        else:
            print("   (seek_ally nicht im Log — Feld fehlt oder Binary ist aelter)")
        # Der Kontrast: Dominanz war bisher der Grund fuer praktisch alles.
        dom = sum(1 for r in diplo_rows
                  if re.search(r"dominan", str(r.get("doctrine", {}).get("reason", "")), re.I))
        print("   %-26s %3d von %3d  (%4.1f %%)  <- Vergleichswert" % (
            "Dominanz (alter Grund)", dom, len(diplo_rows), 100.0 * dom / len(diplo_rows)))
        print()


if __name__ == "__main__":
    main()
