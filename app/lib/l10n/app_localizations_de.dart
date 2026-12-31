// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'Weltraumschlacht';

  @override
  String get newGame => 'Neues Spiel';

  @override
  String get continueGame => 'Weiterspielen';

  @override
  String get savedGames => 'Gespeicherte Spiele';

  @override
  String get noSavedGames => 'Noch keine Spiele.';

  @override
  String roundN(int n) {
    return 'Runde $n';
  }

  @override
  String playersN(int n) {
    return '$n Spieler';
  }

  @override
  String get finished => 'Beendet';

  @override
  String get delete => 'Löschen';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get deleteQuestion => 'Dieses Spiel endgültig löschen?';

  @override
  String get loadFailed => 'Dieser Spielstand ist nicht lesbar.';

  @override
  String get saveFailed => 'Das Spiel konnte nicht gespeichert werden.';

  @override
  String get galaxy => 'Galaxie';

  @override
  String get sizeSmall => 'Klein';

  @override
  String get sizeMedium => 'Mittel';

  @override
  String get sizeLarge => 'Groß';

  @override
  String get goal => 'Siegbedingung';

  @override
  String get goalConquest => 'Eroberung';

  @override
  String goalDominance(int n) {
    return '$n % Produktion';
  }

  @override
  String get goalConquestHint => 'Bleib als letzter Spieler übrig.';

  @override
  String goalDominanceHint(int n) {
    return 'Halte $n % der Produktion der ganzen Karte oder bleib als letzter Spieler übrig.';
  }

  @override
  String get fog => 'Nebel des Krieges';

  @override
  String get fogHint =>
      'Du siehst nur, was nahe bei deinen eigenen Sternen liegt.';

  @override
  String get start => 'Spiel starten';

  @override
  String get you => 'Du';

  @override
  String computerN(int n) {
    return 'Computer $n';
  }

  @override
  String get neutral => 'Neutral';

  @override
  String get stars => 'Sterne';

  @override
  String get ships => 'Schiffe';

  @override
  String get production => 'Produktion';

  @override
  String shareOfMap(int n) {
    return '$n % der Karte';
  }

  @override
  String get endRound => 'Runde beenden';

  @override
  String get report => 'Bericht';

  @override
  String get nothingHappened => 'Nichts Besonderes geschehen.';

  @override
  String get tapStar => 'Wähle einen deiner Sterne aus.';

  @override
  String get tapTarget =>
      'Tippe einen anderen Stern an, um Schiffe dorthin zu schicken. Doppelt tippen schickt alle.';

  @override
  String perRound(int n) {
    return '$n pro Runde';
  }

  @override
  String get upgrade => 'Ausbau';

  @override
  String upgradeLeft(int to, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Runden',
      one: '1 Runde',
    );
    return 'Produktion $to in $_temp0';
  }

  @override
  String get fullyUpgraded => 'Voll ausgebaut';

  @override
  String get shipsUnknown => 'Schiffe unbekannt';

  @override
  String shipsGuess(int low, int high) {
    return 'Vermutlich $low bis $high Jäger';
  }

  @override
  String shipsCounted(String ships, int round) {
    return '$ships in Runde $round';
  }

  @override
  String get lastSeen => 'Außer Sicht';

  @override
  String fromTo(String from, String to) {
    return '$from nach $to';
  }

  @override
  String travel(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Runden',
      one: '1 Runde',
    );
    return '$_temp0 unterwegs';
  }

  @override
  String chance(int n, String ships) {
    return '$n % Chance gegen $ships';
  }

  @override
  String get send => 'Schicken';

  @override
  String get half => 'Hälfte';

  @override
  String get all => 'Alle';

  @override
  String showStar(String name) {
    return '$name auswählen';
  }

  @override
  String get takeBack => 'Zurücknehmen';

  @override
  String arrivesIn(String ships, String name, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Runden',
      one: '1 Runde',
    );
    return '$ships nach $name, $_temp0';
  }

  @override
  String battleAt(String name) {
    return 'Kampf um $name';
  }

  @override
  String stage(String attacker, String a, String defender, String d) {
    return '$attacker ($a) gegen $defender ($d)';
  }

  @override
  String stageWon(String attacker, String left) {
    return '$attacker erobert den Stern, übrig: $left.';
  }

  @override
  String stageLost(String defender, String left) {
    return '$defender hält den Stern, übrig: $left.';
  }

  @override
  String youTake(String left) {
    return 'Du eroberst den Stern, übrig: $left.';
  }

  @override
  String youHold(String left) {
    return 'Du hältst den Stern, übrig: $left.';
  }

  @override
  String upgradedTo(String name, int n) {
    return '$name produziert jetzt $n pro Runde.';
  }

  @override
  String playerOut(String name) {
    return '$name ist ausgeschieden.';
  }

  @override
  String get youOut => 'Du bist ausgeschieden.';

  @override
  String get victory => 'Sieg!';

  @override
  String get defeat => 'Niederlage';

  @override
  String wonBy(String name, int n) {
    return '$name hat in Runde $n gewonnen.';
  }

  @override
  String youWon(int n) {
    return 'Du hast in Runde $n gewonnen.';
  }

  @override
  String lostIn(int n) {
    return 'Du hast in Runde $n deinen letzten Stern verloren.';
  }

  @override
  String get viewMap => 'Karte ansehen';

  @override
  String get backToMenu => 'Hauptmenü';

  @override
  String get showAll => 'Ganze Karte';

  @override
  String get close => 'Schließen';

  @override
  String chanceRange(int low, int high) {
    return '$low bis $high % Chance';
  }

  @override
  String shareOfGoal(int n, int goal) {
    return 'Karte: $n % von $goal %';
  }

  @override
  String get clickTarget =>
      'Klicke rechts auf einen anderen Stern, um Schiffe dorthin zu schicken. Doppelt klicken schickt alle.';

  @override
  String get overview => 'Übersichtskarte';

  @override
  String fightersN(int n) {
    return '$n Jäger';
  }

  @override
  String bombersN(int n) {
    return '$n Bomber';
  }

  @override
  String batteriesN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Batterien',
      one: '1 Batterie',
    );
    return '$_temp0';
  }

  @override
  String get batteriesSome => 'Batterien';

  @override
  String get fighters => 'Jäger';

  @override
  String get bombers => 'Bomber';

  @override
  String get battery => 'Batterie';

  @override
  String bombersIn(int n, int rounds) {
    String _temp0 = intl.Intl.pluralLogic(
      rounds,
      locale: localeName,
      other: '$rounds Runden',
      one: '1 Runde',
    );
    return '$n Bomber in $_temp0';
  }

  @override
  String batteryIn(int n, int rounds) {
    String _temp0 = intl.Intl.pluralLogic(
      rounds,
      locale: localeName,
      other: '$rounds Runden',
      one: '1 Runde',
    );
    return 'Batterie $n in $_temp0';
  }

  @override
  String fightersEach(int n) {
    return '$n Jäger in jeder Runde';
  }

  @override
  String tired(int n) {
    return 'Müde Jäger: $n % Kampfkraft';
  }

  @override
  String shotDown(String ships) {
    return 'Batterien schießen ab: $ships.';
  }

  @override
  String batteriesLost(String batteries) {
    return 'Bomber zerstören $batteries.';
  }

  @override
  String rateLost(int n) {
    return 'Die Produktion sinkt um $n.';
  }

  @override
  String fortifiedTo(String name, String batteries) {
    return '$name hat jetzt $batteries.';
  }

  @override
  String get balance => 'Verteidiger';

  @override
  String get balanceAggressive => 'Gleich stark';

  @override
  String get balanceStandard => 'Stark';

  @override
  String get balanceDefensive => 'Sehr stark';

  @override
  String balanceHint(int n) {
    return 'Verteidiger haben $n % der Feuerkraft von Angreifern.';
  }

  @override
  String get uprisings => 'Aufstände';

  @override
  String get uprisingsHint =>
      'Wer viel stärker ist als der Durchschnitt, muss mit Aufständen auf seinen Sternen rechnen.';

  @override
  String unrest(int n) {
    return 'Aufstandsgefahr: $n % je Runde';
  }

  @override
  String get unrestSomewhere => 'Aufstandsgefahr';

  @override
  String uprisingAt(String name) {
    return 'Aufstand auf $name';
  }

  @override
  String uprisingForces(String rebels, String garrison) {
    return '$rebels gegen deine Besatzung ($garrison)';
  }

  @override
  String uprisingLost(String left) {
    return 'Der Stern ist verloren und jetzt neutral, dort sind noch: $left.';
  }

  @override
  String get everyRound => 'Jede Runde';

  @override
  String everyRoundHint(String ships) {
    return '„Jede Runde“ schickt von jetzt an alles bis auf $ships hier weg.';
  }

  @override
  String transferTo(String name, String ships) {
    return 'Jede Runde nach $name, hier bleiben: $ships';
  }

  @override
  String transferPaused(String name) {
    return 'Der Dauerauftrag nach $name ruht, weil der Stern nicht dir gehört.';
  }

  @override
  String get stop => 'Beenden';

  @override
  String playerN(int n) {
    return 'Spieler $n';
  }

  @override
  String get players => 'Spieler';

  @override
  String get human => 'Mensch';

  @override
  String get mixed => 'Computer: Überraschung';

  @override
  String get balanced => 'Computer: Ausgewogen';

  @override
  String get rush => 'Computer: Angreifer';

  @override
  String get fortress => 'Computer: Festung';

  @override
  String get economy => 'Computer: Wirtschaft';

  @override
  String turnOf(String name) {
    return '$name ist an der Reihe';
  }

  @override
  String get passOn => 'Gib das Gerät weiter. Die anderen schauen bitte weg.';

  @override
  String get continueTurn => 'Los geht’s';

  @override
  String get gameOver => 'Spiel beendet';

  @override
  String get pacts => 'Bündnisse';

  @override
  String get pactsHint =>
      'Zwei Spieler können sich verbünden und greifen sich dann nicht an.';

  @override
  String pactsExplained(int n) {
    return 'Verbündete greifen sich nicht an, kämpfen gemeinsam und können sich Schiffe schenken. Nach einer Kündigung gilt das Bündnis noch $n Runden. Gewinnen kann nur einer.';
  }

  @override
  String get shareSight => 'Sicht teilen';

  @override
  String get shareSightHint => 'Gilt nur, wenn beide es wollen.';

  @override
  String get partner => 'Verbündet';

  @override
  String get give => 'Schenken';

  @override
  String get isOut => 'Ausgeschieden';

  @override
  String get offerPact => 'Bündnis anbieten';

  @override
  String get offerGoesOut => 'Dein Angebot geht am Ende der Runde raus.';

  @override
  String get offerAccepted => 'Angenommen, gilt ab der nächsten Runde.';

  @override
  String get offerRevoked => 'Das Angebot ist vom Tisch.';

  @override
  String offerUntil(int n) {
    return 'Dein Angebot gilt bis Runde $n.';
  }

  @override
  String get offersWithSight => 'Bietet ein Bündnis mit geteilter Sicht an.';

  @override
  String get offersWithoutSight => 'Bietet ein Bündnis ohne geteilte Sicht an.';

  @override
  String get onePactOnly =>
      'Du hast schon ein Bündnis, mehr als eines geht nicht.';

  @override
  String get pactWithSight => 'Verbündet, mit geteilter Sicht';

  @override
  String get pactWithoutSight => 'Verbündet, ohne geteilte Sicht';

  @override
  String pactEndsIn(int n) {
    return 'Das Bündnis endet mit Runde $n.';
  }

  @override
  String get endPact => 'Kündigen';

  @override
  String get accept => 'Annehmen';

  @override
  String get turnDown => 'Ablehnen';

  @override
  String get revoke => 'Zurückziehen';

  @override
  String pactOffered(String name) {
    return '$name bietet dir ein Bündnis an.';
  }

  @override
  String pactTurnedDown(String name) {
    return '$name will kein Bündnis mit dir.';
  }

  @override
  String pactMade(String name) {
    return 'Du bist jetzt mit $name verbündet.';
  }

  @override
  String pactEnding(String name, int n) {
    return 'Dein Bündnis mit $name endet mit Runde $n.';
  }

  @override
  String pactOver(String name) {
    return 'Dein Bündnis mit $name ist zu Ende.';
  }

  @override
  String giftFrom(String name, String ships, String star) {
    return '$name schenkt dir $ships, unterwegs nach $star.';
  }

  @override
  String turnedBack(String ships, String name) {
    return '$ships kehren von $name zurück.';
  }
}
