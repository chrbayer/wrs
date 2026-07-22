# FUT-46 — Simultane Rundenauflösung (SP / MP / Sim einheitlich)

**Status:** Planung (2026-07-13). Kern-Auflösungsmodell-Umbau. Vor dem FUT-45-MP-Toggle-Batch.

## 1. Ziel / Modell

Ein einheitliches **simultanes** Rundenmodell für alle Modi:
1. **Runden-Anfang** = gemeinsamer Zustand (Snapshot).
2. **Alle entscheiden gegen diesen Zustand** — Menschen submitten, KIs rechnen (parallel/prefetch, in MP „von
   Anfang an"). Dabei wird **nichts sichtbar angewandt**.
3. **Wenn alle Entscheidungen da sind** → **alle Orders anwenden**, dann `_process_turn_end` (Kampf/Bewegung).
4. **Ergebnis erst danach sichtbar.**

## 2. Warum mechanisch unkritisch (aber KI-relevant)

**Flotten starten ohnehin in derselben Runde** (fleets-in-transit; Kampf/Bewegung passieren in
`_process_turn_end`, unabhängig von der Order-Reihenfolge). Der Umbau ändert also **nicht** Kampf/Mechanik —
nur die **Informationslage bei der KI-Entscheidung**: sequenziell-reaktiv (KI sieht die schon angewandten
Züge dieser Runde) → simultan (KI entscheidet auf Runden-Anfang). Kern-Prinzip: **erst ALLE Entscheidungen
sammeln (Zustand unverändert), dann ALLE anwenden** — kein expliziter Snapshot nötig, nur die Trennung
Gather↔Apply.

## 3. Ist-Zustand pro Modus

| Modus | Menschen | KI-Entscheidung | Ergebnis-Sichtbarkeit |
|-------|----------|-----------------|-----------------------|
| **MP** (`game_session._resolve_turn`) | collect (start-of-round) ✅ | **bei Auflösung, NACH Menschen-Orders** → reaktiv ❌; kein Prefetch | erst nach Auflösung ✅ |
| **Sim** (`simulation_runner`) | — | **sequenziell** (`for pid: entscheiden+anwenden`) → reaktiv ❌ | — |
| **SP-Single** (`main.gd`) | 1 Mensch, sofort sichtbar | LLM prefetched (start-of-round) ✅; Heuristik zur Zug-Zeit reaktiv ❌ | eigene Orders sofort sichtbar |
| **SP-Hotseat (mehrere Menschen)** | sequenziell (Mensch 2 sieht Mensch 1) ❌ | — | sofort ❌ |

## 4. Umbau pro Modus

### 4.1 Sim (zuerst — am gekapseltsten, ermöglicht direkt die Re-Validierung)
Zwei-Phasen-Loop: **Phase 1** alle Entscheidungen sammeln (Zustand bleibt Runden-Anfang, da nichts angewandt
wird), **Phase 2** alle anwenden, dann `_process_turn_end`.
- LLM: `execute_turn_async` liefert schon nur die Decisions (Gather); `apply_decisions`/`_apply_diplomacy`/
  `_post_llm_chat` = Apply.
- Heuristik: `GameSession.apply_ai_orders` **rechnet UND wendet an** → aufsplitten in
  „compute_ai_decisions" (nur `AiController.execute_turn`) + „apply". Gemeinsamer Helfer.

### 4.2 MP (`game_session`)
- **KI-Prefetch bei Rundenbeginn** (server-seitig, parallel): sobald die Runde offen ist, KI-Decisions auf
  Runden-Anfang berechnen (nicht erst bei der Auflösung). `_show_player_transition`-return-in-server_mode
  aufheben bzw. eigener Server-Prefetch.
- `_resolve_turn`: statt KI bei Schritt 3 zu rechnen → die **prefetchten** Decisions anwenden. Reihenfolge:
  erst alle Decisions (Mensch+KI, alle auf Runden-Anfang), dann alle anwenden, dann Process. Menschen-Orders
  dürfen die KI-Entscheidung nicht mehr beeinflussen.

### 4.3 SP
- **Single-Player** ist entscheidungs-simultan schon fast da (LLM prefetched; Heuristik über den gemeinsamen
  Gather-Helfer auf Runden-Anfang ziehen). Die *eigene* Sofort-Sicht der Orders ist unkritisch (nur 1 Mensch).
- **Hotseat (mehrere Menschen):** echte Simultanität bräuchte Order-Collection zwischen den Menschen (keine
  Sofort-Anwendung, Ergebnis erst am Rundenende) — größere UX-Änderung. **Separat entscheiden** (evtl. später
  / optional), nicht Teil der ersten Ausbaustufe.

## 5. Gemeinsamer Helfer

Ein „compute_ai_decision(game, pid, …) → decisions" (ohne Apply) + „apply_ai_decision(game, pid, decisions)"
in `game_session` (static), von SP/MP/Sim geteilt — analog zum bestehenden `apply_decisions`. Damit ist die
Gather↔Apply-Trennung an EINER Stelle.

## 6. Konsequenz: Balance-Re-Validierung

Die KI-Informationslage ändert sich (reaktiv → start-of-round) → **Sim-Baselines verschieben sich**. Alle
gemessenen Zahlen (BALANCE §16 Heuristik-Balance, FUT-37 §29 LLM-Werkzeuge) wurden unter *sequenzieller*
Auflösung gemessen. Nach dem Umbau: **Heuristik-Balance-Sim re-messen** (16-Kern-parallel, wie §16) und die
Baseline aktualisieren; LLM-Verhalten stichprobenartig gegenprüfen.

## 7. Phasenplan

- **S1 — Gemeinsamer Gather/Apply-Helfer** in `game_session` (compute vs. apply getrennt), Heuristik-Apply
  aufsplitten. Verhaltensneutral testen (gleiche Ergebnisse bei sequenzieller Anwendung). ✅ **Done** —
  `GameSession.compute_ai_decisions` (Gather) + `apply_decisions` (Apply); `apply_ai_orders` = Wrapper.
  Verhaltensneutral verifiziert (identische Gewinner bei gleichem Seed).
- **S2 — Sim auf Zwei-Phasen** (gather-all → apply-all). Danach **Balance-Re-Validierung**. ✅ **Done** —
  `simulation_runner` Phase-1-Gather/Phase-2-Apply. **Balance (640 Spiele, gepaarte Seeds, seq→sim):**
  Balanced 26,4→26,1, Rush 29,2→30,2, Economy 24,5→24,2, Fortress 19,1→**17,7**; Timeout 0,8→1,9 %,
  Ø-Runden ~148. Minimale Verschiebung (max 1,4 pp), simultan leicht pro Aggression — **kein Nachtuning**.
- **S3 — MP** ✅ **Done** — `_resolve_turn` neu geordnet: **GATHER alle KI (auf echten Runden-Anfang) →
  Human-MANUELL → Daueraufträge → APPLY alle KI → Process**. `_apply_ai_orders`/`_apply_llm_orders` ersetzt
  durch `_gather_ai_orders` (compute, LLM-async + Heuristik-Fallback) + `_apply_gathered_ai_orders` (apply +
  Diplomatie + Chat). Ggü. alt (Human→Standing→KI-reaktiv): KI vom Ende an den Anfang (Gather auf
  Runden-Anfang). **Daueraufträge laufen immer NACH den manuellen Zügen** (manuelles Umleiten gewinnt),
  einheitlich mit SP (dort per FUT-46 an das Zug-**Ende** verschoben, `_on_end_turn_pressed`; war Zug-Anfang).
  **MP-Smoke-Test (Server+Clients) noch offen** — hier nicht ausführbar.
- **S4 — SP** ✅ **Done** — `_prefetch_llm_round` berechnet jetzt AUCH die Heuristik bei Rundenbeginn (via
  `compute_ai_decisions`, synchron) und legt sie im `_llm_prefetch`-Dict ab; `_execute_ai_turn` konsumiert die
  prefetchte Entscheidung. Damit entscheiden alle SP-KIs (LLM + Heuristik) auf den Runden-Anfang, bevor die
  Menschen-Orders angewandt sind. SP-Playtest empfohlen. **Hotseat-Multi-Mensch:** echte Simultanität der
  Menschen weiterhin zurückgestellt (größere UX-Änderung).
- **S5 — Docs** ✅ BALANCE-Note + dieser Plan. REQUIREMENTS-Note optional. DANN FUT-45-MP-Toggle-Batch.

## 8. Offene Fragen / Risiken

- **Heuristik-Apply-Split:** `apply_ai_orders` sauber in compute+apply trennen, ohne den bestehenden
  (SP/MP/Sim geteilten) Pfad zu brechen. Verhaltensneutraler Zwischen-Commit (sequenziell = identisch).
- **Balance-Shift-Größe** unbekannt bis zur Re-Messung — evtl. Nachtuning nötig (eigene Aufgabe).
- **SP-Hotseat-Multi-Mensch** echte Simultanität = größere UX-Änderung; bewusst zurückgestellt.

## 9. Hotseat-Simultanität (H-Phasen, nach S1–S5)

Hotseat = lokales MP: mehrere Menschen an einem Schirm, aber alle entscheiden auf den Runden-Anfang.
Ansatz: **optimistisch anwenden + Order-Sammlung + Snapshot/Restore zwischen den Menschen** (nutzt den
echten Apply-Code für die Sofort-Sicht, kein synthetischer Vorschau-Renderer).

- **H1** ✅ — `GameSession.apply_human_orders(game, pid, orders)` + Per-Order-Helfer **statisch** (MP delegiert,
  verhaltensneutral). Daten-getriebenes Apply, geteilt von MP + Hotseat.
- **H2** ✅ — **Order-Sammlung**: `_hotseat_orders` (pid→Array), `_is_hotseat()`, `_queue_hotseat_order()`.
  Alle militärisch/ökonomischen Chokepoints im Hotseat erfassen die Aktion als MP-Format-Order-Dict
  **zusätzlich** zum optimistischen Apply (Flotten-Send/all, Produktion×4, Schild [System+Station×3],
  Träger repark/dispatch×2, Station build/carrier/battery, Patrouille, Abfang). Verhaltensneutral (Queue
  noch nicht konsumiert). **Diplomatie bewusst ausgenommen** (bleibt sofort/nicht-simultan — Serializer
  deckt `alliances`/`negotiations` nicht ab, und Verhandlungen sind weniger peek-kritisch).
- **H3** ✅ — Snapshot des Runden-Anfangs (`GameStateSerializer.serialize`, einmal/Runde in
  `_prefetch_llm_round`) + Restore (`deserialize`) nach jedem Menschenzug in `_on_end_turn_pressed`; unter
  Erhalt von `current_player` + `standing_orders` + den Queues, danach FoW/UI-Refresh. `deserialize`
  aktualisiert System-Nodes in-place (zerstört sie nicht) und fasst `alliances` nicht an (Option 2). Seed-
  Label in `deserialize` auf `_t("seed_display")` geflickt.
- **H4** ✅ — beim End-Turn des **letzten** Menschen (`_hotseat_is_last_human`) → `_hotseat_resolve_round`:
  Restore-State → alle `_hotseat_orders` (manuell) → Daueraufträge → dann laufen die KIs im normalen
  Turn-Flow (Prefetch) → `_process_turn_end`. Queue geleert.
- **Diplomatie = Echtzeit (Option 2, bestätigt):** wird sofort angewandt (nicht eingefroren), bleibt über den
  Restore sichtbar (Serializer fasst `alliances` nicht an) — konsistent zu MP.
- ~~**Bekannte Grenze:** „Gift Fleet" … im Hotseat nicht persistent~~ — **widerlegt 2026-07-22 (Code-Trace).**
  Die Annahme war, Gift habe einen eigenen Flotten-Pfad. Hat es nicht: `gift_fleet_mode` ruft dasselbe
  `_start_send_fleet` (`main.gd:2544`) wie jeder andere Versand, die Bestätigung läuft durch
  `_on_send_confirmed`, und dort queued der Hotseat-Zweig ganz regulär `send_fleet` (`main.gd:5020`) — es
  gibt dort keine Gift-Sonderbehandlung. Beim Wiederanwenden prüft `_apply_send_fleet` nur die **Quelle**
  (`game_session.gd:1641`); verbündete Ziele sind nicht ausgeschlossen. Der Restore setzt
  `fleets_in_transit` neu (`game_state_serializer.gd:262`), lässt `_hotseat_orders` aber unangetastet.
  Damit ist Gift genauso persistent wie jeder andere Versand. Im H5-Playtest trotzdem mitprüfen.
- **H5** ⏳ — **Hotseat-Playtest** (hier nicht ausführbar): Restore-Fidelity, Übergänge, Gift-Fleet.
