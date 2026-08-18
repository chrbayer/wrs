# Qwen3.8-27B (dicht) gegen Qwen3-A3B (MoE): kein Grund zum Wechseln — und ein Befund, der beide betrifft (2026-08-18)

**Frage (ToDo #179).** Lohnt der Wechsel des Entscheidungsmodells? Anlass war die Hoffnung, ein **dichtes**
Modell sei reproduzierbar und mache damit gepaarte LLM-Vergleiche möglich (#173).

**Aufbau.** Nur ein Entscheidungsmodell passt gleichzeitig ins VRAM, also sequenziell. Chat-Modell auf
:8002 blieb oben, beide Server `--reasoning off --reasoning-budget 0` (LM-72). Kurzprobe: 2 Partien à 40
Runden, Seed 42, dieselben Slot-Rotationen wie `pact-position-175`. **Das macht den Vergleich fast
gepaart** — gleiche Karte, gleiche Slots, gleicher Code, auf T ≤ 40 beschnitten; nur das Modell wechselt.

---

## 1. Determinismus: widerlegt — und die Erklärung aus #173 gleich mit

| max\|Δ\|, gierig, Cache geleert | kurzer Prompt | spielgroßer Prompt | Text verschieden |
|---|---|---|---|
| **Qwen3.8-27B (dicht)** | 0,0195 | **0,052 / 0,387** | 2 von 3 |
| Llama-3.3-70B (dicht) | 0,0086 | 0,0045 / 0,0039 | 0 von 3 |
| Qwen3-A3B (MoE) | 0,14–0,20 | 0,10–1,06 | — |

„Dicht statt MoE" war **nicht** die erklärende Variable: das neue dichte Modell ist hundertmal
verrauschter als das dichte 70B. Warum ausgerechnet die Llama-Installation stabil ist, bleibt
**ungeklärt**. Operative Regel: **je Modell messen**, die Sonde kostet zwei Minuten.

**Damit ist das Hauptargument für den Wechsel weg.**

## 2. Kosten: 4,5×

61 s je Spielerzug gegen ~13,5 s; **83 und 104 min je 40-Runden-Partie**. Hochgerechnet auf den vollen
gemischten Tisch: **~28 h statt 5,5 h** — und das für jede künftige LLM-Messung, nicht nur für diesen Test.

## 3. Spielstärke und Diplomatie: gleichauf — ⚠ und hier habe ich mich vertan

| T ≤ 40, gleiche Karte | Qwen3.8 rot0 | Qwen3.8 rot1 | MoE rot0 | MoE rot1 |
|---|---|---|---|---|
| Entscheidungen | 80 | 80 | 80 | 60 |
| Diplomatie-Aktionen | **0** | **34** | 28 | 36 |
| Ø Systeme LLM-Paar | 3,30 | 7,95 | 4,50 | 6,17 |

⚠ **Nach Partie 1 hatte ich „das Modell macht keine Diplomatie" berichtet** — 0 Aktionen und 80× `seek_ally:
false`, bei 111 angebotenen Kandidatenzeilen. **Partie 2 widerlegt das:** 34 Aktionen, mehr Territorium als
das MoE. Der Befund war **partie-spezifisch, nicht modell-spezifisch**. Ich hatte die Bedingung vorher
benannt („zeigt Partie 2 normale Diplomatie, war es die Karte") — sie ist eingetreten, und die Lesart aus
Partie 1 ist zurückgezogen. Über beide Partien gemittelt: Territorium 5,63 gegen 5,34, Diplomatie 34 gegen
64 Aktionen bei n=2 — **kein Unterschied, den man auf dieser Datenmenge behaupten könnte**.

Technisch sauber lief es durchgehend: **0 Fallbacks**, Grammatik greift, Begründungen zitieren die
vorberechneten Werte (*„S4 (estDef6) and S13 (estDef15) are too strong to take this turn"*).

## 4. Der eigentliche Fund: `negotiate` bei `seek_ally: false` stirbt lautlos

Beim Nachzählen der Widersprüche fiel auf, dass **beide** Modelle Vorschläge ausgeben, während sie im
selben Objekt „ich suche keinen Verbündeten" antworten. #112 macht `seek_ally` **bindend**, der Parser
setzt dann `allow_new = false` — die Aktion wird **verworfen, ohne dass irgendetwas zurückkommt**.

| T ≤ 40 | ausgegebene `negotiate` | davon verworfen |
|---|---|---|
| Qwen3.8 rot1 | 12 | **10 (83 %)** |
| MoE rot0 | 10 | 2 (20 %) |
| MoE rot1 | 12 | 4 (33 %) |

Das ist **exakt die #45-Form**: eine Aktion, die das Modell für getan hält, verschwindet im Nichts, und es
lernt nie etwas daraus. Über die MoE-Läufe rund **27 %** aller Vorschläge. Die Bindung selbst ist richtig
(#112 wollte „unabhängig bleiben" als *Antwort* erzwingen) — falsch ist nur, dass die Grammatik die
widersprüchliche Kombination überhaupt zulässt.

**Reparatur mit Präzedenzfall:** `_diplo_rules` macht schon heute die falsche Typ/Id-Paarung
*unerreichbar*, statt sie hinterher zu verwerfen. Dasselbe geht hier, weil `seek_ally` im Wurzelobjekt
**vor** `diplomacy` steht: `allypart` verzweigt in „false → Diplomatieliste ohne `negotiate`" und
„true → mit". → **ToDo #180**.

## 5. Ergebnis

**Kein Wechsel.** Der einzige Grund, der 4,5-fache Messkosten gerechtfertigt hätte, war Reproduzierbarkeit,
und die ist widerlegt. Spielstärke und Diplomatie sind auf dieser Datenmenge nicht unterscheidbar.
Das MoE bleibt Entscheidungsmodell.
