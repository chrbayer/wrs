# FUT-38 — Träger (Carrier) — Planung

> Status: **Design festgelegt, Umsetzung in Phasen.** Größtes Feature bisher (dritter Schiffstyp +
> Stations-Produktion + Intercept-Interaktion + Fracht/Geleit-Split). Entscheidungen vom User gelockt.

## Kernidee
Ein großer **Träger** projiziert eine ganze Schlagkraft schnell und ausgeruht ins Feindgebiet — ist aber
selbst wehrlos und nur über Intercept zu kontern, was wiederum Geleitschutz (mit Moral-Preis) erzwingt.

## Festgelegtes Design
- **Träger = mobile Kapital-Einheit mit Kapazität** (`CARRIER_CAPACITY`). Mehrere Träger pro Flotte möglich;
  **Fracht (Bomber + getragene Fighter) ≤ `carrier_count × CARRIER_CAPACITY`**. Geleit-Fighter fliegen
  nebenher und zählen *nicht* gegen die Kapazität.
- **An einer Station gebaut** (`STATION_BUILD`-artiger Modus), nicht am Stern → Stationen = Träger-Werften.
  **Nach dem Bau frei bewegbar:** der Träger liegt zwischen Einsätzen in einer Garnison (System/Station,
  als dritter Garnisons-Zähler) und reist in Flotten — *nicht* stationsgebunden.
- **Träger kämpft nicht** (weder Intercept noch Zielkampf — reine Fracht-/Logistik-Einheit).
- Eine Träger-Flotte bewegt sich bei **`FIGHTER_SPEED`** (Bomber „reiten" mit → kein Bomber-Speed-Malus).
- **Fracht** (getragene Bomber + getragene Fighter): **volle Moral** (Fighter 1.0 auf jeder Distanz);
  kämpft **nicht** gegen einen Interceptor.
- **Geleitschutz** (Fighter in *derselben* Flotte, als Begleiter deklariert): **normaler Moral-Malus**,
  aber **kämpft** gegen den Interceptor.

## Intercept (der Konter) — Entscheidung 1a
- Wird eine Träger-Flotte abgefangen, kämpfen **nur die Geleit-Fighter** (mit Malus).
- Verlieren die Geleiter (oder keine vorhanden) → **Träger + komplette Fracht (getragene Fighter + Bomber)
  zerstört**. Überlebende Geleit-Fighter fliegen als normale Flotte weiter zum Ziel.
- Gewinnen die Geleiter → Träger setzt die Reise fort.

## Ziel & Lebenszyklus
- Am Ziel **kämpft der Träger nicht**: die Fracht assaultiert/raidet/verstärkt normal (gemischte Moral:
  getragene Fighter 1.0 + Geleit-Fighter mit Malus → gewichteter Mittel).
- **Der Träger reist mit der Flotte und überlebt am Ziel genau dann, wenn die Flotte gewinnt** (bzw. das Ziel
  freundlich ist) → er garnisoniert dort und ist re-einsetzbar. Verliert die Flotte → Träger zerstört
  (er war ungeschützt dabei). Kein erzwungener Rückflug; freie Bewegung ist die ganze Pointe.

## Schere-Stein-Papier
**Träger-Tiefschlag** (schnell, ausgeruht, aber wehrlos) → **Intercept** (harter Konter) → **Geleitschutz**
(schützt, aber Begleiter kommen müde an). Belebt Stationen *und* das aktuell unterausgelastete Intercept-System.

## Datenmodell (Fleet)
Neue Felder: `carrier_count` (0/1), `escort_fighter_count` (Teilmenge der Fighter, die Geleit sind).
Rest der Fighter = Fracht (volle Moral). Bomber = immer Fracht. Geschwindigkeit/Moral leiten sich daraus ab.

## Phasen
1. ✅ **Engine/Datenmodell:** `ShipTypes.Type.CARRIER` + Konstanten; `Fleet`-Felder + `get_fleet_speed`
   (Träger → Fighter-Speed) + gemischte `get_fighter_morale`; Headless-Test.
2. ✅ **Stations-Produktion:** Träger an Stationen bauen (`station_controller`).
3. ✅ **Senden/Start ab Station:** UI — Träger-Toggle + Fracht/Geleit-Fighter-Aufteilung.
4. ✅ **Intercept-Interaktion:** nur Geleiter verteidigen (Eskorten-Moral als Verteidiger-Multiplikator);
   Eskorte verliert/fehlt → Träger + komplette Fracht zerstört, Überlebende fliegen als normale Flotte
   weiter; Eskorte gewinnt → Träger reist mit Rest-Eskorte weiter (CR-04/CR-05).
5. ✅ **Ziel-Drop:** Zielkampf mit gemischter Moral; Träger überlebt iff Flotte gewinnt → garnisoniert
   am Ziel (System *oder* Station), sonst zerstört. Raid-begleitender Träger kehrt mit Überlebenden heim.
   Kein erzwungener Rückflug (CR-06/CR-10).
6. ✅ **MP-Order-Kette + Save** (additive Felder): Carrier/Escort durch `send_fleet` (Backend → Client →
   Server validate+apply) gefädelt; `build_station_carrier`-Order ergänzt; Flotten-Serialisierung war
   bereits additiv (Phase 1). **Vorbestehende MP-Lücke mit-behoben (MP-71/MP-72):** `handle_message`
   reihte nur `set_production`/`send_fleet` ein — `build_station`/`build_station_battery`/`activate_shield`
   hatten Apply+Validate-Handler, fehlten aber im Queue-Match (→ verworfen, MP-64/65/66 faktisch tot);
   alle vier (+ `build_station_carrier`) werden nun eingereiht. `send_fleet` löst jetzt Stationen als
   Quelle **und** Ziel auf (Entity-IDs ≥ `STATION_ID_OFFSET`) in validate + apply, debitiert die
   Stations-Garnison und routet über den geteilten main.gd-Stations-Ankunfts-Loop. Damit lassen sich
   Träger über MP direkt von einer Station starten. (Bekannte, vorbestehende Rand-Lücke: ein *Raid von
   einer Station* verliert seine Überlebenden, da der Raid-Rückkehr-Pfad nur System-Quellen kennt.)

## KI — bewusst human-only (Entscheidung 2026-06-26)
Träger bleiben **dauerhaft human-only**, nicht nur „v1 deferred". Begründung (im Code verifiziert):
- **Konter fehlt der KI:** Der Träger ist gezielt nur über Intercept konterbar (CR-05). In `ai_controller.gd`
  ist Intercept aber bewusst aus (`result["intercept_orders"] = []`, „no evidence of effectiveness, wastes
  fighters"). KI-Träger wären in KI-vs-KI ein **ungekonterter Tiefschlag** → verzerrt Balance, trifft das
  bestätigte Muster „mehr KI-Breite → FFA-Timeouts steigen".
- **Vorbedingung dünn:** Träger werden an Stationen gebaut; die KI baut Stationen nur spät/konditional
  (`_ai_consider_station_build`) und produziert dort nur Batterien. Trägernutzung bräuchte neue
  Entscheidungslogik für ein seltenes Late-Game-Randverhalten — geringer ROI.
- **Asymmetrie ist gewollt:** ein human-exklusives taktisches Werkzeug (wie in vielen Strategiespielen).

Wiedervorlage nur in dieser Reihenfolge: (1) funktionsfähiges KI-Intercept, (2) moderate KI-Trägerlogik,
(3) Simulationsvalidierung. Der höhere KI-Hebel ist ohnehin FUT-40 (KI nutzt Stationen/Schilde überhaupt
sinnvoll) — siehe `FUT-40-KI-WERKZEUGNUTZUNG-PLANUNG.md`.

## Offen/tunebar
Baukosten (FÄ an Station) + Bauzeit; Träger-Defense im Intercept (0); ob der Rückflug abfangbar ist (leere
Fähre = geringeres Risiko). Requirements: `REQUIREMENTS.md` Abschnitt „Träger (FUT-38)" (CR-01…).

### Zurückgestellt: Träger bei verlorenem Kampf *erobern* statt zerstören
Idee (User): Geht der Kampf verloren, fällt der wehrlose Träger dem Sieger als Beute zu, statt vernichtet
zu werden (thematisch: geentert statt gesprengt). **Für v1 verworfen — Zerstörung bleibt.** Gründe:
- **KI kann Träger nicht nutzen** (CR-08, human-only). Ein an die KI verlorener Träger wäre ein totes Asset.
- **Bricht das „Verlust = Zerstörung"-Idiom**: Stationen werden bei Eroberung *zerstört* (`station_controller`),
  Batterien halbiert — Capture wäre genau gegenläufig.
- **Verstärkt den Intercept-Konter zu stark** und umgeht den teuren Stations-Gate (CR-01): ein Spieler ohne
  Stationstech bekäme einen frei beweglichen Träger geschenkt (CR-10).
- **Swing/Snowball**: doppelter Ausschlag zugunsten des Kampfsiegers → Kingmaking-Risiko.
Wiedervorlage erst, wenn (a) die KI Träger nutzt und (b) per Simulation gegen Snowball/Intercept-Overreward
validiert. Dann ggf. als getunte Option (z. B. nur bei Intercept, oder nur ein Anteil erobert).

## Optionale Idee: Träger im Freiraum parken („Station light") — skizziert 2026-07-08

Idee (User): Träger können — anders als andere Schiffe — **im freien Raum parken** (nicht nur in
Garnisonen, CR-10), also als leichter Vorwärts-Stützpunkt dienen. Frage war: nimmt das den Stationen ihren
Sinn? **Antwort: nein**, solange die Rollen getrennt bleiben — es ist Ergänzung, kein Ersatz.

**Warum Stationen ihre Rolle behalten (andere Rolle, nicht dieselbe):**

| | Station | Geparkter Träger |
|---|---|---|
| Batterien / Waffen | ✅ (feuert vor Schiffskampf) | ❌ (kämpft nie, CR-04) |
| Schildlinien / Blockade | ✅ | ❌ |
| Vision/Territorium dauerhaft | ✅ (Anker) | nur mobiler Sensor, kein Territorialanspruch |
| Persistenz / Kosten | permanent, Materialbau (CR-01) | wertvolle Einheit „geparkt" (Opportunitätskosten) |
| Verwundbarkeit | batteriegeschützt | **wehrlos** — jede Flotte, die hinkommt, zerstört ihn |

→ Station = defensiv-territorialer Stützpunkt (Feuerkraft, Schilde, Anker). Geparkter Träger = **offensiver
Vor-Positionierer**: vorgeladene Voll-Moral-Fracht nah am Ziel, bereit zum kurzen Sprung. Thematisch stimmig
(Triebwerke → kann Position halten; verallgemeinert CR-10 auf den Freiraum).

**Balance-Angelpunkt (das Entscheidende).** Die Stärke ist zugleich das Risiko: ein tief vorpositionierter
Träger ist ein Deep-Strike-Enabler (kurzer Sprung → kaum Moralverlust, vgl. CR-03/CR-06). Damit fair, **muss
der Konter greifen** — und tut es bereits konzeptionell:
1. **Detektierbar** — ✅ Hüllen-Signatur (CR-12); ein geparkter Träger blippt (auch leer).
2. **Zerstörbar** — kämpft nicht (CR-04) → jede Flotte/Intercept, die seine Position erreicht, vernichtet ihn.
   Der Free-Space-Intercept (EF-20, Radius um einen Punkt) trifft eine stationäre Träger-„Flotte" bereits.

Solange beides gilt: derselbe Schere-Stein-Papier-Konter wie beim fliegenden Träger — kein neuer OP-Vektor.

**Umsetzungs-Skizze (falls gebaut):**
- **Datenmodell:** ein Träger-`Fleet` mit `is_parked`/`hold_position` an einem Freiraum-Punkt (analog
  `waypoint`/`intercept_point`); `arrival_turn` erreicht → verharrt statt zu landen/kämpfen.
- **UI:** „Hier parken"-Befehl beim Träger-Versand (Zielpunkt im Leerraum statt System/Station) + eigener
  Deep-Space-Marker; „Fracht starten"-Befehl vom geparkten Träger (wird zur normalen Flotte ab dem Punkt,
  Moral ab dort nach Reststrecke — genau der Deep-Strike-Hebel).
- **Angriffs-/Abfang-Pfad:** ein geparkter Träger muss als gültiges Intercept-/Angriffsziel im Freiraum
  zählen; wehrlos (Defense 0) → sofort zerstört, Fracht mit ihm (CR-05/CR-06-Idiom).
- **Lebenszyklus:** unbegrenzt haltbar? Oder Treibstoff/Zeitlimit? (v1: unbegrenzt, Konter = Gegner killt ihn.)
- **Sichtbarkeit:** greift automatisch über CR-12 (Signatur), kein Sonderfall.

**Balance-Checks vor Freigabe:** (a) geparkter Träger sicher abfangbar/angreifbar (kein „sicherer" Deep-Strike-
Hort); (b) kein Zusammenspiel, das Voll-Moral-Bomber risikofrei stapelt; (c) verwässert Stationen nur beim
reinen Staging, nicht bei Verteidigung/Schilden/Territorium.

**Status: optional, niedrigprio, human-only (CR-08).** Nur bauen, wenn der Konter „geparkter Träger ist
angreifbar" wasserdicht ist und der taktische Layer gewollt ist. Bis dahin als Idee hier geparkt.
