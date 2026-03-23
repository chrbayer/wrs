# FUT-05 Konzept B: Positionsbasiertes Radar-Snapshot-Modell

> Status: Konzept (Alternative zu FUT-05-KONZEPT.md) — nicht implementiert

---

## Grundidee

Sterne und Stationen agieren als **Sensoren**: Sie detektieren feindliche Flotten, die sich
innerhalb eines bestimmten Radius um sie herum befinden — unabhängig davon, von wo die Flotte
kommt oder wohin sie fliegt.

Der Spieler sieht:
- **Aktueller Blip** (heller Punkt): Position der Flotte in dieser Runde
- **Letzter Blip** (ausgegraut): Position aus der Vorrundendetektierung, falls die Flotte
  damals ebenfalls detektiert wurde

Kein Pfeil, keine Richtungsanzeige, keine Schiffszahl. Der letzte Blip erscheint nur bei
**Vorbeiflügen über mehrere Runden** — im Normalfall (kurze Transits oder kurz im Sensorbereich)
sieht man nur einen einzelnen Punkt.

---

## Kontrast zu Konzept A

| | Konzept A (Endpunkt-basiert) | Konzept B (Radar-Snapshot) |
|---|---|---|
| Sichtbarkeit | Quelle oder Ziel im Sichtbereich | Aktuelle Position im Sensorradius |
| Was wird angezeigt | Voller Pfeil mit Schiffszahl | Blip-Punkt, keine Zahl |
| Quell-/Zielsystem sichtbar? | Implizit ja | Nein |
| Richtung erkennbar? | Ja (Pfeilrichtung) | Nur indirekt über zwei Blips |
| Vorbeiflug erkennbar? | Nein | Ja |
| Flotte kann verschwinden? | Nein | Ja |
| Flottenspezifischer Radius? | Nein | Ja |
| Taktische Täuschung möglich? | Kaum | Ja — kleine Flotten fliegen unerkannt |

---

## Detektierungsmodell: Segmentbasierte Rundenauswertung

Detektierung ist **rundengebunden**: Wenn `_update_fog_of_war()` aufgerufen wird, wird für
jede feindliche Flotte geprüft, ob sie **im Verlauf des aktuellen Zuges** den Sensorbereich
eines eigenen Systems, einer operativen Station oder einer eigenen Patrouille berührt hat.

Statt die Flottenposition als diskreten Punkt zu samplen, wird die **zurückgelegte Strecke
des Zuges als Liniensegment** betrachtet — von der Position zu Beginn des Zuges bis zur
Position am Zugende. Der relevante Abstand zum Sensor ist die **minimale Distanz** des
Sensors zu diesem Segment:

```
detected = min_distance(sensor_pos, segment(pos_turn_start → pos_turn_end)) ≤ r_detect
```

Damit wird jede Flotte detektiert, die den Sensorbereich auch nur **kurz berührt**, selbst
wenn sie weder zu Beginn noch am Ende des Zuges darin liegt. Das Diskretheitsproblem
(Flotte fliegt zwischen zwei Snapshot-Zeitpunkten unerkannt durch) entfällt vollständig.

**Angezeigte Position:** Der **Punkt nächster Annäherung** auf dem Segment — wo der Sensor
die Flotte am stärksten erfasst hat. Liegt das gesamte Segment im Sensorbereich, wird die
Segmentmitte verwendet.

Das Ergebnis wird in `_fleet_blip_memory` gespeichert:
```
fleet_key → { pos: Vector2, turn: int, size_hint: String }
```

**Fleet-Key** (eindeutige Identifikation über Runden):
```gdscript
func _fleet_key(fleet: Fleet) -> String:
    if fleet.is_patrol:
        # Patrouillen haben kein target_system_id; Wegpunkt-Koordinate als Ersatz
        return "%d_%d_p%.0f_%.0f_%d" % [fleet.owner_id, fleet.source_system_id,
                                         fleet.waypoint.x, fleet.waypoint.y,
                                         fleet.departure_turn]
    return "%d_%d_%d_%d" % [fleet.owner_id, fleet.source_system_id,
                            fleet.target_system_id, fleet.departure_turn]
```

Beim Zeichnen (`_draw_call`):
- Einträge mit `turn == current_turn` → **heller Blip**
- Einträge mit `turn == current_turn - 1` → **grauer Blip** (Vorrunden-Snapshot)
- Ältere Einträge → werden beim nächsten FoW-Update bereinigt (nicht angezeigt)

---

## Wann erscheint der zweite Blip?

Nur wenn eine Flotte **in zwei aufeinanderfolgenden Runden** im Sensorbereich ist.

Typische Fälle:
- **Transit-Dauer 1 Runde**: Flotte kommt und geht in einer Runde. Kein zweiter Blip.
- **Transit-Dauer 3+ Runden, langes Vorbeiflug-Fenster**: Flotte bleibt 2+ Runden im
  Sensorradius eines Systems/Station am Rand ihres Weges. Zweiter Blip erscheint.
- **Großes Geschwader** (hoher Sensorradius): Detektiert schon auf weite Distanz, bleibt
  länger im Sensorbereich → zweiter Blip wahrscheinlicher.

Der zweite Blip verrät grob die **Bewegungsrichtung** (Vektor zwischen zwei Punkten), aber
kein Ziel, keine genaue Strecke.

---

## Sensorradius-Formel

```gdscript
const SENSOR_BASE_STAR:         float = 50.0
const SENSOR_PER_SHIP_STAR:     float = 1.5
const SENSOR_BASE_STATION:      float = 90.0
const SENSOR_PER_SHIP_STATION:  float = 2.5
const SENSOR_MAX_RADIUS:        float = 220.0   # Obergrenze
```

```
signature(fleet) = fleet.fighter_count + fleet.bomber_count × 1.5
radius(sensor, fleet) = min(SENSOR_BASE + SENSOR_PER_SHIP × signature(fleet),
                            SENSOR_MAX_RADIUS)
```

| Sensor | 10F+0B (sig 10) | 30F+10B (sig 45) | 40F+20B (sig 70) |
|--------|----------------|-----------------|-----------------|
| Stern | 65 px | 118 px | 155 px |
| Station | 115 px | 203 px | 220 px (max) |
| Patrouille | 52 px | 94 px | 124 px |

Zum Vergleich: normaler FoW-Sichtbereich = 250 px.

**Nicht-Patrouille-Flotten als Sensoren**: Aus dem Scope. Transitflotten haben keinen
definierten Aufklärungsauftrag; als separate Erweiterung nachrüstbar.

---

## Unscharfe Größeninformation

Jeder Sensor hat zwei konzentrische Zonen:

```
┌──────────────────────────────────┐  r_detect  → Position bekannt, Größe unbekannt
│   ┌──────────────────────┐       │
│   │                      │       │
│   │    r_size            │       │  r_size    → Position + Größenkategorie bekannt
│   │       [Sensor]       │       │
│   │                      │       │
│   └──────────────────────┘       │
└──────────────────────────────────┘
```

### Innenradius-Verhältnis

```gdscript
const SENSOR_SIZE_RATIO_STAR:    float = 0.50   # Stern: Größeninfo nur in innerer Hälfte
const SENSOR_SIZE_RATIO_STATION: float = 0.65   # Station: bessere Sensoren, größere Info-Zone
```

```
r_size(sensor, fleet) = r_detect(sensor, fleet) × SIZE_RATIO
```

Eine Flotte im **Außenring** (`r_size < dist ≤ r_detect`): Position bekannt, **keine Größeninfo**.
Eine Flotte im **Innenring** (`dist ≤ r_size`): Position + Größenkategorie bekannt.

Bei FoW-Off: kein Sensorkontext vorhanden → immer **keine Größeninfo** (size_hint = `""`).

### Größenkategorien

Basierend auf der Flottenssignatur (`fighter_count + bomber_count × 1.5`):

| Kategorie | Signatur | Tooltip |
|-----------|----------|---------|
| Unbekannt | — (Außenring oder FoW-Off) | „Unbekannte Flotte detektiert" |
| Kleiner Verband | sig < 10 | „Kleiner Verband detektiert" |
| Mittleres Geschwader | 10 ≤ sig < 30 | „Mittleres Geschwader detektiert" |
| Großer Verband | 30 ≤ sig < 60 | „Großer Verband detektiert" |
| Massive Flotte | sig ≥ 60 | „Massive Flotte detektiert" |

Die Kategorie beschreibt die Gesamtstärke, verrät aber **nicht** die Zusammensetzung
(Fighter/Bomber-Verhältnis bleibt verborgen).

### Bestes-Sensor-Prinzip

Wenn mehrere Sensoren dieselbe Flotte detektieren, gewinnt der mit der **besten Qualität**
(d.h. der, der die Flotte im Innenring hat, oder bei mehreren Innenring-Sensoren der nächste).
Das Ergebnis ist der höchste verfügbare `size_hint` für diesen Turn.

### Erweiterter Memory-Eintrag

```gdscript
# fleet_key → { pos: Vector2, turn: int, size_hint: String }
# size_hint: "" | "klein" | "mittel" | "groß" | "massiv"
var _fleet_blip_memory: Dictionary = {}
```

---

## Implementierung

### Neue Konstanten und Variable (`main.gd`)
```gdscript
const SENSOR_BASE_STAR:        float = 50.0
const SENSOR_PER_SHIP_STAR:    float = 1.5
const SENSOR_BASE_STATION:     float = 90.0
const SENSOR_PER_SHIP_STATION: float = 2.5
const SENSOR_BASE_PATROL:      float = 40.0
const SENSOR_PER_SHIP_PATROL:  float = 1.2
const SENSOR_MAX_RADIUS:       float = 220.0

const SENSOR_SIZE_RATIO_STAR:    float = 0.50
const SENSOR_SIZE_RATIO_STATION: float = 0.65
const SENSOR_SIZE_RATIO_PATROL:  float = 0.45

const FLEET_BLIP_RADIUS:       float = 5.0    # Punkt-Radius
# Blip-Farbe = Spielerfarbe des Besitzers (kein statischer Farbwert nötig)
# Aktuelle Sichtung: pulsierender Alpha (0.5–1.0, ~6 Hz)
# Vorherige Sichtung: statische Spielerfarbe, Alpha 0.45, Radius ×0.8

# Blip-Speicher: fleet_key → {pos: Vector2, turn: int, size_hint: String, owner_id: int}
var _fleet_blip_memory: Dictionary = {}
```

### Hilfsfunktion: Sensor-Quellen (`main.gd`)
```gdscript
func _get_sensor_sources() -> Array:
    var sources: Array = []
    for sys in systems:
        if sys.owner_id == current_player:
            sources.append({
                "pos": sys.global_position,
                "base": SENSOR_BASE_STAR,
                "per_ship": SENSOR_PER_SHIP_STAR,
                "size_ratio": SENSOR_SIZE_RATIO_STAR,
            })
    for station in stations:
        if station["owner_id"] == current_player and station["operative"]:
            sources.append({
                "pos": station["position"],
                "base": SENSOR_BASE_STATION,
                "per_ship": SENSOR_PER_SHIP_STATION,
                "size_ratio": SENSOR_SIZE_RATIO_STATION,
            })
    # Eigene Patrouillen als mobile Sensoren (schwächer als stationäre Systeme)
    for fleet in fleets_in_transit:
        if fleet.owner_id == current_player and fleet.is_patrol:
            var seg = _get_fleet_segment(fleet)
            if not seg.is_empty():
                # Sensorquelle liegt auf dem zurückgelegten Segment (Mitte des Zuges)
                sources.append({
                    "pos": seg["start"].lerp(seg["end"], 0.5),
                    "base": SENSOR_BASE_PATROL,
                    "per_ship": SENSOR_PER_SHIP_PATROL,
                    "size_ratio": SENSOR_SIZE_RATIO_PATROL,
                })
    return sources
```

### Integration in `_update_fog_of_war()` (`main.gd`)
Am Ende der Funktion (nach dem System-FoW-Loop), feindliche Flotten scannen:

```gdscript
# Radar-Blips: feindliche Flotten in Sensorbereich detektieren
if game_fow_enabled:
    var sources = _get_sensor_sources()
    for fleet in fleets_in_transit:
        if fleet.owner_id == current_player:
            continue
        var fpos = _get_fleet_current_pos(fleet)
        if fpos == Vector2.ZERO:
            continue
        var seg = _get_fleet_segment(fleet)
        if seg.is_empty():
            continue
        var signature := fleet.fighter_count + fleet.bomber_count * 1.5
        var best_hint: String = ""
        var best_blip_pos: Vector2 = Vector2.ZERO
        for src in sources:
            var r_detect := minf(src["base"] + src["per_ship"] * signature, SENSOR_MAX_RADIUS)
            var closest := _closest_point_on_segment(src["pos"], seg["start"], seg["end"])
            var dist := src["pos"].distance_to(closest)
            if dist > r_detect:
                continue
            # Detektiert — Blip-Position = Punkt nächster Annäherung
            if best_blip_pos == Vector2.ZERO:
                best_blip_pos = closest
            # Innenring: Größenkategorie bestimmbar
            if best_hint == "" and dist <= r_detect * src["size_ratio"]:
                best_hint = _fleet_size_hint(signature)
        if best_blip_pos != Vector2.ZERO:
            _fleet_blip_memory[_fleet_key(fleet)] = {
                "pos": best_blip_pos, "turn": current_turn, "size_hint": best_hint
            }
else:
    # FoW aus: alle Feindflotten als Blips an ihrer aktuellen Position, keine Größeninfo
    for fleet in fleets_in_transit:
        if fleet.owner_id == current_player:
            continue
        var seg = _get_fleet_segment(fleet)
        if not seg.is_empty():
            _fleet_blip_memory[_fleet_key(fleet)] = {
                "pos": seg["end"], "turn": current_turn, "size_hint": ""
            }
```

### Hilfsfunktion: Größenkategorie (`main.gd`)
```gdscript
func _fleet_size_hint(signature: float) -> String:
    if signature < 10.0:  return "klein"
    if signature < 30.0:  return "mittel"
    if signature < 60.0:  return "groß"
    return "massiv"
```

### Hilfsfunktion: minimaler Abstand Punkt → Liniensegment (`main.gd`)
```gdscript
## Gibt den Punkt auf dem Segment (a→b) zurück, der p am nächsten liegt.
func _closest_point_on_segment(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
    var ab := b - a
    var len_sq := ab.dot(ab)
    if len_sq < 0.0001:
        return a
    var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
    return a + ab * t
```

### Hilfsfunktion: Flottenpositionen für aktuellen Zug (`main.gd`)
```gdscript
## Gibt {start, end} zurück — Flottenposition zu Beginn und Ende des aktuellen Zuges.
## Leeres Dict wenn Positionen nicht bestimmbar.
## Unterstützt normale Transitflotten (source→target system) und Patrouillen (source→waypoint).
func _get_fleet_segment(fleet: Fleet) -> Dictionary:
    var src_pos = _get_entity_position(fleet.source_system_id)
    if src_pos == Vector2.ZERO:
        return {}
    var tgt_pos: Vector2
    if fleet.is_patrol:
        # Richtung hängt vom outbound-Flag ab: A→W oder W→A
        tgt_pos = fleet.waypoint if fleet.outbound else src_pos
        if not fleet.outbound:
            src_pos = fleet.waypoint
    else:
        tgt_pos = _get_entity_position(fleet.target_system_id)
        if tgt_pos == Vector2.ZERO:
            return {}
    var total := float(fleet.arrival_turn - fleet.departure_turn)
    var p_end   := clampf(float(current_turn - fleet.departure_turn) / total, 0.0, 1.0) \
                   if total > 0 else 1.0
    var p_start := clampf(float(current_turn - 1 - fleet.departure_turn) / total, 0.0, 1.0) \
                   if total > 0 else 0.0
    return {
        "start": src_pos.lerp(tgt_pos, p_start),
        "end":   src_pos.lerp(tgt_pos, p_end),
    }
```

### Blips zeichnen in `_draw_fleet_arrows()` (`main.gd`)
```gdscript
func _draw_fleet_arrows() -> void:
    # Eigene Flotten: voller Pfeil (bisherige Logik, unverändert)
    for fleet in fleets_in_transit:
        if fleet.owner_id != current_player:
            continue
        _draw_single_fleet_arrow(fleet)   # bisherige Logik auslagern

    # Blips aus Memory zeichnen (FoW-Off befüllt Memory ohne Radius-Check)
    for key in _fleet_blip_memory:
        var entry = _fleet_blip_memory[key]
        var base_color: Color = players[entry["owner_id"]].color
        if entry["turn"] == current_turn:
            # Pulsierendes Alpha (0.5–1.0, ~6 Hz) in Spielerfarbe
            var pulse: float = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006)
            draw_circle(entry["pos"], FLEET_BLIP_RADIUS,
                        Color(base_color.r, base_color.g, base_color.b, pulse))
        elif entry["turn"] == current_turn - 1:
            # Statische Spielerfarbe, gedimmt
            draw_circle(entry["pos"], FLEET_BLIP_RADIUS * 0.8,
                        Color(base_color.r, base_color.g, base_color.b, 0.45))
        # Ältere Einträge nicht zeichnen; werden beim nächsten FoW-Update bereinigt

    # Veraltete Einträge bereinigen (älter als Vorrunde)
    var to_erase: Array = []
    for key in _fleet_blip_memory:
        if _fleet_blip_memory[key]["turn"] < current_turn - 1:
            to_erase.append(key)
    for key in to_erase:
        _fleet_blip_memory.erase(key)
```

### Patrol-Routing (`game_session.gd`)

Neue Fleet-Felder: `is_patrol: bool`, `waypoint: Vector2`, `outbound: bool` (true = A→W,
false = W→A). Bei Ankunft am Wegpunkt: `outbound` umschalten, neue Transitzeit berechnen,
Flotte wieder in `fleets_in_transit` einreihen. Bei Ankunft in A: Patrouille erneut starten
(oder beenden, falls der Spieler sie abgebrochen hat).

### Abfang-Kollisionserkennung (`game_session.gd`)

Neuer Flottentyp: `is_intercept: bool`, `intercept_pos: Vector2`, `intercept_turn: int`.
Der Spieler schickt die Abfangflotte zu einer Koordinate; `intercept_turn` gibt die Runde an,
in der sie dort eintrifft (berechnet aus Distanz / Geschwindigkeit).

```
const INTERCEPT_RADIUS: float = 25.0   # Kollisionsradius im freien Raum
```

Jede Runde in `_resolve_transit()`: Für jede Abfangflotte und jede feindliche Patrouille
(und Transitflotte) Segmente berechnen, Segment-zu-Segment-Mindestabstand prüfen:

```
if seg_distance(intercept_seg, target_seg) ≤ INTERCEPT_RADIUS:
    → Kampf ohne Defender-Bonus
    → Gewinner: Patrouille fliegt weiter / Transitflotte fliegt weiter
    → Abfangflotte: immer vernichtet
```

Wenn Abfangflotte `intercept_turn` erreicht ohne Treffer: vernichtet.

---

## Multiplayer-Anpassung

Im Multiplayer übernimmt der Server die Sensorberechnung. Der Serializer
(`serialize_for_player`) muss für erkannte Feindflotten **nur die detektierte Position**
senden — nicht Quelle/Ziel.

Vorgeschlagenes Format im Fleet-Dict:
```json
{
  "detected_pos": {"x": 340.0, "y": 215.0},
  "detected_turn": 7,
  "owner_id": 2
}
```

Der Server berechnet beim Serialisieren pro Spieler, welche Feindflotten detektiert sind
und sendet nur `detected_pos` + `owner_id` (kein `source_system_id`, kein `target_system_id`,
keine Truppenzahl). Der Client befüllt `_fleet_blip_memory` aus diesen Einträgen.

Zusätzlich muss der Server den **Blip-History** (Vorrundenposition) für jeden Spieler
speichern, da der Client nach einem Zug seinen State komplett vom Server bezieht.

> **Hinweis**: Diese Server-seitige Blip-History ist die aufwändigste Änderung im MP-Pfad.
> Sie erfordert eine neue Datenstruktur in `GameSession` und einen eigenen Serialisierungspfad.
> SP/Hotseat sind davon nicht betroffen.

---

## Save/Load

`_fleet_blip_memory` muss in den Spielstand gespeichert werden, damit die Vorrundenblips
nach dem Laden korrekt angezeigt werden. Einträge mit `turn < current_turn - 1` werden beim
Laden verworfen.

---

## Designentscheidungen

### 1. Bomber-Signatur
Bomber haben eine höhere Radarsignatur als Fighter (schwerere Antriebe, größere Struktur).

```gdscript
func _fleet_signature(fleet: Fleet) -> float:
    return fleet.fighter_count + fleet.bomber_count * 1.5
```

Wird überall statt `fleet.get_total_ships()` verwendet.

### 2. Blip bei FoW-Off
Feindflotten werden auch bei deaktiviertem FoW als Blips dargestellt — konsistentes
Erscheinungsbild, keine Sonderlogik für Pfeile. Der Sensorradius-Check entfällt; alle
Feindflotten-Blips werden ohne Reichweitenbeschränkung gezeichnet.

### 3. Blip bei System-Verlust
Kein Sonderfall. Wenn ein System erobert wird, liefert es ab der nächsten Runde keine neuen
Blips mehr. Vorhandene Memory-Einträge laufen nach `current_turn - 1` natürlich ab.

### 4. Tooltip auf Blip
Ein Hover-Tooltip erscheint bei Mausnähe zu einem Blip: **„Unbekannte Flotte detektiert"**.

Der Tooltip-Text hängt vom `size_hint` im Memory-Eintrag ab:

| `size_hint` | Tooltip |
|-------------|---------|
| `""` | „Unbekannte Flotte detektiert" |
| `"klein"` | „Kleiner Verband detektiert" |
| `"mittel"` | „Mittleres Geschwader detektiert" |
| `"groß"` | „Großer Verband detektiert" |
| `"massiv"` | „Massive Flotte detektiert" |

`size_hint == ""` tritt auf wenn die Flotte im Außenring liegt oder FoW deaktiviert ist.
Siehe Abschnitt „Unscharfe Größeninformation" für die vollständige Logik.

---

## Aufklärungspatrouillen

### Grundidee

Eine Patrouille ist eine Flotte auf einer **kontinuierlichen A↔B-Route**, bei der mindestens
ein Endpunkt außerhalb des eigenen Sichtbereichs liegt. Der strategische Wert entsteht
ausschließlich im dunklen Raum: Patrouillieren zwischen zwei eigenen Sternen, die sich
ohnehin gegenseitig sehen, bringt keinen Mehrwert über das bestehende FoW-System hinaus.

Interessant wird die Patrouille, wenn sie in **neutrales oder feindliches Gebiet** vordringt:
- Sie **deckt Systeme** auf, die bisher im Dunkeln lagen (normales FoW-Sichtfeld um die
  aktuelle Flottenposition)
- Sie **detektiert feindliche Flotten** in Transit (Konzept-B-Radar um die aktuelle Position)

### Patrouille als mobiler Sensor

Die Patrouille fügt ihre interpolierte Position als **dritten Quelltyp** in beide
Sichtbarkeitsberechnungen ein:

```
scan_positions (FoW-Systemsicht):
  eigene Systeme  ← bisher
  operative Stationen  ← bisher
  Patrouillenpositionen  ← neu

sensor_sources (Konzept-B-Flottenradar):
  Sterne:    base=50,  per_ship=1.5,  size_ratio=0.50
  Stationen: base=90,  per_ship=2.5,  size_ratio=0.65
  Patrouille: base=40, per_ship=1.2,  size_ratio=0.45  ← neu, schwächer als Stern
```

Die Patrouille ist ein schwächerer Sensor als ein stationäres System — sie hat keine
fest installierte Anlage. Dafür ist sie mobil und deckt Gebiete ab, die kein System erreicht.

Für die Sichtbarkeitsberechnung wird das **Segment-Minimum** verwendet (wie bei der
Feindflotten-Detektion): die Patrouille "streift" ihren Sensorbereich über den zurückgelegten
Weg des Zuges, sodass auch Objekte am Rand des Sensorbereichs zuverlässig erfasst werden.

### Zwei-Zonen-Systemaufklärung (EF-17a)

Der FoW-Scan der Patrouille unterscheidet zwei konzentrische Zonen:

```
Äußere Zone (sensor_r):        System sichtbar, aber Truppenzahlen = "?"
Innere Zone (sensor_r × 0.4):  Exakte Fighter/Bomber/Batterien in system_memory
```

Im inneren Bereich fliegt die Patrouille nah genug, um ein System direkt einzusehen —
Passive-Optik, Emissionsanalyse. Das erzeugt echte strategische Entscheidungen:

- **Weiter Weg + kleines Kontingent** → nur äußere Zone → Sichtbarkeit, keine Zahlen
- **Nahe Route + mittleres Kontingent** → innere Zone → vollständige Aufklärung
- **Große Patrouille** → großer Sensor → innere Zone deckt mehr Gebiet, aber höhere Signatur

Der innere Kreis wird im Dispatch-Preview und bei ausgewählter Patrouille als hellerer
Bogen über dem äußeren Detektionskreis gezeichnet.

### Eigene Detektierbarkeit

Die Patrouille ist selbst eine Flotte mit einer Signatur — der Gegner kann sie mit seinen
Sensoren als Blip sehen. Eine große Patrouille ist schwerer zu verbergen als eine kleine.
Das schafft eine echte Abwägung:

| Patrouillengröße | Sensorreichweite | Eigene Signatur | Risiko bei Entdeckung |
|---|---|---|---|
| Klein (5–10 Schiffe) | Gering | Niedrig | Kaum detektierbar, leicht vernichtbar |
| Mittel (20–30 Schiffe) | Mittel | Mittel | Detektierbar, kann sich behaupten |
| Groß (50+ Schiffe) | Hoch | Hoch | Gut sichtbar, stark |

### Konfiguration: Wegpunkt-basierte Route

Eine Aufklärungspatrouille fliegt von einem **eigenen System A** zu einem
**frei wählbaren Koordinaten-Wegpunkt W** im Raum — und wieder zurück. W ist kein bekanntes
System; der Spieler klickt einen Punkt auf der Karte im dunklen Raum.

```
Eigenes System A  ●————————————→ W (leerer Raum)
                  ←————————————
```

Systeme im Sensorbereich entlang der Route werden aufgedeckt — das sind Entdeckungen, keine
Ziele. Der Wegpunkt W selbst ist ein Koordinatenpunkt, kein Systemknoten.

Technisch: neuer Auftragstyp mit `waypoint: Vector2` statt `target_system_id`. Die Flotte
wird wie eine normale Transit-Flotte behandelt, aber ihr „Zielsystem" ist eine Koordinate.
Ankunft am Wegpunkt → sofortige Rückkehr nach A. Das erfordert eine neue Fleet-Variante
(`is_patrol: bool`, `waypoint: Vector2`) und entsprechende Anpassungen in `game_session.gd`.

> **Mehrere Wegpunkte** (z.B. A→W1→W2→A) wären prinzipiell sinnvoll für größere
> Abdeckungsdreiecke, sind aber als Folgefeature einzustufen: Der UI-Aufwand
> (sequenzielles Setzen, Reihenfolge ändern) ist überproportional zum Mehrwert, da sich
> ähnliche Abdeckung bereits durch zwei separate Patrouillen von verschiedenen Sternen
> erreichen lässt.

### Risiko: Entdecktes System auf der Route

Wenn die Patrouille auf ihrem Weg ein **feindlich besetztes System aufdeckt, das direkt auf
ihrer Route liegt**, kommt es beim Eintreffen zum normalen Kampf — genau wie bei jeder anderen
angreifenden Flotte. Das ist kein Sonderfall, sondern das bestehende Kampfsystem.

Die Patrouille weiß vorher nicht, was an ihrem Wegpunkt oder entlang der Route liegt. Das
Risiko ist bewusst einkalkuliert: Wer tief in unbekanntes Gebiet aufklärt, kann auf
feindliche Systeme stoßen.

**Nach Kampf an entdecktem System:**
- Patrouille gewinnt → Überlebende landen am System, Patrouille-Route endet (normaler Systemkampf-Ausgang: Flotte bleibt am eroberten System)
- Patrouille verliert → vernichtet, Route endet

### Abfangen im freien Raum

Aus zwei aufeinanderfolgenden Blips kennt der Spieler **Richtungsvektor und Geschwindigkeit**
der Patrouille. Mit diesen Informationen kann er hochrechnen, wo die Patrouille in N Runden
sein wird, und eine Abfangflotte zu genau dieser **Koordinate** schicken.

```
Blip T-1: ●          Blip T: ●         Extrapoliert T+1: ●?
              →             →
Abfangflotte: ————————————————→ [Koordinate]
```

#### Gilt für Patrouillen und Transitflotten

Die Abfang-Mechanik ist nicht auf Patrouillen beschränkt. Wenn eine eigene Patrouille
eine **feindliche Transitflotte** als Blip detektiert, kann der Spieler genauso eine
Abfangflotte zur extrapolierten Koordinate schicken.

Transitflotten fliegen **geradeaus** zu ihrem Ziel — keine Richtungsänderung am Wegpunkt.
Das macht die Positionsextrapolation **zuverlässiger** als beim Patrouillienabfang:
Zwei Blips auf eine Transitflotte liefern Richtung und Geschwindigkeit, und der Kurs
bleibt garantiert konstant. Die Belohnung für gute Aufklärung durch eine Patrouille
ist damit direkt verwertbar.

Die Kampfregeln und das Verlustrisiko gelten identisch (siehe Tabelle unten).

#### Kollisionserkennung

Jede Runde berechnet `game_session.gd` für jede Abfangflotte und jede Patrouille die
interpolierte Position. Wenn der Abstand zweier Flotten ≤ `INTERCEPT_RADIUS` (Vorschlag: 25 px),
wird Kampf ausgelöst. Die Prüfung erfolgt **segmentbasiert** (Zuganfang → Zugende beider Flotten)
analog zum Radar-Snapshot — damit können sie sich nicht im selben Zug „durchfliegen".

#### Kampfauflösung im freien Raum

Kein Defender-Bonus (keine befestigte Position). Ergebnis:

| Ausgang | Zielfotte (Patrouille oder Transit) | Abfangflotte |
|---------|-------------------------------------|--------------|
| Abfänger verfehlen Ziel (falsche Koordinate) | fliegt weiter | **vernichtet** |
| Kampf — Zielflotte gewinnt | fliegt weiter | **vernichtet** |
| Kampf — Abfänger gewinnen | **vernichtet** | **vernichtet** (kein Heimweg im freien Raum) |

Abfangen ist immer ein **Opfer**: Die Abfangflotte kehrt in keinem Fall zurück. Der Gewinn
liegt darin, die Patrouille zu zerstören — nicht darin, eigene Schiffe zu retten.

Das macht jeden Abfangversuch zu einer echten Entscheidung: Ist die feindliche Patrouille
es wert? Wie sicher ist die Positionsschätzung?

#### Geschwindigkeit als Schutz und Risiko

Schnellere Patrouillen (reine Fighter) sind schwerer zu treffen — sie legen pro Runde mehr
Strecke zurück, sodass ein Positionsfehler des Abfängers größer ins Gewicht fällt. Gleichzeitig
sind sie kürzer im feindlichen Sensorbereich sichtbar, was die Grundlage für die
Extrapolation verschlechtert.

Langsamere Patrouillen (mit Bombern) sind besser vorhersagbar und länger detektierbar —
leichteres Ziel, aber mit mehr Feuerkraft im Kampf.

```
Schnelle Patrouille (Fighter):  ●————————————————→ W   große Positionsunsicherheit nach 2 Runden
Langsame Patrouille (Bomber):   ●————→              W   besser vorhersagbar, höhere Signatur
```

### Schildlinien als Patrouillenschranke

> **Anmerkung:** Schildlinien werden in diesem Kontext taktisch interessant. Eine Schildlinie
> zwischen zwei Systemen mit ≥ 2 Batterien bildet eine **natürliche Aufklärungsbarriere**:
>
> - Die beiden Ankersysteme der Linie decken mit ihren Sensorradien den Korridor zwischen
>   ihnen ab — eine vorbeifliegende Patrouille wird fast zwingend von einem oder beiden
>   Sensoren erfasst.
> - Zusätzlich greift die **Schildlinien-Attrition**: Flotten, die den Korridor passieren,
>   erleiden Verluste. Eine Aufklärungspatrouille, die durch eine gut verteidigte Schildlinie
>   fliegt, wird geschwächt und ist nach der Passage leichter vernichtbar.
>
> Damit werden Schildlinien nicht nur zur Verteidigung eigener Systeme attraktiv, sondern auch
> als **Kontrollmittel für strategische Korridore**: Wer eine Schildlinie zwischen zwei
> Grenzsternen errichtet, sichert automatisch Detektion und Attrition für feindliche
> Patrouillen, die diesen Korridor nutzen wollen.

### Strategische Szenarien

**Kartierung vor Angriff:** Patrouille in Richtung vermuteter feindlicher Systeme —
deckt deren Position und Truppenbewegungen auf, bevor die eigene Angriffsflotte losfliegt.
Risiko: Patrouille stößt direkt auf feindliches System und wird im Kampf vernichtet.

**Korridor-Überwachung:** Wegpunkt tief im Niemandsland, zwischen eigener Grenze und
vermutetem Feindgebiet. Schlägt Alarm (Blip-Sichtung), wenn feindliche Flotten diesen
Korridor durchqueren — bevor sie den eigenen Sichtbereich erreichen.

**Stealth-Aufklärung:** Kleine Fighter-Patrouille (niedrige Signatur) fliegt unentdeckt
tief in feindliches Gebiet. Der Gegner sieht keinen Blip, kann nicht gezielt reagieren.
Schwach im Kampf, wenn sie auf ein besetztes System trifft.

**Gegenaufklärung:** Eigene Patrouille in dasselbe Gebiet schicken, das der Feind abklappert —
man sieht die feindliche Patrouille als Blip und weiß, in welcher Richtung er aufklärt.
Mit zwei Blips lässt sich eine Abfangflotte zur extrapolierten Position schicken und die
feindliche Patrouille vernichten — auf eigenes Verlustrisiko.

### Auswirkung auf die Gesamtbewertung

Mit Patrouillen als Aufklärungsmittel schließt Konzept B die wichtigste Lücke — fehlende
Handlungsmöglichkeit auf Blip-Information. Die Kombination aus stationärem Radarnetz und
mobilen Aufklärungsflotten schafft ein eigenständiges, taktisch reiches System, das Konzept A
qualitativ übertrifft: Konzept A zeigt dir Flotten, die *bereits deine Systeme ansteuern*.
Konzept B + Patrouillen ermöglicht aktive Aufklärung in dunklem Raum — und damit Information
über Bedrohungen, *bevor* sie in deinen Sichtbereich eintreten.

---

## Vergleich Implementierungsaufwand

| Aspekt | Konzept A | Konzept B (Radar) | + Patrouillen | + Abfangen |
|--------|-----------|-------------------|---------------|------------|
| `main.gd` Änderungen | Gering | Mittel | Mittel+ | Mittel+ |
| `game_state_serializer.gd` | Keine | Mittel | Mittel | Mittel |
| `game_session.gd` | Keine | Mittel (Blip-History) | Mittel+ (Patrol-Routing) | Groß (Kollisionserkennung, neuer Flottentyp) |
| Save/Load | Keine | Gering | Gering | Gering |
| Gesamtaufwand | Klein | Mittel–Groß | Groß | Sehr Groß |

Alle Stufen bauen aufeinander auf und sind einzeln spielbar. Empfohlene Reihenfolge:
**Radar-Blips → Patrouillen → Abfangen**. Jede Stufe nutzt denselben Segment-Code-Pfad.

---

## Verifikation

### Radar-Blips
1. Großes Geschwader (80 Schiffe) fliegt an eigenem System vorbei → roter Blip am Punkt
   nächster Annäherung in Runde X; falls auch in Runde X+1 im Sensorbereich: grauer Blip
   (Runde X) + neuer roter Blip (Runde X+1).
2. Kleine Flotte (5 Schiffe) fliegt an demselben System vorbei → kein Blip (Signatur zu
   klein, Sensorradius reicht nicht).
3. Flotte mit 2-Runden-Transit, deren Weg den Sensorbereich nur in der Mitte des Zuges
   berührt → trotzdem detektiert (Segment-Minimum-Distanz ≤ r_detect), Blip am Punkt
   nächster Annäherung.
4. Station detektiert Flotte, die ein benachbartes System (ohne Station) nicht erkennen würde.
5. Nach 2 Runden ohne Detektierung: Memory-Eintrag wird bereinigt, kein Blip mehr.
6. FoW aus → alle Feindflotten als Blips ohne Reichweitenbeschränkung (gleiche Darstellung,
   kein Sensorradius-Check).

### Patrouillen
7. Patrouille auf Route A→W→A deckt ein System auf, das auf halber Strecke liegt und
   bisher im Dunkeln war → System erscheint in der Runde, in der die Patrouille
   nah genug vorbeifliegt.
8. Patrouille detektiert feindliche Transitflotte im dunklen Raum → Blip erscheint,
   kein Pfeil, kein Ziel sichtbar.
9. Patrouille stößt auf feindliches System direkt auf ihrer Route → normaler Kampf,
   Patrouille-Route endet unabhängig vom Ausgang.
10. Feindliche Patrouille fliegt an eigenem System vorbei → wird als Blip sichtbar
    (eigene Signatur der Patrouille bestimmt Sensorradius).

### Abfangen
11. Zwei Blips einer feindlichen Patrouille vorhanden → Abfangflotte zur extrapolierten
    Koordinate schicken → Patrouille trifft ein → Kampf ohne Defender-Bonus →
    Patrouille fliegt weiter (wenn gewonnen), Abfänger immer vernichtet.
12. Abfangflotte zu falscher Koordinate geschickt (Patrouille nicht dort) →
    Abfangflotte vernichtet, Patrouille fliegt weiter.
13. Patrouille detektiert feindliche Transitflotte → zwei Blips → Abfangflotte zu
    extrapolierter Position → Transitflotte hat konstanten Kurs → Treffer zuverlässiger
    als beim Patrouillienabfang.

---

## Bewertung

### Thematische Passung

Das Radar-Snapshot-Modell ist **thematisch stark**: Sterne und Stationen als Sensornetzwerk,
flottengrößenabhängige Signaturen, Außenring/Innenring-Zonen — das klingt und fühlt sich nach
Science-Fiction-Weltraumkrieg an. Die Idee, dass ein kleines Bombergeschwader unbemerkt an
einem System vorbeifliegen kann, während eine massive Flotte schon aus großer Entfernung
auffällt, ist intuitiv nachvollziehbar und bereichert das Spielgefühl narrativ.

Stationen erhalten durch bessere Sensoren (`size_ratio = 0.65` vs. `0.50`) einen weiteren
strategischen Wert jenseits ihrer defensiven Funktion — das passt gut in das bestehende
System, das Stationen ohnehin als High-Investment-Asset positioniert.

### Spielmechanischer Mehrwert

**Stärken:**
- Kleine Flotten können unentdeckt operieren → neue taktische Option (Stealth-Bomber)
- Sensorabdeckung als eigene strategische Ressource → Stationen lohnen sich mehr
- Unsicherheit über Feindpositionen erzeugt Spannung auch außerhalb direkter Kämpfe
- Die Bomber-Signatur (×1.5) macht die Flottenkomposition taktisch relevanter
- **Abfangen im freien Raum** macht Blip-Information direkt handlungsleitend: zwei Blips
  liefern Richtung und Geschwindigkeit, der Spieler kann eine Abfangflotte zur extrapolierten
  Position schicken. Die Entscheidung ist risikoreich (Abfänger immer vernichtet) und
  erfordert gute Lageeinschätzung — das erzeugt echte Spannung.

**Schwächen:**
- Das interessanteste Szenario — **zwei Blips, die eine Bewegungsrichtung andeuten** — ist
  konstruktionsbedingt nur bei längeren Vorbeiflügen garantiert. Im typischen Spielverlauf
  (kurze Transits, Sensor nur kurz berührt) sieht man oft nur Einzelblips, aus denen keine
  Richtung ableitbar ist.
- ~~Diskretheitsproblem~~ (gelöst): Die Detektierung verwendet die **minimale Distanz des
  Flugsegments** (Zuganfang → Zugende) zum Sensor, nicht einen diskreten Positionspunkt.
  Jede Flotte, die den Sensorbereich auch nur kurz berührt, wird zuverlässig erkannt.
  Angezeigte Position ist der Punkt nächster Annäherung auf dem Segment.
- ~~Blip kaum handlungsleitend~~ (gelöst durch Abfang-Mechanismus und Patrouillen).

### Passung zum bestehenden Spielsystem

Das Spiel hat bereits mehrere Informationsschichten (FoW-Sichtbereich, System-Memory,
Schild­linien, Rebellionsstatus). Konzept B fügt ein **weiteres paralleles System** hinzu, das
eigene Regeln, eigene Radien und eigene Darstellungslogik mitbringt.

Im Vergleich: Konzept A (Endpunkt-basiert) fügt sich nahtlos in das bestehende FoW-System ein —
es nutzt dieselbe Sichtbereichs-Definition (`MAX_SYSTEM_DISTANCE`) und dieselbe Visible-IDs-
Logik, die für Systeme bereits existiert. Konzept B erfordert ein konzeptionell neues Modell,
das Spieler erst erlernen müssen: Sensorradien, Signaturen, Innen-/Außenring, Snapshot-Timing.

### Implementierungsaufwand vs. Spielwert

Der Aufwand für Konzept B ist erheblich höher als für Konzept A — besonders im Multiplayer,
wo der Server eine Blip-History pro Spieler mitführen und serialisieren muss, und wo das
Fleet-Dict ein neues Format erhält (`detected_pos`, keine `source`/`target`). Das sind
strukturelle Änderungen an `GameStateSerializer` und `GameSession`, die Risiken für
bestehende Funktionalität (Save/Load, Reconnect) tragen.

Der Spielwert rechtfertigt diesen Aufwand — besonders in der vollständigen Ausbaustufe
(Radar + Patrouillen + Abfangen), die ein geschlossenes taktisches System bildet. Der
stufenweise Aufbau verteilt das Risiko: jede Stufe ist für sich spielbar.

### Zukunftspotenzial

Die unscharfe Größeninformation (Innen-/Außenring, Kategorien) ist ein eigenständig
interessanter Mechanismus, der auch in Konzept A nachgerüstet werden könnte — als Erweiterung
der dortigen Sichtbarkeitslogik (z.B. Größenkategorie für sichtbare Feindflotten anzeigen).

### Fazit

Konzept B ist **thematisch überzeugend** und mit Patrouillen + Abfangen auch **spielmechanisch
vollständig**: Die Informationskette Aufklärung → Lageeinschätzung → Gegenaktion ist
geschlossen. Konzept A liefert weniger atmosphärische Tiefe, aber einfachere Implementierung
und direktere Information — sinnvoll als Einstiegsstufe oder wenn der Aufwand für das
vollständige Konzept B zu hoch ist.

**Empfehlung ohne Patrouillen:** Konzept A als Basisimplementierung; Elemente aus Konzept B
(Stationen als bessere Sensoren, Größenkategorien) als spätere Ergänzung prüfen.

**Empfehlung mit Patrouillen + Abfangen:** Konzept B übertrifft Konzept A qualitativ deutlich.
Das Zusammenspiel aus stationärem Radarnetz, mobilen Aufklärungspatrouillen und koordinatenbasiertem
Abfangen im freien Raum schafft ein eigenständiges taktisches System: Aufklärung → Lageeinschätzung
→ riskante Gegenaktion. Jede Komponente stärkt die anderen. Aufwand ist erheblich, aber stufenweise
umsetzbar: Radar-Blips → Patrouillen → Abfangen als aufbauende Folgefeatures.
