# FUT-27 — In-Game Chat: Konzeptplan

## Überblick

Chat zwischen menschlichen Spielern — für geheime Absprachen und Diplomatie.
Gilt für Multiplayer (Server) und Hotseat (lokal).

---

## Scope

| Kontext | Global Chat | 1:1 Privat-Chat | Anonym |
|---------|:-----------:|:---------------:|:------:|
| MP Lobby (Warteraum) | ✅ permanent sichtbar | ❌ | ❌ |
| MP Spiel (laufend) | ✅ | ✅ | optional (Global only) |
| MP eliminiert | ✅ (lesen + schreiben) | ✅ | optional (Global only) |
| Hotseat Spiel | ❌ (Spieler im selben Raum) | ✅ versiegelt | – |

**Hotseat-Begründung**: Spieler, die im selben Raum sitzen, können direkt miteinander reden —
ein Global Chat wäre nutzlos. Stattdessen sind **versiegelte 1:1-Nachrichten** das Kernfeature:
geheime Absprachen, die nur der Empfänger lesen kann.

---

## UI-Konzept

- **C-Button** oben rechts (oder feste Ecke); öffnet/schließt das Chat-Panel.
- **Ungelesen-Indikator**: C-Button leuchtet cyan (BTN_ACTIVE-Farbe) bei neuen Nachrichten.
- **Collapsible Panel** (z.B. 300–350 px breit, volle Höhe), liegt über dem HUD.
- **Tabs** innerhalb des Panels:
  - „Global" — für alle sichtbar (nur MP)
  - Je ein Tab pro Spieler für 1:1 (werden erst bei Nachrichteneingang sichtbar oder durch Klick auf Spielername erreichbar)
- **Eingabezeile** unten im Panel + Senden-Button.
- **Mobilgeräte (Phase 1)**: Panel zeigt Nachrichten; Eingabe deaktiviert (virtuelle Tastatur noch ungelöst). Wird in einer späteren Phase aktiviert.
- **Lobby**: Chat ist permanent sichtbar (kein C-Button), nur Global, eigenes UI-Layout.

---

## Hotseat: Versiegelte Nachrichten

Da kein Server vorhanden — Chat läuft lokal in `main.gd`:

- Nachrichten in einer lokalen Array-Variable gespeichert, nach `recipient_id` gefiltert.
- **Versiegelung**: Nachrichten mit `recipient_id = N` werden erst angezeigt, wenn Spieler N
  seinen Zug beginnt (Transition Screen / Spielerwechsel-Bildschirm als natürlicher
  Übergabepunkt).
- Ungelesen-Indikator funktioniert identisch: C-Button leuchtet, sobald versiegelte Nachrichten
  für den aktiven Spieler vorhanden sind.
- Kein Global Chat im Hotseat (alle im selben Raum, kein Bedarf).

---

## Datenmodell (eine Nachricht)

```json
{
  "type": "chat_message",
  "game_code": "ABCD",
  "sender_id": 1,
  "sender_name": "Player 2",
  "recipient_id": -1,
  "text": "Allianz?",
  "turn": 7,
  "ts": 1711358412,
  "anonymous": false
}
```

- `recipient_id = -1` → Global
- `recipient_id = N` → 1:1 an Spieler N
- `turn` → Rundenreferenz für spätere Analyse/Auswertung
- `anonymous` → nur im Global Chat; Absender wird als „Anonymous" angezeigt, `sender_id` wird
  trotzdem auf dem Server gespeichert (kein echtes Anonym). In 1:1 immer `false`.
- Max. Nachrichtenlänge: **300 Zeichen** (serverseitig validiert; Client zeigt Zähler).

---

## Server-Architektur

Chat läuft immer über den WebSocket-Server (server_main.gd → game_session.gd):

```
Client --[chat_send]--> server_main.gd
  --> game_session._on_chat_send()
      --> validieren (max. 300 Zeichen, kein leerer Text)
      --> Nachricht in _chat_history[] speichern
      --> broadcast (global) oder gezielter send (1:1) an Empfänger
      --> [bei anonym: sender_id in Broadcast-Kopie durch -1 ersetzen]
```

**History-Cache**: `game_session` hält `_chat_history: Array[Dictionary]`.
Beim Join/Reconnect wird die gesamte History als `chat_history`-Block gesendet.
**Maximale History**: 1000 Nachrichten pro Spiel (großzügig, FIFO wenn überschritten).

---

## Neue Protokollnachrichten

| Richtung | `type` | Zweck |
|----------|--------|-------|
| Client → Server | `chat_send` | Neue Nachricht senden |
| Server → Client | `chat_message` | Einzelne Nachricht (live) |
| Server → Client | `chat_history` | Batch bei Join/Reconnect |

---

## Phasen

| Phase | Inhalt |
|-------|--------|
| **1** | Hotseat 1:1 Chat: UI-Panel, C-Button, Ungelesen-Indikator, versiegelte Nachrichten, Spielerwechsel-Übergabe, 300-Zeichen-Limit |
| **2** | MP Global Chat: Server-Protokoll, History-Cache (max. 1000) — UI aus Phase 1 wiederverwenden |
| **3** | MP 1:1 Chat: Tabs, gezieltes Routing, anonyme Absender in Global |
| **4** | Lobby Chat (permanent sichtbar, Global only, eigene UI) |
| **5** | Mobile Eingabe (virtuelle Tastatur) |
