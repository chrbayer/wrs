# FUT-31 — Kombinierter Allianz-Kampf

## Ziel

Gleichzeitig an einem System ankommende verbündete Flotten sollen als **eine gemeinsame Kraft** kämpfen — sowohl auf der Angreifer- als auch auf der Verteidigerseite. Verluste werden proportional aufgeteilt, Kampfberichte zeigen alle beteiligten Spieler.

---

## Motivation

### Aktueller Zustand (ohne FUT-31)

**Angreifer-Seite:** Zwei verbündete Spieler schicken je 50 Fighter auf ein Feindsystem mit 80 Verteidigern. Sie kämpfen *sequenziell*:
- Angreifer A kämpft zuerst und verliert 40 Fighter; Verteidiger hat noch 50 übrig.
- Angreifer B kämpft danach mit 50 gegen 50 — knapper Sieg.
- A hat unverhältnismäßig hohe Verluste, B profitiert.

**Verteidiger-Seite:** Spieler B hat seine Garnison mit 30 alliierten Schiffen von Spieler A verstärkt (Phase 4, AL-49). Wenn ein Feind angreift, erscheinen A's Schiffe im Kampfbericht als Teil von B's Verteidigung — A's Beitrag und Verluste sind unsichtbar.

### Zielzustand (mit FUT-31)

- Verbündete Angreifer kombinieren ihre Kräfte zu einem gemeinsamen Angriff.
- Verbündete Verteidiger werden im Bericht als getrennte Teilnehmer ausgewiesen.
- Verluste werden proportional zum jeweiligen Beitrag aufgeteilt.

---

## Design-Entscheidungen

### 1. Systemübernahme nach Sieg

Wer bekommt das eroberte System, wenn mehrere verbündete Spieler gemeinsam angreifen?

**Entscheidung: Spieler mit dem größten Schiffsbeitrag** (Fighter-Äquivalente: 1F = 1, 1B = 1.5). Bei Gleichstand: niedrigere Spieler-ID.

Begründung: intuitiv, kein Zufallselement, deterministisch.

### 2. Verlustaufteilung

Proportional nach Ausgangsbeitrag, getrennt für Fighter und Bomber:

```
verluste_A_fighter = round(gesamt_verluste_fighter * A_fighter / (A_fighter + B_fighter))
verluste_B_fighter = gesamt_verluste_fighter - verluste_A_fighter
```

Bomber analog. Keine negativen Verluste möglich.

### 3. Morale der kombinierten Flotte

Gewichteter Durchschnitt über alle beitragenden Spieler:

```
morale = (A_fighter * morale_A + B_fighter * morale_B) / (A_fighter + B_fighter)
```

---

## Neues Kampfbericht-Format

Das aktuelle Report-Format hat je ein `attacker_id` und `defender_id`. FUT-31 erweitert auf Listen:

### Altes Format (eine Stage)
```json
{
  "attacker_id": 1,
  "attacker_name": "Player 2",
  "attacker_fighters": 50,
  "attacker_bombers": 10,
  "attacker_fighter_losses": 20,
  "attacker_bomber_losses": 3,
  "defender_id": 0,
  "defender_name": "Player 1",
  "defender_fighters": 80,
  "defender_bomber_losses": 0
}
```

### Neues Format (FUT-31, abwärtskompatibel)
```json
{
  "attacker_id": 1,
  "attacker_name": "Player 2 + Player 3",
  "attacker_fighters": 100,
  "attacker_bombers": 20,
  "attacker_fighter_losses": 40,
  "attacker_bomber_losses": 6,
  "combined_attackers": [
    {"player_id": 1, "fighters": 50, "bombers": 10, "fighter_losses": 20, "bomber_losses": 3},
    {"player_id": 2, "fighters": 50, "bombers": 10, "fighter_losses": 20, "bomber_losses": 3}
  ],
  "defender_id": 0,
  "defender_name": "Player 1 + Player 4",
  "defender_fighters": 80,
  "defender_fighter_losses": 60,
  "combined_defenders": [
    {"player_id": 0, "fighters": 60, "bomber_losses": 0, "fighter_losses": 45},
    {"player_id": 3, "fighters": 20, "bomber_losses": 0, "fighter_losses": 15}
  ]
}
```

**Abwärtskompatibilität**: `attacker_id`, `defender_id` etc. bleiben erhalten (primärer Spieler = meister Beitrag). `combined_attackers`/`combined_defenders` sind optional — fehlen sie, ist das alte Verhalten aktiv. Die Anzeige-Funktion `_show_combat_report` prüft das Vorhandensein dieser Felder.

---

## Betroffene Dateien & Änderungen

### `scripts/combat.gd`

**`merge_fleets_by_owner()`** — keine Änderung nötig. Liefert bereits `{owner_id → {fighters, bombers, morale}}`.

**`resolve_system_combat()`** — vor der Wave-Schleife: verbündete Angreifer-Einträge zusammenführen:

```gdscript
# FUT-31: Merge allied attackers into combined forces
var ally_groups: Dictionary = {}  # representative_id → [player_ids]
for attacker_id in arriving_fleets.keys():
    if attacker_id == system_owner:
        continue
    # Find allied group or create new one
    var placed := false
    for rep_id in ally_groups:
        if _are_allied_static(attacker_id, rep_id, alliances):
            ally_groups[rep_id].append(attacker_id)
            placed = true
            break
    if not placed:
        ally_groups[attacker_id] = [attacker_id]

# Build merged attacker dict; track original contributions for loss split
var merged_attackers: Dictionary = {}  # rep_id → combined force
var attacker_contributions: Dictionary = {}  # rep_id → {player_id → {fighters, bombers}}
for rep_id in ally_groups:
    var combined := {"fighters": 0, "bombers": 0, "fighter_morale_weighted": 0.0}
    var contribs := {}
    for pid in ally_groups[rep_id]:
        var force = arriving_fleets[pid]
        combined["fighters"] += force["fighters"]
        combined["bombers"]  += force["bombers"]
        combined["fighter_morale_weighted"] += force["fighters"] * force["fighter_morale"]
        contribs[pid] = {"fighters": force["fighters"], "bombers": force["bombers"]}
    if combined["fighters"] > 0:
        combined["fighter_morale"] = combined["fighter_morale_weighted"] / combined["fighters"]
    else:
        combined["fighter_morale"] = 1.0
    combined.erase("fighter_morale_weighted")
    merged_attackers[rep_id] = combined
    attacker_contributions[rep_id] = contribs
```

Nach dem Kampf: Verluste proportional auf die beitragenden Spieler aufteilen und in `result["combined_attackers"]` eintragen.

**`resolve_system_combat()` — Verteidiger-Seite:**

Verbündete Garnison wird bereits in `main.gd` Phase 4 (AL-49) vor dem Kampf zur Garnison addiert. Für FUT-31: stattdessen die Beiträge als `combined_defenders`-Struktur festhalten, bevor sie addiert werden, damit die Verluste rückverfolgt werden können.

### `scripts/main.gd`

**`_process_turn_end()`** — `_are_allied()`-Funktion ist bereits verfügbar. `resolve_system_combat()` erhält zusätzlich die Alliances-Liste (oder einen Callable für `_are_allied`), damit der neue Merge-Code Allianzen prüfen kann.

**`_show_combat_report()`** — neues `combined_attackers`/`combined_defenders`-Format rendern:
- Wenn `combined_attackers` vorhanden: alle Spielernamen und Verluste auflisten
- Wenn `combined_defenders` vorhanden: Verteidigerabschnitt entsprechend aufteilen

**Combat-Report-Erstellung** (~Zeile 5011): `combined_attackers` und `combined_defenders` aus dem Stage-Ergebnis in `report_data` übernehmen.

### `scripts/game_session.gd`

Identische Logik wie `main.gd` (`_apply_human_orders` / `_resolve_turn`). `resolve_system_combat()` erhält Alliances-Referenz.

### `scripts/station_controller.gd`

`resolve_station_combat()` — dieselbe Merge-Logik für verbündete Angreifer.

---

## Phasen

### Phase 1 — Kombinierter Angriff
- Verbündete Angreifer werden in `resolve_system_combat()` zusammengeführt
- Verluste proportional aufgeteilt
- Systemübernahme nach Beitrag
- Kampfbericht: `combined_attackers` mit Per-Spieler-Verlusten
- UI: Angreifer-Abschnitt listet alle Partner
- Gilt auch für Stationskämpfe

### Phase 2 — Kombinierte Verteidigung
- Verbündete Garnison (Phase 4, AL-49) wird nicht mehr anonym addiert
- Verluste proportional auf Systembesitzer und Garrison-Spieler aufteilen
- Kampfbericht: `combined_defenders` mit Per-Spieler-Verlusten
- Verluste werden korrekt in Flotten-/Systemzahlen der jeweiligen Spieler reflektiert

---

## Offene Fragen

1. **`_are_allied` in `combat.gd`**: `combat.gd` ist eine rein statische Hilfsklasse ohne Zugriff auf Spielzustand. Die Allianzen müssen als Parameter übergeben werden (`alliances: Array`). Oder der Merge geschieht in `main.gd`/`game_session.gd` *vor* dem Aufruf von `resolve_system_combat()`.

   → **Empfehlung**: Merge vor dem Aufruf in `main.gd`/`game_session.gd`, combat.gd bekommt bereits das zusammengeführte Dict. Weniger Kopplung.

2. **Hotseat-Sichtbarkeit**: Im Hotseat sehen alle Spieler alle Kampfberichte. Kein Problem.

3. **MP-Delivery**: Server liefert `combined_attackers`/`combined_defenders` an alle beteiligten Spieler. Kein strukturelles Problem — die Felder sind Teil des bestehenden Report-Dicts.

---

## Requirements-Vorschau (AL-57, AL-58)

| ID | Requirement |
|----|-------------|
| AL-57 | **Phase 1 — Kombinierter Angriff:** Verbündete Spieler, deren Flotten im gleichen Zug am selben Feindsystem ankommen, greifen als kombinierte Kraft an. Verluste werden proportional nach Schiffsbeitrag aufgeteilt (getrennt für Fighter und Bomber). Das Zielsystem fällt an den Spieler mit dem größten Beitrag (bei Gleichstand: niedrigere ID). Kampfberichte enthalten `combined_attackers` mit Per-Spieler-Verlusten. Gilt für System- und Stationskämpfe. |
| AL-58 | **Phase 2 — Kombinierte Verteidigung:** Verbündete Garnison (AL-49) wird im Kampfbericht als separater Teilnehmer ausgewiesen. Verluste werden proportional auf Systembesitzer und Garrison-Spieler aufgeteilt. Kampfberichte enthalten `combined_defenders` mit Per-Spieler-Verlusten. |
