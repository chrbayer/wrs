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
  String get shipsUnknown => 'Ships unknown';

  @override
  String shipsGuess(int low, int high) {
    return 'Probably $low to $high fighters';
  }

  @override
  String shipsCounted(String ships, int round) {
    return '$ships in round $round';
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
  String stage(String attacker, String a, String defender, String d) {
    return '$attacker ($a) against $defender ($d)';
  }

  @override
  String stageWon(String attacker, String left) {
    return '$attacker takes the star, $left left.';
  }

  @override
  String stageLost(String defender, String left) {
    return '$defender holds the star, $left left.';
  }

  @override
  String youTake(String left) {
    return 'You take the star, $left left.';
  }

  @override
  String youHold(String left) {
    return 'You hold the star, $left left.';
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

  @override
  String fightersN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n fighters',
      one: '1 fighter',
    );
    return '$_temp0';
  }

  @override
  String bombersN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n bombers',
      one: '1 bomber',
    );
    return '$_temp0';
  }

  @override
  String batteriesN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n batteries',
      one: '1 battery',
    );
    return '$_temp0';
  }

  @override
  String get batteriesSome => 'Batteries';

  @override
  String get fighters => 'Fighters';

  @override
  String get bombers => 'Bombers';

  @override
  String get battery => 'Battery';

  @override
  String bombersIn(int n, int rounds) {
    String _temp0 = intl.Intl.pluralLogic(
      rounds,
      locale: localeName,
      other: '$rounds rounds',
      one: '1 round',
    );
    return '$n bombers in $_temp0';
  }

  @override
  String batteryIn(int n, int rounds) {
    String _temp0 = intl.Intl.pluralLogic(
      rounds,
      locale: localeName,
      other: '$rounds rounds',
      one: '1 round',
    );
    return 'Battery $n in $_temp0';
  }

  @override
  String fightersEach(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n fighters',
      one: '1 fighter',
    );
    return '$_temp0 every round';
  }

  @override
  String tired(int n) {
    return 'Tired fighters: $n % attack';
  }

  @override
  String shotDown(String ships) {
    return 'Batteries shoot down $ships.';
  }

  @override
  String batteriesLost(String batteries) {
    return 'Bombers destroy $batteries.';
  }

  @override
  String rateLost(int n) {
    return 'Production drops by $n.';
  }

  @override
  String fortifiedTo(String name, String batteries) {
    return '$name now has $batteries.';
  }

  @override
  String get balance => 'Defenders';

  @override
  String get balanceAggressive => 'Equal';

  @override
  String get balanceStandard => 'Strong';

  @override
  String get balanceDefensive => 'Very strong';

  @override
  String balanceHint(int n) {
    return 'Defenders have $n % of the firepower of attackers.';
  }

  @override
  String get uprisings => 'Uprisings';

  @override
  String get uprisingsHint =>
      'Whoever is much stronger than the average has to expect uprisings on their stars.';

  @override
  String unrest(int n) {
    return 'Risk of an uprising: $n % per round';
  }

  @override
  String get unrestSomewhere => 'Risk of uprisings';

  @override
  String uprisingAt(String name) {
    return 'Uprising on $name';
  }

  @override
  String uprisingForces(String rebels, String garrison) {
    return '$rebels against your garrison ($garrison)';
  }

  @override
  String uprisingLost(String left) {
    return 'The star is lost and neutral now, still there: $left.';
  }

  @override
  String get everyRound => 'Every round';

  @override
  String everyRoundHint(String ships) {
    return '\"Every round\" sends everything but $ships from now on.';
  }

  @override
  String transferTo(String name, String ships) {
    return 'Every round to $name, staying here: $ships';
  }

  @override
  String transferPaused(String name) {
    return 'The transfer to $name pauses, as the star is not yours.';
  }

  @override
  String get stop => 'Stop';

  @override
  String playerN(int n) {
    return 'Player $n';
  }

  @override
  String get players => 'Players';

  @override
  String get human => 'Human';

  @override
  String get mixed => 'Computer: surprise';

  @override
  String get balanced => 'Computer: Balanced';

  @override
  String get rush => 'Computer: Rusher';

  @override
  String get fortress => 'Computer: Fortress';

  @override
  String get economy => 'Computer: Economy';

  @override
  String turnOf(String name) {
    return 'It is the turn of $name';
  }

  @override
  String get passOn => 'Pass the device on. Everybody else please looks away.';

  @override
  String get continueTurn => 'Go';

  @override
  String get gameOver => 'Game over';

  @override
  String get pacts => 'Alliances';

  @override
  String get pactsHint =>
      'Two players can form an alliance and then do not attack each other.';

  @override
  String pactsExplained(int n) {
    return 'Allies do not attack each other, fight together and can give each other ships. After notice, the alliance holds for $n more rounds. Only one can win.';
  }

  @override
  String get shareSight => 'Share sight';

  @override
  String get shareSightHint => 'Only if both want it.';

  @override
  String get partner => 'Ally';

  @override
  String get give => 'Give';

  @override
  String get isOut => 'Out of the game';

  @override
  String get offerPact => 'Offer alliance';

  @override
  String get offerGoesOut => 'Your offer goes out at the end of the round.';

  @override
  String get offerAccepted => 'Accepted, holds from the next round on.';

  @override
  String get offerRevoked => 'The offer is off the table.';

  @override
  String offerUntil(int n) {
    return 'Your offer stands until round $n.';
  }

  @override
  String get offersWithSight => 'Offers an alliance with shared sight.';

  @override
  String get offersWithoutSight => 'Offers an alliance without shared sight.';

  @override
  String get onePactOnly =>
      'You already have an alliance, more than one is not possible.';

  @override
  String get pactWithSight => 'Allied, with shared sight';

  @override
  String get pactWithoutSight => 'Allied, without shared sight';

  @override
  String pactEndsIn(int n) {
    return 'The alliance ends with round $n.';
  }

  @override
  String get endPact => 'Give notice';

  @override
  String get accept => 'Accept';

  @override
  String get turnDown => 'Turn down';

  @override
  String get revoke => 'Withdraw';

  @override
  String pactOffered(String name) {
    return '$name offers you an alliance.';
  }

  @override
  String pactTurnedDown(String name) {
    return '$name does not want an alliance with you.';
  }

  @override
  String pactMade(String name) {
    return 'You are now allied with $name.';
  }

  @override
  String pactEnding(String name, int n) {
    return 'Your alliance with $name ends with round $n.';
  }

  @override
  String pactOver(String name) {
    return 'Your alliance with $name is over.';
  }

  @override
  String giftFrom(String name, String ships, String star) {
    return '$name gives you $ships, on the way to $star.';
  }

  @override
  String turnedBack(String ships, String name) {
    return '$ships return from $name.';
  }
}
