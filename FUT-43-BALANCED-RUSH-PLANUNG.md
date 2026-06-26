# FUT-43 — Balanced/Rush-Taktik-Neuprofilierung

> Status: **Schritt 1 umgesetzt + sim-validiert.** Schritt 2 (Rush) offen.
> Auslöser: Untersuchung „warum ist Balanced so schwach?" (Win% ~9 %).

## Diagnose (datenbelegt, 160-Spiele-Sim, 4P medium)

**Die Taktik-Identitäten waren vertauscht:**
- „**Rush**" spielte wie ein geduldiger Spätspiel-**Schneeballer**: Fighter-Anteil 23 % @ R10 → 36 % @ R300.
- „**Balanced**" spielte wie ein schlechter **Rush**: 36 % @ R25 (klare Frühführung) → 14 % @ R150 (Kollaps).

**Balanced-Versagensart — Über-Expansion ohne Halten:**
- Eliminiert **am häufigsten** (95/320), gewinnt **am seltensten** (28), Tod ~R178 (Mittelspiel).
- Netto-Territorium (Eroberungen − Verluste) pro Phase: **früh +2333** (doppelt so viel wie alle anderen),
  **Mitte −446** (einzige Taktik mit *negativem* Netto → wird zurückgerollt), spät +92.
- Überlebensrate: 98 % @ R75 → 68 % @ R150 → 46 % @ R300.

**Ursache (Code):** `_execute_balanced_mid` greift mit **mehreren gestapelten Pässen alle Gegner gleichzeitig**
an (koordinierter Angriff auf *alle* Feinde + Per-System-Fallback, bei dem jedes Frontsystem seinen nächsten
Feind angreift). → Multi-Front-Zersplitterung → dünn gehaltene Eroberungen → Mid-Kollaps.

**Warum Duell 64 % vs FFA 9 %:** Im 1:1 gibt es nur *eine* Front → „alle angreifen" = automatisch fokussiert.
Im 4er-FFA = drei Fronten gleichzeitig → Ausbluten. Rush bleibt durch **Einziel-Fokus** (Nemesis/schwächster)
auch im FFA konzentriert.

## Schritt 1 — Balanced bekommt Rushs Fokus ✅ (sim-validiert)
`_execute_balanced_mid`: koordinierter Angriff **und** Per-System-Fallback auf *einen* Owner gerichtet
(`bal_focus_owner` = Nemesis, sonst schwächster Gegner; `bal_focus_enemies` = dessen Systeme). Frontsysteme
verstärken eine Front statt jeweils zum eigenen Nachbarn abzuschwenken.

**Ergebnis (160 Spiele, gleiche Seeds wie Baseline):**

| | Baseline | Schritt 1 |
|---|---|---|
| Balanced | 6.2 % | **14.4 %** |
| Timeout | 37 % | **23 %** |
| Rush | 25 % | 32 % |
| Economy | 20 % | 21 % |
| Fortress | 12 % | 9 % |

Balanced mehr als verdoppelt, Patts stark gesenkt — Mechanismus bestätigt. **Neuer Ausreißer: Rush (32 %).**

## Schritt 2 — Rush profilieren (offen)
Rush ist jetzt zu stark (32 %) und überschneidet sich konzeptionell mit dem fokussierten Balanced. Ziel:
Rush eine eigene **Früh-Aggressor**-Identität geben (einen *Nachbarn* früh ausschalten statt geduldig den
global schwächsten), was es differenziert **und** Richtung Parität drückt. Zielroster: alle ~20-25 %, Timeout
niedrig. **Vorsicht:** früh-aggressives *Sprawlen* verliert im FFA (s. Balanced) — Rush muss fokussiert
aggressiv sein (einen Nachbarn *eliminieren*), sonst landet es selbst bei ~9 %.
