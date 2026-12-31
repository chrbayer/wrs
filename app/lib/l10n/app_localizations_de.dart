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
  String get opponents => 'Computergegner';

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
  String get buildShips => 'Schiffe bauen';

  @override
  String get upgrade => 'Ausbauen';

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
  String shipsN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Schiffe',
      one: '1 Schiff',
    );
    return '$_temp0';
  }

  @override
  String get shipsUnknown => 'Schiffe unbekannt';

  @override
  String shipsGuess(int low, int high) {
    return 'Vermutlich $low bis $high Schiffe';
  }

  @override
  String shipsCounted(int n, int round) {
    return '$n Schiffe in Runde $round';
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
  String stage(String attacker, int a, String defender, int d) {
    return '$attacker ($a) gegen $defender ($d)';
  }

  @override
  String stageWon(String attacker, int n) {
    return '$attacker erobert den Stern, $n übrig.';
  }

  @override
  String stageLost(String defender, int n) {
    return '$defender hält den Stern, $n übrig.';
  }

  @override
  String youTake(int n) {
    return 'Du eroberst den Stern, $n übrig.';
  }

  @override
  String youHold(int n) {
    return 'Du hältst den Stern, $n übrig.';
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
}
