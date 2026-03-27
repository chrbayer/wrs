# FUT-29 — Bündnissystem: Planungsdokument

> Status: Planung vollständig — bereit zur Implementierung
> Branch: `feature/fut-23-touch-controls`

---

## Überblick

Ein Spieler kann einem anderen ein Bündnis anbieten. Beide verhandeln kooperativ über Konditionen (Kündigungsfrist, Schiffszahlungen). Nach beiderseitiger Zustimmung tritt das Bündnis sofort in Kraft und die Schiffszahlungen werden unmittelbar abgeschickt.

---

## Phasen-Einteilung

| Phase | Inhalt | Status |
|-------|--------|--------|
| **1** | Verhandlungs-UI, Angebot/Änderung/Zustimmung, Flottenübertragung als Zahlung, Bündnisanzeige, Kündigung mit Frist, Savegame-Integration | ✅ Fertig |
| **2** | Non-Aggression-Erzwingung: Flotten auf verbündete Sterne/Stationen werden blockiert (Client + Server), verbündete Flotten können nicht abgefangen werden, verbündete Schildlinien wirken nicht auf verbündete Flotten | ✅ Fertig |
| **3** | Shared Vision: alle verbündeten Sterne/Stationen immer sichtbar mit vollen Sensordaten; verbündete Flotten als Blips sichtbar (ohne Sensorreichweitenbeschränkung); verbündetes Territorium löscht FoW-Overlay | ✅ Fertig |
| **4** | Allianz-Kooperation: alle Radar-Blips des Verbündeten sichtbar (geteiltes Sensornetz), Garrison auf verbündeten Sternen (Flottenankunft landet statt zu kämpfen), verbündete Stationen bei Bündnisschluss aufgedeckt, verbündete Stationen tragen zur Batterieunterstützung bei | ✅ Fertig |
| **5** | Flottengeschenke innerhalb eines aktiven Bündnisses (freiwillige Transfers zwischen Verbündeten außerhalb der Gründungszahlung); AI-Bündnislogik | ✅ Fertig (Flottengeschenke; KI-Logik verschoben) |

---

## Geklärte Fragen

**F-01 — Verhandlungsprotokoll: kooperativ mit Zustimmungs-Tracking** ✅
Beide Seiten können das laufende Angebot jederzeit gleichwertig abändern. Eine bereits erteilte Zustimmung wird automatisch zurückgezogen, sobald die andere Seite eine Änderung vornimmt, damit der Partner die Änderung reviewen kann. Das Bündnis kommt zustande, wenn beide Seiten gleichzeitig zugestimmt haben.

**F-02 — Angebots-Ablauf: 10 Runden, fest** ✅
Ein Angebot läuft nach 10 Runden automatisch komplett ab. Der Countdown ist pro Verhandlung nicht konfigurierbar. Bei Ablauf wird die Verhandlung beendet; ein neues Angebot muss erstellt werden.

**F-03 — Mehrere offene Verhandlungen: ja, wenn UI es erlaubt** ✅
Grundsätzlich möglich (z.B. A verhandelt gleichzeitig mit B und C). Maximal 1 aktives Bündnis pro Spieler (F-09). Solange eine Verhandlung läuft, kann noch kein Bündnis abgeschlossen werden.

**F-04 — Schiffszahlung: Betrag verhandelbar, Logistik vor Zustimmung** ✅
Das Angebot enthält nur den Betrag (X Fighter, Y Bomber). Bevor ein Spieler zustimmt, muss er Quellen (ein oder mehrere eigene Sterne mit ausreichend Schiffen) und ein Ziel (ein Stern des Empfängers) definieren. Die Zustimmung-Schaltfläche ist erst aktiv, wenn alle Zahlungsdetails vollständig ausgefüllt sind. Kann die Zahlung bei Zustimmung nicht mehr erfüllt werden (F-05), kommt das Bündnis nicht zustande.

**F-05 — Zahlungsausfall: Bündnis kommt nicht zustande** ✅
Kein vereinbarter Quellstern — die Quellauswahl ist Sache des Spielers (vor Zustimmung). Wenn bei der Zustimmung nicht genug Schiffe auf den gewählten Quellsternen vorhanden sind, kommt das Bündnis nicht zustande. Keine Verschiebung, keine Teilzahlung.

**F-06 — Eigentümer der Flotte während der Reise: sofort Empfänger** ✅
Die Flotte gehört ab Abflug dem Empfänger (Option a). Sie verhält sich wie eine normale Flotte des Empfängers: kann auf dessen Sternen anlanden, ist in seinem FoW-Bereich sichtbar, kämpft für ihn.

**F-07 — Non-Aggression: erzwungen** ✅
Ein aktives Bündnis verhindert mechanisch Angriffe auf verbündete Sterne. Andere eigene oder neutrale Sterne können weiterhin als Basis genutzt werden. Implementierung: das Absenden einer Flotte auf einen verbündeten Stern wird serverseitig abgelehnt (Fehler-Rückmeldung). → Phase 2 (nach Phase 1).

**F-08 — Kündigung: laufende Zahlungsflotten bleiben** ✅
Flotten, die als Zahlung bereits abgeflogen sind, werden normal zugestellt. Sie gehören dem Empfänger (F-06) und können nicht zurückgerufen werden.

**F-09 — Mehrfach-Bündnisse: maximal 1 pro Spieler** ✅
Bei bis zu 4 Spielern machen Mehrfachbündnisse keinen Sinn. Jeder Spieler kann maximal 1 aktives Bündnis haben. Mehrere gleichzeitige *Verhandlungen* sind möglich (F-03), aber sobald eines abgeschlossen wird, sind alle anderen automatisch beendet.

**F-10 — KI-Integration: eigene Phase, niedrige Prio** ✅
KI-Bündnislogik (Auto-Antwort, taktische Bewertung) ist zusammen mit Allianz-Flottengeschenken als Phase 5 vorgesehen.

**F-12 — UI-Einstiegspunkt: eigenes Diplomatie-Panel** ✅
Neuer HUD-Button öffnet ein dediziertes Diplomatie-Panel. Chat-Integration nur begleitend (z.B. System-Nachricht im Chat bei Bündnisschluss), keine direkte Steuerung über den Chat.

**F-13 — Hotseat: voller Support** ✅
Hotseat wird vollständig unterstützt. Es wird erwartet, dass inaktive Spieler nicht auf den Bildschirm des aktiven Mitspielers schauen.

**F-14 — Zielzustand des Zielterns bei Ankunft: irrelevant** ✅
Die Flotte verhält sich nach normalen Regeln: gehört der Stern beim Eintreffen dem Empfänger, wird die Garnison verstärkt; gehört er inzwischen einem Dritten, wird angegriffen. Das Bündnis selbst ist davon unberührt.

**F-15 — Startverzögerung: entfällt** ✅
Der Parameter `start_in` (Verzögerung zwischen Zustimmung und Inkrafttreten) wird gestrichen. Das Bündnis tritt sofort mit der gegenseitigen Zustimmung in Kraft, Zahlungsflotten werden unmittelbar abgeschickt. Eine Verzögerung hat bei sofortiger Zahlung und erzwungenem Non-Aggression-Pakt keinen spielerischen Mehrwert.

---

**F-11 — Siegbedingung bei aktiven Bündnissen: Dom bleibt pro Spieler** ✅
Dom-Bedingungen bleiben pro-Spieler (Option c). Ein Verbündeter kann nicht durch die kombinierte Production des anderen die Siegschwelle erreichen. Das Bündnis hilft taktisch (Non-Aggression, Flottenübertragung), ist aber kein Sieg-Shortcut. Da man den Partner nicht angreifen kann, blockiert sein Anteil faktisch den eigenen Dom-Sieg — Dom-Bedingungen werden für verbündete Spieler schwerer als für Einzelspieler, ohne neue Schwellenwerte.

---

## Datenstruktur

### Server-State (`game_session.gd`)

```gdscript
# Laufende Verhandlungen
# negotiation_id -> {
#   player_a: int, player_b: int,
#   created_turn: int,
#   expires_turn: int,           # created_turn + 10
#   terms: {
#     notice_rounds: int,        # Kündigungsfrist in Runden
#     pay_a_fighters: int,       # A zahlt an B
#     pay_a_bombers: int,
#     pay_b_fighters: int,       # B zahlt an A
#     pay_b_bombers: int,
#   },
#   # Logistik: vor Zustimmung vom jeweiligen Spieler ausgefüllt
#   pay_a_sources: Array[{system_id: int, fighters: int, bombers: int}],
#   pay_a_target: int,           # system_id
#   pay_b_sources: Array[{system_id: int, fighters: int, bombers: int}],
#   pay_b_target: int,
#   approved_by: Array[int],     # player_ids die dem aktuellen Stand zugestimmt haben
# }
var _alliance_negotiations: Dictionary = {}

# Aktive Bündnisse
# alliance_id -> {
#   player_a: int, player_b: int,
#   formed_turn: int,
#   notice_rounds: int,
#   status: "active" | "terminating",
#   terminated_by: int,          # player_id (-1 = niemand)
#   termination_turn: int,       # Runde der Kündigung (-1 = keine)
# }
var _alliances: Dictionary = {}
```

### Netzwerk-Protokoll

```
Client → Server:
  { type: "alliance_negotiate",  target_id: int, terms: { notice_rounds, pay_a_fighters,
    pay_a_bombers, pay_b_fighters, pay_b_bombers } }
    → startet neue Verhandlung oder ändert bestehende (zieht gegnerische Zustimmung zurück)

  { type: "alliance_set_logistics", negotiation_id: str,
    sources: [{system_id, fighters, bombers}, ...], target: int }
    → Spieler legt Quellen und Ziel für seine eigene Zahlung fest

  { type: "alliance_approve",    negotiation_id: str }
    → Zustimmung zum aktuellen Stand (nur wenn Logistik vollständig)

  { type: "alliance_cancel_negotiation", negotiation_id: str }
    → Verhandlung abbrechen

  { type: "alliance_terminate",  alliance_id: str }
    → Kündigung einleiten

Server → Client (im game_state-Snapshot):
  negotiations: [ { negotiation_id, partner_id, terms, logistics_complete,
                    approved_by, expires_turn } ]
  alliances: [ { alliance_id, partner_id, status, notice_rounds,
                 termination_turn } ]

Server → Client (Push-Events):
  { type: "alliance_event",
    event: "negotiation_changed"   # andere Seite hat Terms geändert
         | "negotiation_approved"  # andere Seite hat zugestimmt
         | "negotiation_expired"   # 10-Runden-Ablauf
         | "negotiation_failed"    # Zahlung konnte nicht erfüllt werden
         | "formed"                # Bündnis zustandegekommen
         | "termination_notice"    # Partner hat Kündigung eingeleitet
         | "dissolved",            # Bündnis aufgelöst (Frist abgelaufen)
    negotiation_id: str,
    alliance_id: str,
    partner_id: int,
    details: { ... }
  }
```

### Turn-Resolution (Reihenfolge)

1. Abgelaufene Verhandlungen entfernen (`expires_turn <= current_turn`)
2. Bündnisse, bei denen beide zugestimmt haben und Logistik vollständig: Zahlungsflotten abschicken (unter Flagge des Empfängers), Bündnis als `active` eintragen
3. `terminating`-Bündnisse: Falls Frist abgelaufen → `dissolved`, Parteien benachrichtigen
4. (Phase 2) Non-Aggression-Verletzungen prüfen

---

## UI-Flows

```
[Diplomacy-Button in HUD] (eigener Button, alle Modi)
  └─ DiplomacyPanel
       ├─ Aktive Bündnisse
       │    └─ pro Bündnis: Partner | Status | Kündigungsfrist | [Kündigen]
       ├─ Laufende Verhandlungen
       │    ├─ empfangen: Konditionen anzeigen, eigene Logistik ausfüllen, [Zustimmen] / [Ablehnen]
       │    └─ gesendet: aktuellen Stand anzeigen, [Ändern] / [Abbrechen]
       └─ Neues Angebot
            ├─ Partner auswählen (nur Spieler ohne aktives Bündnis)
            ├─ Kündigungsfrist (Runden, Spinner, Min: 1)
            ├─ Zahlung A→B: Fighter, Bomber (0 = keine Zahlung)
            ├─ Zahlung B→A: Fighter, Bomber (0 = keine Zahlung)
            └─ [Angebot senden]

Logistik-Subpanel (vor eigener Zustimmung):
  ├─ Zu zahlen: X Fighter, Y Bomber
  ├─ Zieltern (Dropdown: eigene Sterne des Partners)
  ├─ Quelltern(e) + Stückzahl (mehrere möglich, Summe muss X/Y erreichen)
  └─ Vorschau: Verfügbare Schiffe je Stern
```

---

## Abhängigkeiten

| Komponente | Änderung |
|------------|----------|
| `game_session.gd` | `_alliance_negotiations`, `_alliances`; neue Handler; Turn-Resolution erweitern |
| `game_state_serializer.gd` | `negotiations` und `alliances` in Snapshot aufnehmen (gefiltert: nur eigene) |
| `network_client.gd` | Neue Sende-Methoden (`send_alliance_negotiate`, etc.) |
| `network_game_backend.gd` | Weitergabe der neuen Client-Aktionen |
| `main.gd` | Diplomacy-Panel, neue Signal-Handler für `alliance_event` |
| `player.gd` | Keine Änderung |
| `ship_types.gd` | Evtl. `ALLIANCE_NEGOTIATION_TURNS: int = 10` |
| Savegame | `_alliances` und `_alliance_negotiations` in `_save_mp_game` / `resume_from_save` |
| Lokalisierung (`ui_strings.gd`) | Alle UI-Texte DE/EN |

---

## Checkliste

- [x] Alle offenen Fragen (F-01–F-15) geklärt
- [x] Requirements (AL-01 ff.) in REQUIREMENTS.md geschrieben
- [ ] Protokoll in FUT-22-KONZEPT.md ergänzt
- [x] Phase 1 implementiert
- [x] Phase 2 implementiert (Non-Aggression-Erzwingung)
- [x] Phase 3 implementiert (Shared Vision)
- [x] Phase 4 implementiert (Allianz-Kooperation)
- [x] Phase 5 implementiert (Flottengeschenke; KI-Logik auf spätere Phase verschoben)
