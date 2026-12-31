// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Weltraumschlacht';

  @override
  String get newGame => 'New game';

  @override
  String get continueGame => 'Continue';

  @override
  String get savedGames => 'Saved games';

  @override
  String get noSavedGames => 'No games yet.';

  @override
  String roundN(int n) {
    return 'Round $n';
  }

  @override
  String playersN(int n) {
    return '$n players';
  }

  @override
  String get finished => 'Finished';

  @override
  String get delete => 'Delete';

  @override
  String get cancel => 'Cancel';

  @override
  String get deleteQuestion => 'Delete this game for good?';

  @override
  String get loadFailed => 'This game cannot be read.';

  @override
  String get saveFailed => 'The game could not be saved.';

  @override
  String get opponents => 'Computer opponents';

  @override
  String get galaxy => 'Galaxy';

  @override
  String get sizeSmall => 'Small';

  @override
  String get sizeMedium => 'Medium';

  @override
  String get sizeLarge => 'Large';

  @override
  String get goal => 'Goal';

  @override
  String get goalConquest => 'Conquest';

  @override
  String goalDominance(int n) {
    return '$n % production';
  }

  @override
  String get goalConquestHint => 'Be the last player left.';

  @override
  String goalDominanceHint(int n) {
    return 'Hold $n % of the production of the whole map, or be the last player left.';
  }

  @override
  String get fog => 'Fog of war';

  @override
  String get fogHint => 'You only see what is close to your own stars.';

  @override
  String get start => 'Start';

  @override
  String get you => 'You';

  @override
  String computerN(int n) {
    return 'Computer $n';
  }

  @override
  String get neutral => 'Neutral';

  @override
  String get stars => 'Stars';

  @override
  String get ships => 'Ships';

  @override
  String get production => 'Production';

  @override
  String shareOfMap(int n) {
    return '$n % of the map';
  }

  @override
  String get endRound => 'End round';

  @override
  String get report => 'Report';

  @override
  String get nothingHappened => 'Nothing special happened.';

  @override
  String get tapStar => 'Select one of your stars.';

  @override
  String get tapTarget =>
      'Tap another star to send ships there. Tap twice to send all.';

  @override
  String perRound(int n) {
    return '$n per round';
  }

  @override
  String get buildShips => 'Build ships';

  @override
  String get upgrade => 'Upgrade';

  @override
  String upgradeLeft(int to, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n rounds',
      one: '1 round',
    );
    return 'Production $to in $_temp0';
  }

  @override
  String get fullyUpgraded => 'Fully upgraded';

  @override
  String shipsN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n ships',
      one: '1 ship',
    );
    return '$_temp0';
  }

  @override
  String get shipsUnknown => 'Ships unknown';

  @override
  String shipsGuess(int low, int high) {
    return 'Probably $low to $high ships';
  }

  @override
  String shipsCounted(int n, int round) {
    return '$n ships in round $round';
  }

  @override
  String get lastSeen => 'Out of sight';

  @override
  String fromTo(String from, String to) {
    return '$from to $to';
  }

  @override
  String travel(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n rounds',
      one: '1 round',
    );
    return '$_temp0 on the way';
  }

  @override
  String chance(int n, String ships) {
    return '$n % chance against $ships';
  }

  @override
  String get send => 'Send';

  @override
  String get half => 'Half';

  @override
  String get all => 'All';

  @override
  String showStar(String name) {
    return 'Select $name';
  }

  @override
  String get takeBack => 'Take back';

  @override
  String arrivesIn(String ships, String name, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n rounds',
      one: '1 round',
    );
    return '$ships to $name, $_temp0';
  }

  @override
  String battleAt(String name) {
    return 'Battle at $name';
  }

  @override
  String stage(String attacker, int a, String defender, int d) {
    return '$attacker ($a) against $defender ($d)';
  }

  @override
  String stageWon(String attacker, int n) {
    return '$attacker takes the star with $n left.';
  }

  @override
  String stageLost(String defender, int n) {
    return '$defender holds the star with $n left.';
  }

  @override
  String youTake(int n) {
    return 'You take the star with $n left.';
  }

  @override
  String youHold(int n) {
    return 'You hold the star with $n left.';
  }

  @override
  String upgradedTo(String name, int n) {
    return '$name now produces $n per round.';
  }

  @override
  String playerOut(String name) {
    return '$name is out of the game.';
  }

  @override
  String get youOut => 'You are out of the game.';

  @override
  String get victory => 'Victory!';

  @override
  String get defeat => 'Defeat';

  @override
  String wonBy(String name, int n) {
    return '$name has won in round $n.';
  }

  @override
  String youWon(int n) {
    return 'You have won in round $n.';
  }

  @override
  String lostIn(int n) {
    return 'You lost your last star in round $n.';
  }

  @override
  String get viewMap => 'Look at the map';

  @override
  String get backToMenu => 'Main menu';

  @override
  String get showAll => 'Whole map';

  @override
  String get close => 'Close';

  @override
  String chanceRange(int low, int high) {
    return '$low to $high % chance';
  }

  @override
  String shareOfGoal(int n, int goal) {
    return 'Map: $n % of $goal %';
  }

  @override
  String get clickTarget =>
      'Right-click another star to send ships there. Double-click to send all.';

  @override
  String get overview => 'Overview map';
}
