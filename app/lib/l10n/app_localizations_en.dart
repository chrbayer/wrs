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
  String get cancel => 'Cancel';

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
  String rateLost(int n) {
    return 'Production drops by $n.';
  }

  @override
  String fortifiedTo(String name, String batteries) {
    return '$name now has $batteries.';
  }

  @override
  String get rules => 'Rules';

  @override
  String get rulesBasic => 'Basic';

  @override
  String get rulesBasicHint =>
      'Only fighters, and everything can be seen from the beginning. Good for getting to know the game.';

  @override
  String get rulesStandard => 'Standard';

  @override
  String get rulesStandardHint =>
      'With bombers and batteries, fog, tired fighters, uprisings and alliances.';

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
  String get mixed => 'Surprise';

  @override
  String get balanced => 'Balanced';

  @override
  String get rush => 'Rusher';

  @override
  String get fortress => 'Fortress';

  @override
  String get economy => 'Economy';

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

  @override
  String get manualGoal => 'Goal';

  @override
  String get manualGoalText =>
      'You start with a home star and want to rule the galaxy.\n\nDepending on the goal, the last one left wins, or whoever first holds the chosen share of the production of the whole map. The last player left always wins.\n\nWhoever has neither stars nor fleets is out.';

  @override
  String get manualRules => 'Basic and standard';

  @override
  String get manualRulesText =>
      'Before a new game you choose the rules:\n\n• Basic: there are only fighters, and everything can be seen from the beginning. Good for getting to know the game. You can add the fog.\n• Standard: adds bombers and batteries, the fog, tired fighters, uprisings and alliances. Fog, uprisings and alliances can be switched off one by one.\n\nIf you open the manual during a game, it shows only what that game has.';

  @override
  String get manualRound => 'A round';

  @override
  String manualRoundText(String uprisings) {
    String _temp0 = intl.Intl.selectLogic(uprisings, {
      'false': '3',
      'other': '3. Uprisings break out.\n4',
    });
    return 'Everybody plans at the same time, and nobody sees the orders of the others. Until the end of the round you can take everything back.\n\nThen this happens in turn:\n1. Fleets leave.\n2. Stars produce.\n$_temp0. Fleets arrive and fight.\n\nSo new ships can leave only in the next round, but defend their star at once.';
  }

  @override
  String get manualControls => 'Controls';

  @override
  String get manualControlsText =>
      'With a finger:\n• Tap an own star, then tap the target and choose the ships.\n• Tap the target twice to send all.\n• A long press selects a star directly.\n• Drag to move the map, use two fingers to zoom.\n• Tap twice on empty space to see all known stars.\n\nWith the mouse:\n• Left selects a star, right chooses the target.\n• A right double click sends all.\n• The wheel zooms.\n• Esc clears the selection, E ends the round.\n\nThe overview map can be switched off in the settings, in the menu at the top right.';

  @override
  String get manualProduction => 'Production';

  @override
  String manualProductionText(
    String rules,
    int bomberRounds,
    int maxRate,
    int upgradeUntil,
    int batteryCost,
    int maxBatteries,
  ) {
    String _temp0 = intl.Intl.selectLogic(rules, {
      'basic': '',
      'other':
          '• Bombers: as many as the production every $bomberRounds rounds.\n',
    });
    String _temp1 = intl.Intl.selectLogic(rules, {
      'basic': '',
      'other':
          '\n• Battery: the first costs as much as $batteryCost fighters, each further one $batteryCost more. At most $maxBatteries per star.',
    });
    return 'Each of your stars works on one thing:\n\n• Fighters: as many as the production in every round.\n$_temp0• Upgrade: takes as many rounds as the production and raises it by 1, up to $maxRate. Below $upgradeUntil it goes on by itself.$_temp1\n\nSwitching loses the progress.';
  }

  @override
  String get manualFleets => 'Fleets';

  @override
  String manualFleetsText(
    String rules,
    int tiredFrom,
    int tiredness,
    int minMorale,
  ) {
    String _temp0 = intl.Intl.selectLogic(rules, {
      'basic': '',
      'other':
          ' Bombers are slower, and a mixed fleet is as fast as its bombers.\n\nFighters get tired on long ways: from round $tiredFrom on they lose $tiredness % of their strength in attack per round, down to $minMorale % at worst. Bombers do not get tired.',
    });
    return 'A fleet flies for at least one round and cannot turn back.$_temp0\n\nWith \"Every round\", a star sends everything above the garrison you chose to another own star by itself. This shows as a dotted line and can be stopped at the star.';
  }

  @override
  String get manualBattle => 'Battle';

  @override
  String manualBattleText(String rules, int conquestLoss) {
    String _temp0 = intl.Intl.selectLogic(rules, {
      'basic': '',
      'other': ' and half of the batteries remain',
    });
    return 'Help arrives before the attackers. If there are several, the strongest one fights first.\n\nDefenders shoot more often, depending on the setting of the game. So you mostly need clearly more ships than the enemy. When sending, you see the chance if the garrison is known.\n\nIf you take the star of a player, its production drops by $conquestLoss$_temp0. Neutral stars lose no production.\n\nIf nobody is left in the end, the star stays with the defender.';
  }

  @override
  String get manualBombers => 'Batteries and bombers';

  @override
  String manualBombersText(
    int batteryKills,
    int bombersPerBattery,
    int minRaiders,
    int maxRaidLoss,
  ) {
    return 'Batteries shoot at each attacking party before the battle, and each hits $batteryKills fighters. Only when all fighters are gone, they hit bombers, but only half as many. The yellow dots on the rim show how many batteries a star has.\n\nBombers are the answer: every $bombersPerBattery bombers destroy one battery before it shoots. Against many batteries that saves ships. Against stars without batteries fighters are better, as a bomber costs as much as two fighters, is slower and defends worse.\n\nFrom $minRaiders bombers that come through, the production of an enemy star drops as well, by $maxRaidLoss at most. Both also happen if the attack fails.';
  }

  @override
  String get manualFog => 'Fog and radar';

  @override
  String manualFogText(String rules) {
    String _temp0 = intl.Intl.selectLogic(rules, {
      'basic': 'who owns a star and what it produces',
      'other':
          'who owns a star, what it produces and how many batteries it has',
    });
    return 'You see only what is close to your stars: $_temp0. You know the garrison only after a battle, it is then shown in brackets. Everything else stays visible as a pale memory.\n\nFleets of others show up as a diamond on the radar if they pass close to one of your stars. Large fleets are noticed from further away. The dotted trail shows where the fleet came from. You do not learn where it is going.';
  }

  @override
  String get manualUprisings => 'Uprisings';

  @override
  String manualUprisingsText(
    int calm,
    int rebels,
    int maxBatteries,
    int calmRounds,
  ) {
    return 'If a player has more than $calm % of the average strength, their stars may rise. The bigger the lead, the bigger the risk. It is shown at the top and at each star.\n\nThere are $rebels times as many rebels as the star produces. So a garrison helps, and each battery lowers the risk. With $maxBatteries batteries a star is safe, home stars and your last star always are.\n\nA star that is lost becomes neutral. After that it is quiet there for $calmRounds rounds.';
  }

  @override
  String get manualPacts => 'Alliances';

  @override
  String manualPactsText(int notice) {
    return 'With three or more players you can offer an alliance to another one with the handshake button. It holds as soon as they accept.\n\nAllies do not attack each other. If their fleets arrive together, they fight as one. The stronger one gets the star, and the remaining ships of the other fly home. Ships you send to a star of your ally are a present.\n\nIf both want it, they also share their sight.\n\nAfter notice, the alliance holds for $notice more rounds. Whoever gives notice loses the shared sight at once. Only one can win: if only the two are left, the alliance ends by itself.';
  }

  @override
  String get manualOpponents => 'Players';

  @override
  String manualOpponentsText(String rules) {
    String _temp0 = intl.Intl.selectLogic(rules, {
      'basic': 'three',
      'other': 'four',
    });
    String _temp1 = intl.Intl.selectLogic(rules, {
      'basic': ' and rarely upgrades',
      'other': ', rarely upgrades and forms no alliances',
    });
    String _temp2 = intl.Intl.selectLogic(rules, {
      'basic': '',
      'other': '\n• Fortress: builds many batteries at its border.',
    });
    return 'Every place but the first can be played by a human or a computer. Several humans pass the device on. Before the game you can give names to everybody.\n\nComputers do not cheat, they only know what you would know in their place. There are $_temp0 kinds:\n• Balanced\n• Rusher: attacks early$_temp1.$_temp2\n• Economy: upgrades first. The easiest one in a game for two.';
  }

  @override
  String get details => 'Details';

  @override
  String get attackers => 'Attackers';

  @override
  String get defenders => 'Defenders';

  @override
  String get sent => 'Strength';

  @override
  String get lostToBatteries => 'Lost to batteries';

  @override
  String get lostInBattle => 'Lost in battle';

  @override
  String get leftOver => 'Left';

  @override
  String get morale => 'Strength of fighters';

  @override
  String percent(int n) {
    return '$n %';
  }

  @override
  String get batteriesDestroyed => 'Batteries destroyed';

  @override
  String get createOnline => 'Create an online game';

  @override
  String get joinOnline => 'Join with a code';

  @override
  String get openGames => 'Open games';

  @override
  String get openGamesHint => 'Join without an invitation';

  @override
  String get openGamesNone => 'No game is waiting for players at the moment.';

  @override
  String get serverInvalid => 'Please enter the address of a server.';

  @override
  String get serverPassword => 'Password of the server';

  @override
  String get seatOpen => 'Player';

  @override
  String get seatFree => 'Free';

  @override
  String get seatFreeForAll => 'Free for everybody';

  @override
  String get seatFreeInvited => 'Free for invited players';

  @override
  String get visibleToAll => 'Visible to everybody';

  @override
  String get visibleToAllHint =>
      'Anybody on this server can join. Nobody sees names or the code.';

  @override
  String get timeForRound => 'Time per round';

  @override
  String get limitNone => 'No limit';

  @override
  String limitDays(int n) {
    return '$n days';
  }

  @override
  String limitHours(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String limitMinutes(int n) {
    return '$n minutes';
  }

  @override
  String get limitHint =>
      'Once all have finished, the game goes on at once. If the time runs out before, what has been planned so far counts. The computer plays for those who miss the limit three times in a row, until they return.';

  @override
  String get visibleNeedsLimit => 'A limit is advisable with strangers.';

  @override
  String get createGame => 'Create game';

  @override
  String get join => 'Join';

  @override
  String get codeOrLink => 'Code or link';

  @override
  String get codeInvalid => 'This is neither a code nor a link to a game.';

  @override
  String get waitingForPlayers => 'Waiting for players';

  @override
  String get gameCode => 'Code for joining';

  @override
  String inviteText(String link) {
    return 'Play Weltraumschlacht with me: $link';
  }

  @override
  String get scanPrompt => 'Scan the QR code of the game';

  @override
  String get scanInvalid => 'This QR code does not belong to a game.';

  @override
  String get inviteHint =>
      'Send the code or the link to the other players. They need the same server. The game starts by itself once everybody is there.';

  @override
  String get listedHint => 'The game is also in the list of open games.';

  @override
  String get startNow => 'Start now';

  @override
  String get startNowHint => 'The computer takes the free places.';

  @override
  String get leaveGame => 'Leave game';

  @override
  String get leaveQuestion => 'Leave the game? Your place becomes free again.';

  @override
  String get leaveCreatorQuestion =>
      'Leave the game? It will be deleted for everybody.';

  @override
  String get connecting => 'Connecting …';

  @override
  String get unreachable => 'The server cannot be reached.';

  @override
  String get retry => 'Try again';

  @override
  String get reconnect => 'Continue here';

  @override
  String get refresh => 'Refresh';

  @override
  String get srvVersion =>
      'App and server do not fit together. Please update both.';

  @override
  String get srvPassword => 'The password is wrong.';

  @override
  String get srvUnknownCode => 'No waiting game has this code.';

  @override
  String get srvUnknownTicket =>
      'This access is no longer valid, or the game has been deleted.';

  @override
  String get srvTooLate => 'Too late: the game has started already or is full.';

  @override
  String get srvFull => 'The server is full.';

  @override
  String get srvTooMany => 'Too many attempts. Please try again later.';

  @override
  String get srvReplaced => 'The game is open on another device.';

  @override
  String get srvOther => 'The server refused the request.';

  @override
  String get statusLobby => 'Waiting for players';

  @override
  String get statusYourTurn => 'Your turn';

  @override
  String get statusWaiting => 'Waiting for the others';

  @override
  String leftDays(int n) {
    return '$n days left';
  }

  @override
  String leftHours(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n hours left',
      one: '1 hour left',
    );
    return '$_temp0';
  }

  @override
  String leftMinutes(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n minutes left',
      one: '1 minute left',
    );
    return '$_temp0';
  }

  @override
  String leftSeconds(int n) {
    return '$n s left';
  }

  @override
  String waitingFor(String names) {
    return 'Waiting for $names';
  }

  @override
  String othersReady(String names) {
    return 'Finished: $names';
  }

  @override
  String get noConnection => 'No connection, trying again';

  @override
  String get computerForYou => 'The computer plays for you';

  @override
  String get takeOver => 'Play again yourself';

  @override
  String get reopen => 'Change it after all';

  @override
  String get handOver => 'Leave it to the computer';

  @override
  String get handOverQuestion =>
      'The computer plays for you until you return. The others no longer have to wait for you.';

  @override
  String get otherDevice => 'Play on another device';

  @override
  String get newTicket => 'New access';

  @override
  String newTicketQuestion(String name) {
    return 'Create a new link for $name? The old one will no longer work. All players will be told.';
  }

  @override
  String get seatConnected => 'connected';

  @override
  String get seatOffline => 'not connected';

  @override
  String get seatReady => 'finished';

  @override
  String get seatPlanning => 'still planning';

  @override
  String get seatAway => 'replaced by the computer';

  @override
  String missedN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'missed $n limits',
      one: 'missed 1 limit',
    );
    return '$_temp0';
  }

  @override
  String noticeNewTicket(String name) {
    return '$name was given a new access.';
  }

  @override
  String noticeMissed(String name) {
    return '$name did not finish in time.';
  }

  @override
  String get noticeMissedYou => 'You did not finish in time.';

  @override
  String noticeAway(String name) {
    return 'The computer now plays for $name.';
  }

  @override
  String noticeReturned(String name) {
    return '$name is playing again.';
  }

  @override
  String get noticeReturnedYou => 'You are playing again.';

  @override
  String get manualOnline => 'Playing online';

  @override
  String manualOnlineText(int missed) {
    return 'One player creates the game and sends the code or the link to the others. Nobody needs an account: the access to your place is kept on your device.\n\nAll plan at the same time. With \"End round\" you have finished. While others are still planning, you can open your plan again and change it. Once all have finished, the round is played at once. If the time runs out before, your plan counts as it is.\n\nThe computer plays for those who miss the limit $missed times in a row, until they return. You can also take a break: tap the line below the title bar. It also shows who is still planning, and lets you continue on another device.';
  }

  @override
  String humansN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n humans',
      one: '1 human',
    );
    return '$_temp0';
  }

  @override
  String freeN(int n) {
    return '$n free';
  }

  @override
  String invitedN(int n) {
    return '$n for invited players';
  }

  @override
  String computersN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n computers',
      one: '1 computer',
    );
    return '$_temp0';
  }

  @override
  String get computer => 'Computer';

  @override
  String legalese(String url) {
    return '© 2026 Christoph Bayer\nFree software under the GNU GPL, version 3, without any warranty.\nSource code: $url';
  }

  @override
  String get overviewHint =>
      'Shows the whole map in the corner as soon as it does not fit on the screen. Tap it to go there.';

  @override
  String get settingsMap => 'Map';

  @override
  String get settingsApp => 'About the app';

  @override
  String get licensesHint => 'Free software that is part of this app';

  @override
  String get createOnlineHint =>
      'You get a code, a link and a QR code to invite others.';

  @override
  String get joinOnlineHint => 'With the code or link you were given';

  @override
  String get training => 'Training';

  @override
  String get trainingBasicAbout =>
      'Only fighters and few rules. Here you learn all you need for a first game.';

  @override
  String get trainingStandardAbout =>
      'Now there are batteries, bombers, long journeys, uprisings and pacts too. It is best to play the exercises above first.';

  @override
  String get trainingIntro =>
      'Short tasks that show you the game. Hints appear when they help. There is no time limit, and you can play every exercise as often as you like and in any order.';

  @override
  String get exerciseWon => 'Exercise done';

  @override
  String get exerciseLost => 'Not done yet';

  @override
  String get exerciseLostHint => 'Your last star has fallen. Just try again.';

  @override
  String get exerciseAgain => 'Try again';

  @override
  String get exerciseNext => 'Next exercise';

  @override
  String get toTraining => 'To the training';

  @override
  String goalRate(int n, int goal) {
    return 'Goal: production $n of $goal';
  }

  @override
  String get goalHidden => 'Goal: find the home star of the enemy';

  @override
  String goalStars(int n, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$n of $goal stars',
      one: 'take the marked star',
    );
    return 'Goal: $_temp0';
  }

  @override
  String get goalDefeat => 'Goal: defeat the enemy';

  @override
  String get exFirstFleet => 'First fleet';

  @override
  String get exFirstFleetAbout => 'Send ships and take free stars';

  @override
  String get exFirstFleetStory =>
      'Your home star Alpha has built its first ships. The stars around it belong to nobody yet. Only a few defenders keep watch there, and each star you win will build for you.\n\nSend out your first fleet.';

  @override
  String get exFirstFleetTask => 'Take the two marked stars, Vega and Rigel.';

  @override
  String get exFirstFleetDone =>
      'You can now send fleets and take stars. That is the core of the game.';

  @override
  String get exGrowth => 'Ships or growth';

  @override
  String get exGrowthAbout => 'Build fighters or raise the production';

  @override
  String get exGrowthStory =>
      'On Alpha they argue: should the shipyard go on building fighters or make itself larger? It cannot do both at once. Those who only upgrade have no ships. Those who only build ships stay small.\n\nNobody threatens you here. Find the right balance.';

  @override
  String exGrowthTask(int goal) {
    return 'Reach a production of $goal on all your stars together.';
  }

  @override
  String get exGrowthDone =>
      'Upgrades pay off early and where it is quiet. You still need ships.';

  @override
  String get exSupply => 'Supply';

  @override
  String get exSupplyAbout => 'Send ships to the front by themselves';

  @override
  String get exSupplyStory =>
      'Four stars are yours already, but Nova is heavily guarded: 60 fighters stand there. None of your stars can do it alone.\n\nAltair is closest to Nova. Let all new ships fly there by themselves instead of giving new orders each round.';

  @override
  String get exSupplyTask =>
      'Take the strongly held star Nova. Gather enough ships on Altair first.';

  @override
  String get exSupplyDone =>
      'With \"Every round\", quiet stars supply the front without you having to think of it.';

  @override
  String get exFirstEnemy => 'First enemy';

  @override
  String get exFirstEnemyAbout => 'Win against a weak computer';

  @override
  String get exFirstEnemyStory =>
      'So far the stars have only kept still. Now somebody else builds ships: Red, over there on Beta. Red has only one star, but is already looking for more.\n\nYou begin stronger. Use that while it lasts.';

  @override
  String get exFirstEnemyTask =>
      'Defeat the red enemy. They begin weaker than you, but build ships as well.';

  @override
  String get exFirstEnemyDone =>
      'Your first victory over an enemy. A real game works the same way, but there all begin equally strong.';

  @override
  String get exInFog => 'In the fog';

  @override
  String get exInFogAbout => 'Understand fog and radar';

  @override
  String get exInFogStory =>
      'Thick fog lies over this part of the galaxy. Your stars see only what is around them, and the radar reports foreign fleets, but not where they are going.\n\nSomewhere out there is the home of Red. Feel your way forward star by star.';

  @override
  String get exInFogTask =>
      'The home star of the enemy is somewhere in the fog. Find and take it.';

  @override
  String get exInFogDone =>
      'You manage without seeing everything. Now you are ready for a real game.';

  @override
  String get lessonFailed =>
      'The attack has failed, that happens. Defenders shoot more often. Send more ships at once next time.';

  @override
  String get lessonAttacked =>
      'A foreign fleet is flying to one of your stars. Keep enough ships there or send help, which fights at once.';

  @override
  String get lessonRadar =>
      'The diamond is a foreign fleet on your radar. You see where it came from, but not where it is going.';

  @override
  String lessonSelect(String mouse) {
    String _temp0 = intl.Intl.selectLogic(mouse, {
      'true': 'Click it.',
      'other': 'Tap it.',
    });
    return 'The blue star is yours. $_temp0 The number beside it shows how many ships are there.';
  }

  @override
  String lessonAim(String mouse) {
    String _temp0 = intl.Intl.selectLogic(mouse, {
      'true': 'Right-click',
      'other': 'Now tap',
    });
    return 'Grey stars belong to nobody. $_temp0 a marked star to choose it as the target.';
  }

  @override
  String get lessonSend =>
      'Here you see how long the flight takes and how good your chance is. Choose the number of ships and then \"Send\".';

  @override
  String get lessonEndRound =>
      'The order is given, and you can still take it back. \"End round\" makes everything happen.';

  @override
  String get lessonFlying =>
      'Your fleet is on its way and cannot turn back. End rounds until it arrives. At home, new fighters join every round.';

  @override
  String get lessonTaken =>
      'The star is yours now and builds fighters itself. You can send fleets from there, too.';

  @override
  String get lessonUpgrade =>
      'Select your star and then \"Upgrade\". It then builds no fighters, but raises its production.';

  @override
  String lessonCost(int until) {
    return 'An upgrade takes as many rounds as the production. From a production of $until on, the star builds fighters again afterwards, so choose \"Upgrade\" once more.';
  }

  @override
  String get lessonExpand =>
      'Stars you take count as well. With a few fighters you grow faster than by upgrades alone.';

  @override
  String get lessonTransfer =>
      'Select Vega, then Altair as the target, and there \"Every round\". From now on all new fighters fly there by themselves.';

  @override
  String get lessonGather =>
      'Set this up on Alpha and Rigel as well. Wait on Altair until the chance against Nova is good, then attack with all at once.';

  @override
  String lessonEnemy(int n) {
    return 'Defenders have $n % of the firepower of attackers. So attack only with clearly more ships, and mind the chance.';
  }

  @override
  String get lessonTogether =>
      'Fleets that arrive in the same round fight together. Gather your ships on a star close to the enemy before you attack.';

  @override
  String get lessonFog =>
      'You only see what lies in the light area around your stars. You do not know the garrison of other stars, only their production.';

  @override
  String get lessonSight =>
      'Every new star widens your sight. So you get closer to the enemy star by star.';

  @override
  String get lessonFound =>
      'Red is the enemy. You only know how many ships are there after a battle. Better send too many than too few.';

  @override
  String get awardsGames => 'Games';

  @override
  String get awardsStandard => 'Only with the standard rules';

  @override
  String get awardsNote =>
      'Finished games count in which you are the only human at this device, online as well. Exercises and missions count only for their own awards.';

  @override
  String get mdFirstStar => 'First star';

  @override
  String get mdFirstStarHint => 'Took a star';

  @override
  String get mdFirstWin => 'First victory';

  @override
  String get mdFirstWinHint => 'Won a game';

  @override
  String get mdTenWins => 'Ten victories';

  @override
  String mdTenWinsHint(int n) {
    return 'Won $n games';
  }

  @override
  String get mdHundredStars => 'Star collector';

  @override
  String mdHundredStarsHint(int n) {
    return 'Took $n stars altogether';
  }

  @override
  String get mdQuickWin => 'Lightning victory';

  @override
  String mdQuickWinHint(int n) {
    return 'Won in round $n at the latest';
  }

  @override
  String get mdUnbeaten => 'Unbeaten';

  @override
  String get mdUnbeatenHint => 'Won without losing a star';

  @override
  String get mdThreeRivals => 'One against three';

  @override
  String get mdThreeRivalsHint => 'Won against three rivals';

  @override
  String get mdLargeGalaxy => 'Large galaxy';

  @override
  String get mdLargeGalaxyHint => 'Won in a large galaxy';

  @override
  String get mdAllRules => 'Knows all rules';

  @override
  String get mdAllRulesHint => 'Won with the basic and the standard rules';

  @override
  String get mdAllCharacters => 'Good judge of character';

  @override
  String get mdAllCharactersHint => 'Won against all four kinds of computers';

  @override
  String get mdHumanWin => 'Human to human';

  @override
  String get mdHumanWinHint => 'Won online against a human';

  @override
  String get mdFortress => 'Fortress breaker';

  @override
  String mdFortressHint(int n) {
    return 'Took a star with $n batteries';
  }

  @override
  String get mdCalm => 'Kept calm';

  @override
  String get mdCalmHint => 'Put down an uprising';

  @override
  String get mdPartners => 'Strong partners';

  @override
  String get mdPartnersHint => 'Took a star together with your ally';

  @override
  String get mdBasicTraining => 'Basic training';

  @override
  String get mdBasicTrainingHint => 'Completed all five basic exercises';

  @override
  String get exerciseLostPartner =>
      'Only two are left, so the pact is over. Begin again and join an attack earlier.';

  @override
  String get goalTogether => 'Goal: take a star together with green';

  @override
  String get exFortress => 'Fortress';

  @override
  String get exFortressAbout => 'Bombers against batteries';

  @override
  String get exFortressStory =>
      'Nova is a fortress. Five batteries surround the star and fire at all that comes near, even before the battle begins. Fighters alone hardly get through.\n\nYour shipyards can build bombers now. They are slow, but made for just this.';

  @override
  String get exFortressTask =>
      'Take the fortress Nova. It has 5 batteries, the yellow dots at its edge.';

  @override
  String get exFortressDone =>
      'Bombers clear the batteries, fighters do the rest. Use batteries yourself to protect important stars.';

  @override
  String get exLongRoad => 'Long ways';

  @override
  String get exLongRoadAbout => 'Tired fighters and stopovers';

  @override
  String get exLongRoadStory =>
      'Nova lies at the other end of the map. Those who fly there without a stop arrive tired and fight badly.\n\nTwo small stars lie on the way. They build next to nothing, but your fighters can rest there.';

  @override
  String get exLongRoadTask =>
      'Take the distant star Nova. Vega and Rigel lie on the way.';

  @override
  String get exLongRoadDone =>
      'Whoever stops on the way arrives rested. So gather your ships close to the target.';

  @override
  String get exUnrest => 'Unrest';

  @override
  String get exUnrestAbout => 'Prevent and put down uprisings';

  @override
  String get exUnrestStory =>
      'Almost everything here is yours, and Red is far away and weak. But those who are this strong have other worries: there is unrest on your own stars.\n\nIf you send all ships away, an uprising may break out behind you. Conquer Nova without losing what you have at home.';

  @override
  String get exUnrestTask =>
      'Take Nova and hold your five stars meanwhile. You can take lost stars back.';

  @override
  String get exUnrestDone =>
      'The further ahead you are, the more unrest there is. Garrisons and batteries keep your stars together.';

  @override
  String get exPartners => 'Stronger together';

  @override
  String get exPartnersAbout => 'Make a pact and attack together';

  @override
  String get exPartnersStory =>
      'Red is stronger than you and stronger than Green. Alone it will be hard for both of you.\n\nGreen will listen to you, Red will not. Offer Green a pact, and attack a star so that your fleets arrive in the same round.';

  @override
  String get exPartnersTask =>
      'Form a pact with green and take a star together.';

  @override
  String get exPartnersDone =>
      'Together you manage what is too hard alone. But remember: in the end only one can win.';

  @override
  String get lessonRising =>
      'An uprising! With a large enough garrison it is soon over. You can take a lost star back, and then it stays calm for a long time.';

  @override
  String lessonBatteries(int n) {
    return 'Before the battle, every battery shoots down up to $n fighters of each fleet. With fighters alone it gets expensive.';
  }

  @override
  String lessonBombers(int n) {
    return 'Every $n bombers destroy one battery before it shoots. Select one of your stars and then \"Bombers\".';
  }

  @override
  String get lessonMixed =>
      'The first bombers are ready. Send them together with many fighters. The fleet then flies as slowly as the bombers, but arrives together.';

  @override
  String lessonTired(int from, int n, int min) {
    return 'Nova is far away. From round $from of a flight on, fighters lose $n % of their strength per round, down to $min % at most.';
  }

  @override
  String get lessonStopover =>
      'Take Vega first and then Rigel. From there the way to Nova is short.';

  @override
  String get lessonRested =>
      'On a star of your own, fighters recover at once. With \"Every round\" you gather them further ahead, star by star.';

  @override
  String get lessonDanger =>
      'You are much stronger than red. Then your stars may rise against you. Each star shows how great the danger is.';

  @override
  String lessonBattery(int n) {
    return 'Every battery lowers the danger, and with $n batteries a star is safe. Select a star and then \"Battery\".';
  }

  @override
  String lessonGarrison(int n) {
    return '$n times as many fighters rise as the star produces. Leave more than that behind when you attack Nova. Your home star always stays calm.';
  }

  @override
  String get lessonOffer =>
      'Red is stronger than you and stronger than green. Choose the handshake at the top and offer green, computer 2, a pact with shared sight.';

  @override
  String get lessonOffered =>
      'Your offer goes out at the end of the round. Hold your stars until green answers.';

  @override
  String get lessonAllied =>
      'You are allied and do not attack each other. Gather ships on Vega, from where you reach Altair and Nova in one round.';

  @override
  String get lessonJoint =>
      'Watch the green fleets. When one flies to a star neither of you has, send yours so that it arrives in the same round.';

  @override
  String get mdAllTraining => 'Fully trained';

  @override
  String mdAllTrainingHint(int n) {
    return 'Completed all $n exercises';
  }

  @override
  String get settingsSound => 'Sound';

  @override
  String get sound => 'Sound';

  @override
  String get soundEffects => 'Effects';

  @override
  String get ambience => 'Surroundings';

  @override
  String get ambienceHint =>
      'Quiet sounds during a game. With a star large in the middle, you hear what it works on.';

  @override
  String get volume => 'Volume';

  @override
  String get titleMusic => 'Music on the start page';

  @override
  String get playAgain => 'Play again';

  @override
  String get result => 'Result';

  @override
  String get productionByRound => 'Production by round';

  @override
  String turningPoint(int n, String name) {
    return 'Production by round. Producing the most from round $n on: $name.';
  }

  @override
  String get statTaken => 'Conquered';

  @override
  String get statLost => 'Lost';

  @override
  String get statFortresses => 'Conquered with all batteries';

  @override
  String get statTogether => 'Conquered together with an ally';

  @override
  String get statCalmed => 'Uprisings put down';

  @override
  String get statBattles => 'Battles';

  @override
  String get statAttacksWon => 'Attacks won';

  @override
  String get statAttacksLost => 'Attacks lost';

  @override
  String get statDefencesWon => 'Defences won';

  @override
  String get statDefencesLost => 'Defences lost';

  @override
  String get statBuilt => 'Built';

  @override
  String get statShipsLost => 'Lost';

  @override
  String get statDestroyed => 'Enemy ships destroyed';

  @override
  String get statsOwnOnly =>
      'The game is still running. You can see the numbers of the others when it is over.';

  @override
  String get shipCost => 'Cost';

  @override
  String get shipAttack => 'Attack';

  @override
  String get shipDefence => 'Defence';

  @override
  String get shipSpeed => 'Speed';

  @override
  String get picGoal =>
      'Three realms with a free star between them. You are blue. The larger a star, the more it produces.';

  @override
  String get picRound =>
      '1 Fleet leaves, 2 star produces, 3 uprising, 4 fleet arrives and fights';

  @override
  String get picRoundBasic =>
      '1 Fleet leaves, 2 star produces, 3 fleet arrives and fights';

  @override
  String get picControls => '1 Choose your star, 2 choose the target';

  @override
  String get picProduction =>
      'The white ring shows how far the upgrade is. Each yellow dot is a battery.';

  @override
  String get picProductionBasic =>
      'The white ring shows how far the upgrade is.';

  @override
  String get picFleets =>
      '“18 · 2” means 18 ships and 2 more rounds. The dotted line is an order for every round.';

  @override
  String picBattle(int sent, int there, int chance) {
    return '$sent fighters against $there: a chance of $chance % with medium defence.';
  }

  @override
  String picBombers(int many, int low, int fighters, int bombers, int high) {
    return 'Against this star, $many fighters have a chance of $low %. $fighters fighters and $bombers bombers cost the same and have $high %.';
  }

  @override
  String get picFog =>
      'The bright area is what Sol can see. The diamond is a foreign fleet. Mira is only a memory.';

  @override
  String get picUprisings =>
      'Rigel has risen and is neutral now. Vega is safe with 5 batteries.';

  @override
  String get picPacts =>
      'Blue and green are allies. Their fleets arrive together and fight side by side.';

  @override
  String get careerRivals => 'With these opponents';

  @override
  String get careerDeeds => 'In space';

  @override
  String get careerStars => 'Stars taken';

  @override
  String get careerFights => 'Battles won';

  @override
  String get careerDestroyed => 'Ships destroyed';

  @override
  String get computerAny => 'Computers in online games';

  @override
  String computerKind(String kind) {
    return 'Computer: $kind';
  }

  @override
  String get campaign => 'Campaign';

  @override
  String get campaignsIntro =>
      'Missions that tell a story together, alone against computers.';

  @override
  String get campaignAbout =>
      'One after another, the beacons go out in the League of Mira. Find out who is behind it.';

  @override
  String get campaignTitle => 'The silent stars';

  @override
  String get campaignIntro =>
      'One after another, the beacons go out in the League of Mira. A story in seven missions with the standard rules. Each begins with forces of its own, and the next one opens once the one before is done.';

  @override
  String get campaignHint =>
      'Extra goals stay done and can also be collected one by one. If the opponent is gone, the goal is always reached.';

  @override
  String get campaignDone =>
      'The campaign is done. All beacons are burning again.';

  @override
  String get toCampaign => 'To the campaign';

  @override
  String missionN(int n, String name) {
    return 'Mission $n: $name';
  }

  @override
  String get missionLocked => 'Complete the mission before first';

  @override
  String missionExtras(int n, int all) {
    return 'Extra goals: $n of $all';
  }

  @override
  String missionWonOn(String level) {
    return 'Completed on: $level';
  }

  @override
  String get missionWon => 'Mission accomplished';

  @override
  String get missionFailed => 'Mission failed';

  @override
  String get missionLate =>
      'Time is up. Try once more, perhaps by a more direct way or at an easier level.';

  @override
  String missionFallen(String name) {
    return '$name has fallen. Try once more and gather ships there earlier.';
  }

  @override
  String get missionNext => 'Next mission';

  @override
  String get missionOrders => 'Orders';

  @override
  String missionLimit(int n) {
    return 'No more than $n rounds';
  }

  @override
  String roundsLeft(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n rounds left',
      one: 'last round',
    );
    return '$_temp0';
  }

  @override
  String missionHoldTime(int n) {
    return 'Hold out for $n rounds';
  }

  @override
  String get levelEasy => 'Easy';

  @override
  String get levelNormal => 'Normal';

  @override
  String get levelHard => 'Hard';

  @override
  String goalHold(String name) {
    return 'Goal: hold $name';
  }

  @override
  String goalFree(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Goal: $n stars left to free',
      one: 'Goal: 1 star left to free',
    );
    return '$_temp0';
  }

  @override
  String goalTopple(String name) {
    return 'Goal: defeat $name';
  }

  @override
  String bonusWithin(int n) {
    return 'Done within $n rounds';
  }

  @override
  String get bonusLoseNone => 'No star lost';

  @override
  String bonusOwnToo(String names) {
    return '$names are yours at the end';
  }

  @override
  String bonusFewLosses(int n) {
    return 'No more than $n ships lost';
  }

  @override
  String bonusDestroy(int n) {
    return 'At least $n ships destroyed';
  }

  @override
  String get bonusTogether => 'A star taken together with Oriel';

  @override
  String get bonusSpare => 'Oriel is still there at the end';

  @override
  String namesAnd(String first, String last) {
    return '$first and $last';
  }

  @override
  String get mdCampaign => 'The lights are on';

  @override
  String mdCampaignHint(int n) {
    return 'Completed all $n missions of the campaign';
  }

  @override
  String get mdCampaignAll => 'Nothing left out';

  @override
  String mdCampaignAllHint(int n) {
    return 'Completed all $n extra goals of the campaign';
  }

  @override
  String get msSilence => 'No signal';

  @override
  String get msSilenceAbout => 'Find out what has happened in the fog';

  @override
  String get msSilenceBefore =>
      'A beacon burns at every star in the League of Mira, and has for generations. Three days ago the one at Tarn went out, last night the one at Esk. Nobody answers.\n\nFly there and find out what has happened.';

  @override
  String get msSilenceGoal => 'Take back Tarn and Esk.';

  @override
  String get msSilenceAfter =>
      'The beacons of Tarn and Esk burn again. The strangers call themselves Korvath. One more star is crossed out on their maps: Brigg.';

  @override
  String get msBrigg => 'Hold Brigg';

  @override
  String get msBriggAbout => 'One star against two fleets';

  @override
  String get msBriggBefore =>
      'Brigg is the gate to the League, and Korvath is coming from two sides. A relief fleet is on its way, but still far off.\n\nBuild batteries, gather your ships and hold out.';

  @override
  String msBriggGoal(int n) {
    return 'Hold Brigg for $n rounds. If the star falls, all is lost.';
  }

  @override
  String get msBriggAfter =>
      'Brigg stands. Intercepted messages now show where the ships come from: a shipyard far out, beyond the void.';

  @override
  String get msPassage => 'Beyond the void';

  @override
  String get msPassageAbout => 'A long way and little time';

  @override
  String get msPassageBefore =>
      'There is almost nothing between Brigg and the shipyard, only a few barren stars. Those who fly the way without a stop arrive tired.\n\nKorvath does not expect you. Take Holm, the star in front of the shipyard, before that changes.';

  @override
  String get msPassageGoal => 'Conquer Holm.';

  @override
  String get msPassageAfter =>
      'With Holm, the shipyard falls too. Its stores hold no ore but grain, gathered from occupied stars. People there are starving.';

  @override
  String get msHunger => 'Empty stores';

  @override
  String get msHungerAbout => 'Grow while there is unrest at home';

  @override
  String get msHungerBefore =>
      'Korvath is far away and weak here. But the stores of the freed stars are empty, and the hungry do not ask which flag is flying. There is unrest everywhere.\n\nRaise enough to supply everybody, and leave enough ships behind.';

  @override
  String msHungerGoal(int n) {
    return 'Bring your stars to a production of $n together.';
  }

  @override
  String get msHungerAfter =>
      'The stores are filling up, and word gets around. From Oriel, the people of traders, comes a ship with a white lamp at its bow.';

  @override
  String get msOriel => 'The white lamp';

  @override
  String get msOrielAbout => 'Two against Korvath';

  @override
  String get msOrielBefore =>
      'So far Oriel has traded with everybody and fought nobody. Now the ships of Korvath stand at its door too.\n\nOffer a pact with the handshake at the top. Alone it will be hard for both of you.';

  @override
  String get msOrielGoal =>
      'Drive Korvath out of Anker, Vell and Grat. What Oriel takes counts too.';

  @override
  String get msOrielAfter =>
      'Oriel knows Korvath better than many would like. Their sun is dying, it is said. The way there leads through Skarn.';

  @override
  String get msSkarn => 'The ring of Skarn';

  @override
  String get msSkarnAbout => 'Through two bars with bombers';

  @override
  String get msSkarnBefore =>
      'Skarn is a fortress, and Wall and Zinne lie in front of it like two bars. Nobody has ever overcome so many batteries.\n\nYou will not get through without bombers. Take one of the bars first and then Skarn.';

  @override
  String get msSkarnGoal => 'Conquer Skarn.';

  @override
  String get msSkarnAfter =>
      'In Skarn there is a map with all the beacons of the League. Korvath did not put them out to blind you. They needed the energy.';

  @override
  String get msNightfall => 'Nightfall';

  @override
  String get msNightfallAbout => 'The last light of Korvath';

  @override
  String get msNightfallBefore =>
      'The sun of Korvath has almost gone out. Their worlds are freezing, and their fleet takes what it needs to survive. Nobody has answered your offers.\n\nEnd the war, together with Oriel. Only then can anybody help.';

  @override
  String get msNightfallGoal => 'Defeat Korvath until it owns no star.';

  @override
  String get msNightfallAfter =>
      'Korvath lays down its arms. The first ships land that very evening, with grain, blankets and room for everybody.\n\nA year later all beacons burn again in the League of Mira. Above Nachtfall there is a new one.';
}
