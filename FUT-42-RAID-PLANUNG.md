# FUT-42 — Flottenmodus „Raid" (Planung)

> Status: **Umgesetzt (SP + MP, getestet).** KI-Nutzung bewusst deferred (siehe unten).
> Festgelegte Entscheidungen (User): Raids-first-Auflösung,
> `RAID_COMBAT_ROUNDS = 1` als Konstante, **volle** Batterie-Salve im Raid. UI = ein Häkchen „Raid".
> „Unterwegs nicht umlenkbar" bleibt Spiel-DNA — kein Abort/Evade.

## Kernregel
Eine Raid-Flotte fliegt zum Ziel, führt **genau eine** Kampfrunde aus, und die **Überlebenden kehren
automatisch zum Startsystem zurück** — unabhängig vom Ausgang. Ein Raid **erobert nie**.

## Kampfablauf (eine Engagement, Runden-Cap)
1. Schildkreuzung auf dem Hinweg (Attrition wie immer).
2. Batterie-Vorkampf — volle Salve (mit Sättigung pro Welle, FUT-39).
3. Bomber-Präzisionsschlag (überlebende Bomber zerstören Batterien) — Schlüssel-Nutzung: Batterien
   wegsnipen (z.B. um eine Schildlinie zu öffnen), dann weg.
4. **Eine** Schiff-zu-Schiff-Runde (Verteidiger mit `DEFENDER_BONUS`).
5. Produktionsschaden durch Bomber (gedeckelt, wie FUT-12).
6. Rückzug: überlebende Angreifer → Rückkehrflotte zum Startsystem. Verteidiger behält das System.

## Eroberungs-Regel
- Raid ändert **nie** den Besitzer.
- Garnison komplett vernichtet → System bleibt beim Eigentümer mit Rest-/0-Garnison (entblößt, nicht erobert).

## Rückweg
- Neue normale Flotte: `source_system_id` = geraidetes System, `target_system_id` = Originalquelle.
- Reisezeit/Schild-Attrition wie ein normaler Flug. Auf dem Rückweg kein Raid-Flag (normale Ankunft).
- Startsystem inzwischen erobert → Rückkehrflotte macht normale (feindliche) Ankunft. Kein Umlenken (DNA).

## Auflösungsreihenfolge (gleichzeitige Ankünfte)
**Raids zuerst** gegen die Original-Garnison (weichklopfen), dann der bestehende Assault-Pfad gegen die
geschwächte Garnison. Raids werden **pro Flotte einzeln** abgewickelt (jede kehrt zu *ihrer* Quelle zurück),
kein owner-übergreifendes Mergen.

## Balance (selbst-balancierend)
- Asymmetrie pro Pass: Raider fressen volle Batterie-Salve + 1 Verteidiger-Runde (1.5×), geben nur 1 Runde
  zurück → gegen befestigte Ziele blutet der Raid. **Batterien = Raid-Konter.**
- Soft-/Wirtschaftsziele leiden (thematisch korrekt).
- Raid-Spam gedämpft durch Reisezeit hin+zurück + Attrition pro Pass; Verteidiger-Antwort = Batterien/Garnison.
- Produktionsschaden auf `MIN_PRODUCTION_RATE` gedeckelt.

## Implementierungs-Phasen
1. **Engine** (`combat.gd`): `max_rounds`-Param in `resolve_combat`; neue `resolve_raid()` (eine Runde, keine
   Besetzung, Survivors + Verteidigerverluste + Batterieverluste + Produktionsschaden). `fleet.gd`: `is_raid`
   + Serialisierung. `ship_types.gd`: `RAID_COMBAT_ROUNDS`. Headless-Test. ← *Phase 1*
2. **SP-Turn-Loop** (`main.gd`): Raid-Pass vor dem Assault-Pass; Rückkehrflotten spawnen; Raid-Kampfbericht.
3. **UI** (`main.gd`): CheckBox „Raid" im SendPanel (programmatisch); Wert in `_on_send_confirmed`/max/all gelesen;
   Raid-Pfeil visuell gestrichelt (optional).
4. **MP** (`game_session.gd`): Raid-Flag durch Order-Kette (`network_client`→`_validate_send_fleet`→`_apply_send_fleet`),
   Raid-Pass in MP-Turn-Resolution spiegeln.
5. **Save:** `SAVE_VERSION` +1, Migration (neues Fleet-Feld ist additiv → triviale Migration).
6. **KI:** in v1 nicht aktiv (siehe unten).

## KI-Integration (Konzept, v1 nicht aktiv)
KI-Raids würden — wie 3× belegt (Schild-B, Bomber-FFA, Fortress-Sortie) — das FFA-Gleichgewicht Richtung
Timeout kippen, also v1 **menschen-only**. Späterer Ansatz, sim-validiert:
- **Bomber-Taktik** als natürlicher Raid-Nutzer: statt eines Voll-Assaults auf ein batteriereiches/wirtschaftlich
  starkes Ziel einen Raid schicken (Produktionssabotage + Batterie-Snipe), Flotte bleibt erhalten.
- Trigger: Ziel zu stark für profitablen Assault (`required_ratio` nicht erfüllt), aber lohnendes Wirtschafts-/
  Batterieziel in Reichweite → Raid statt nichts.
- Risiko: Raid-Spam der KI → muss limitiert + sim-getestet werden (Timeout-Quote beobachten).

## Requirements
Siehe `REQUIREMENTS.md` Abschnitt „Raid (FUT-42)" (RD-01…) + Parameter `RAID_COMBAT_ROUNDS`.
