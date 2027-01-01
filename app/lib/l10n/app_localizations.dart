import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Weltraumschlacht'**
  String get appTitle;

  /// No description provided for @newGame.
  ///
  /// In en, this message translates to:
  /// **'New game'**
  String get newGame;

  /// No description provided for @roundN.
  ///
  /// In en, this message translates to:
  /// **'Round {n}'**
  String roundN(int n);

  /// No description provided for @playersN.
  ///
  /// In en, this message translates to:
  /// **'{n} players'**
  String playersN(int n);

  /// No description provided for @finished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get finished;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @loadFailed.
  ///
  /// In en, this message translates to:
  /// **'This game cannot be read.'**
  String get loadFailed;

  /// No description provided for @saveFailed.
  ///
  /// In en, this message translates to:
  /// **'The game could not be saved.'**
  String get saveFailed;

  /// No description provided for @galaxy.
  ///
  /// In en, this message translates to:
  /// **'Galaxy'**
  String get galaxy;

  /// No description provided for @sizeSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get sizeSmall;

  /// No description provided for @sizeMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get sizeMedium;

  /// No description provided for @sizeLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get sizeLarge;

  /// No description provided for @goal.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get goal;

  /// No description provided for @goalConquest.
  ///
  /// In en, this message translates to:
  /// **'Conquest'**
  String get goalConquest;

  /// No description provided for @goalDominance.
  ///
  /// In en, this message translates to:
  /// **'{n} % production'**
  String goalDominance(int n);

  /// No description provided for @goalConquestHint.
  ///
  /// In en, this message translates to:
  /// **'Be the last player left.'**
  String get goalConquestHint;

  /// No description provided for @goalDominanceHint.
  ///
  /// In en, this message translates to:
  /// **'Hold {n} % of the production of the whole map, or be the last player left.'**
  String goalDominanceHint(int n);

  /// No description provided for @fog.
  ///
  /// In en, this message translates to:
  /// **'Fog of war'**
  String get fog;

  /// No description provided for @fogHint.
  ///
  /// In en, this message translates to:
  /// **'You only see what is close to your own stars.'**
  String get fogHint;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @you.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get you;

  /// No description provided for @computerN.
  ///
  /// In en, this message translates to:
  /// **'Computer {n}'**
  String computerN(int n);

  /// No description provided for @neutral.
  ///
  /// In en, this message translates to:
  /// **'Neutral'**
  String get neutral;

  /// No description provided for @stars.
  ///
  /// In en, this message translates to:
  /// **'Stars'**
  String get stars;

  /// No description provided for @ships.
  ///
  /// In en, this message translates to:
  /// **'Ships'**
  String get ships;

  /// No description provided for @production.
  ///
  /// In en, this message translates to:
  /// **'Production'**
  String get production;

  /// No description provided for @shareOfMap.
  ///
  /// In en, this message translates to:
  /// **'{n} % of the map'**
  String shareOfMap(int n);

  /// No description provided for @endRound.
  ///
  /// In en, this message translates to:
  /// **'End round'**
  String get endRound;

  /// No description provided for @report.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get report;

  /// No description provided for @nothingHappened.
  ///
  /// In en, this message translates to:
  /// **'Nothing special happened.'**
  String get nothingHappened;

  /// No description provided for @tapStar.
  ///
  /// In en, this message translates to:
  /// **'Select one of your stars.'**
  String get tapStar;

  /// No description provided for @tapTarget.
  ///
  /// In en, this message translates to:
  /// **'Tap another star to send ships there. Tap twice to send all.'**
  String get tapTarget;

  /// No description provided for @perRound.
  ///
  /// In en, this message translates to:
  /// **'{n} per round'**
  String perRound(int n);

  /// No description provided for @upgrade.
  ///
  /// In en, this message translates to:
  /// **'Upgrade'**
  String get upgrade;

  /// No description provided for @upgradeLeft.
  ///
  /// In en, this message translates to:
  /// **'Production {to} in {n, plural, =1{1 round} other{{n} rounds}}'**
  String upgradeLeft(int to, int n);

  /// No description provided for @fullyUpgraded.
  ///
  /// In en, this message translates to:
  /// **'Fully upgraded'**
  String get fullyUpgraded;

  /// No description provided for @shipsUnknown.
  ///
  /// In en, this message translates to:
  /// **'Ships unknown'**
  String get shipsUnknown;

  /// No description provided for @shipsGuess.
  ///
  /// In en, this message translates to:
  /// **'Probably {low} to {high} fighters'**
  String shipsGuess(int low, int high);

  /// No description provided for @shipsCounted.
  ///
  /// In en, this message translates to:
  /// **'{ships} in round {round}'**
  String shipsCounted(String ships, int round);

  /// No description provided for @lastSeen.
  ///
  /// In en, this message translates to:
  /// **'Out of sight'**
  String get lastSeen;

  /// No description provided for @fromTo.
  ///
  /// In en, this message translates to:
  /// **'{from} to {to}'**
  String fromTo(String from, String to);

  /// No description provided for @travel.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 round} other{{n} rounds}} on the way'**
  String travel(int n);

  /// No description provided for @chance.
  ///
  /// In en, this message translates to:
  /// **'{n} % chance against {ships}'**
  String chance(int n, String ships);

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @half.
  ///
  /// In en, this message translates to:
  /// **'Half'**
  String get half;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @showStar.
  ///
  /// In en, this message translates to:
  /// **'Select {name}'**
  String showStar(String name);

  /// No description provided for @takeBack.
  ///
  /// In en, this message translates to:
  /// **'Take back'**
  String get takeBack;

  /// No description provided for @arrivesIn.
  ///
  /// In en, this message translates to:
  /// **'{ships} to {name}, {n, plural, =1{1 round} other{{n} rounds}}'**
  String arrivesIn(String ships, String name, int n);

  /// No description provided for @battleAt.
  ///
  /// In en, this message translates to:
  /// **'Battle at {name}'**
  String battleAt(String name);

  /// No description provided for @stage.
  ///
  /// In en, this message translates to:
  /// **'{attacker} ({a}) against {defender} ({d})'**
  String stage(String attacker, String a, String defender, String d);

  /// No description provided for @stageWon.
  ///
  /// In en, this message translates to:
  /// **'{attacker} takes the star, {left} left.'**
  String stageWon(String attacker, String left);

  /// No description provided for @stageLost.
  ///
  /// In en, this message translates to:
  /// **'{defender} holds the star, {left} left.'**
  String stageLost(String defender, String left);

  /// No description provided for @youTake.
  ///
  /// In en, this message translates to:
  /// **'You take the star, {left} left.'**
  String youTake(String left);

  /// No description provided for @youHold.
  ///
  /// In en, this message translates to:
  /// **'You hold the star, {left} left.'**
  String youHold(String left);

  /// No description provided for @upgradedTo.
  ///
  /// In en, this message translates to:
  /// **'{name} now produces {n} per round.'**
  String upgradedTo(String name, int n);

  /// No description provided for @playerOut.
  ///
  /// In en, this message translates to:
  /// **'{name} is out of the game.'**
  String playerOut(String name);

  /// No description provided for @youOut.
  ///
  /// In en, this message translates to:
  /// **'You are out of the game.'**
  String get youOut;

  /// No description provided for @victory.
  ///
  /// In en, this message translates to:
  /// **'Victory!'**
  String get victory;

  /// No description provided for @defeat.
  ///
  /// In en, this message translates to:
  /// **'Defeat'**
  String get defeat;

  /// No description provided for @wonBy.
  ///
  /// In en, this message translates to:
  /// **'{name} has won in round {n}.'**
  String wonBy(String name, int n);

  /// No description provided for @youWon.
  ///
  /// In en, this message translates to:
  /// **'You have won in round {n}.'**
  String youWon(int n);

  /// No description provided for @lostIn.
  ///
  /// In en, this message translates to:
  /// **'You lost your last star in round {n}.'**
  String lostIn(int n);

  /// No description provided for @viewMap.
  ///
  /// In en, this message translates to:
  /// **'Look at the map'**
  String get viewMap;

  /// No description provided for @backToMenu.
  ///
  /// In en, this message translates to:
  /// **'Main menu'**
  String get backToMenu;

  /// No description provided for @showAll.
  ///
  /// In en, this message translates to:
  /// **'Whole map'**
  String get showAll;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @chanceRange.
  ///
  /// In en, this message translates to:
  /// **'{low} to {high} % chance'**
  String chanceRange(int low, int high);

  /// No description provided for @shareOfGoal.
  ///
  /// In en, this message translates to:
  /// **'Map: {n} % of {goal} %'**
  String shareOfGoal(int n, int goal);

  /// No description provided for @clickTarget.
  ///
  /// In en, this message translates to:
  /// **'Right-click another star to send ships there. Double-click to send all.'**
  String get clickTarget;

  /// No description provided for @overview.
  ///
  /// In en, this message translates to:
  /// **'Overview map'**
  String get overview;

  /// No description provided for @fightersN.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 fighter} other{{n} fighters}}'**
  String fightersN(int n);

  /// No description provided for @bombersN.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 bomber} other{{n} bombers}}'**
  String bombersN(int n);

  /// No description provided for @batteriesN.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 battery} other{{n} batteries}}'**
  String batteriesN(int n);

  /// No description provided for @fighters.
  ///
  /// In en, this message translates to:
  /// **'Fighters'**
  String get fighters;

  /// No description provided for @bombers.
  ///
  /// In en, this message translates to:
  /// **'Bombers'**
  String get bombers;

  /// No description provided for @battery.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get battery;

  /// No description provided for @bombersIn.
  ///
  /// In en, this message translates to:
  /// **'{n} bombers in {rounds, plural, =1{1 round} other{{rounds} rounds}}'**
  String bombersIn(int n, int rounds);

  /// No description provided for @batteryIn.
  ///
  /// In en, this message translates to:
  /// **'Battery {n} in {rounds, plural, =1{1 round} other{{rounds} rounds}}'**
  String batteryIn(int n, int rounds);

  /// No description provided for @fightersEach.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 fighter} other{{n} fighters}} every round'**
  String fightersEach(int n);

  /// No description provided for @tired.
  ///
  /// In en, this message translates to:
  /// **'Tired fighters: {n} % attack'**
  String tired(int n);

  /// No description provided for @rateLost.
  ///
  /// In en, this message translates to:
  /// **'Production drops by {n}.'**
  String rateLost(int n);

  /// No description provided for @fortifiedTo.
  ///
  /// In en, this message translates to:
  /// **'{name} now has {batteries}.'**
  String fortifiedTo(String name, String batteries);

  /// No description provided for @rules.
  ///
  /// In en, this message translates to:
  /// **'Rules'**
  String get rules;

  /// No description provided for @rulesBasic.
  ///
  /// In en, this message translates to:
  /// **'Basic'**
  String get rulesBasic;

  /// No description provided for @rulesBasicHint.
  ///
  /// In en, this message translates to:
  /// **'Only fighters, and everything can be seen from the beginning. Good for getting to know the game.'**
  String get rulesBasicHint;

  /// No description provided for @rulesStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get rulesStandard;

  /// No description provided for @rulesStandardHint.
  ///
  /// In en, this message translates to:
  /// **'With bombers and batteries, fog, tired fighters, uprisings and alliances.'**
  String get rulesStandardHint;

  /// No description provided for @balance.
  ///
  /// In en, this message translates to:
  /// **'Defenders'**
  String get balance;

  /// No description provided for @balanceAggressive.
  ///
  /// In en, this message translates to:
  /// **'Equal'**
  String get balanceAggressive;

  /// No description provided for @balanceStandard.
  ///
  /// In en, this message translates to:
  /// **'Strong'**
  String get balanceStandard;

  /// No description provided for @balanceDefensive.
  ///
  /// In en, this message translates to:
  /// **'Very strong'**
  String get balanceDefensive;

  /// No description provided for @balanceHint.
  ///
  /// In en, this message translates to:
  /// **'Defenders have {n} % of the firepower of attackers.'**
  String balanceHint(int n);

  /// No description provided for @uprisings.
  ///
  /// In en, this message translates to:
  /// **'Uprisings'**
  String get uprisings;

  /// No description provided for @uprisingsHint.
  ///
  /// In en, this message translates to:
  /// **'Whoever is much stronger than the average has to expect uprisings on their stars.'**
  String get uprisingsHint;

  /// No description provided for @unrest.
  ///
  /// In en, this message translates to:
  /// **'Risk of an uprising: {n} % per round'**
  String unrest(int n);

  /// No description provided for @unrestSomewhere.
  ///
  /// In en, this message translates to:
  /// **'Risk of uprisings'**
  String get unrestSomewhere;

  /// No description provided for @uprisingAt.
  ///
  /// In en, this message translates to:
  /// **'Uprising on {name}'**
  String uprisingAt(String name);

  /// No description provided for @uprisingForces.
  ///
  /// In en, this message translates to:
  /// **'{rebels} against your garrison ({garrison})'**
  String uprisingForces(String rebels, String garrison);

  /// No description provided for @uprisingLost.
  ///
  /// In en, this message translates to:
  /// **'The star is lost and neutral now, still there: {left}.'**
  String uprisingLost(String left);

  /// No description provided for @everyRound.
  ///
  /// In en, this message translates to:
  /// **'Every round'**
  String get everyRound;

  /// No description provided for @everyRoundHint.
  ///
  /// In en, this message translates to:
  /// **'\"Every round\" sends everything but {ships} from now on.'**
  String everyRoundHint(String ships);

  /// No description provided for @transferTo.
  ///
  /// In en, this message translates to:
  /// **'Every round to {name}, staying here: {ships}'**
  String transferTo(String name, String ships);

  /// No description provided for @transferPaused.
  ///
  /// In en, this message translates to:
  /// **'The transfer to {name} pauses, as the star is not yours.'**
  String transferPaused(String name);

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @playerN.
  ///
  /// In en, this message translates to:
  /// **'Player {n}'**
  String playerN(int n);

  /// No description provided for @players.
  ///
  /// In en, this message translates to:
  /// **'Players'**
  String get players;

  /// No description provided for @human.
  ///
  /// In en, this message translates to:
  /// **'Human'**
  String get human;

  /// No description provided for @mixed.
  ///
  /// In en, this message translates to:
  /// **'Surprise'**
  String get mixed;

  /// No description provided for @balanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get balanced;

  /// No description provided for @rush.
  ///
  /// In en, this message translates to:
  /// **'Rusher'**
  String get rush;

  /// No description provided for @fortress.
  ///
  /// In en, this message translates to:
  /// **'Fortress'**
  String get fortress;

  /// No description provided for @economy.
  ///
  /// In en, this message translates to:
  /// **'Economy'**
  String get economy;

  /// No description provided for @turnOf.
  ///
  /// In en, this message translates to:
  /// **'It is the turn of {name}'**
  String turnOf(String name);

  /// No description provided for @passOn.
  ///
  /// In en, this message translates to:
  /// **'Pass the device on. Everybody else please looks away.'**
  String get passOn;

  /// No description provided for @continueTurn.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get continueTurn;

  /// No description provided for @gameOver.
  ///
  /// In en, this message translates to:
  /// **'Game over'**
  String get gameOver;

  /// No description provided for @pacts.
  ///
  /// In en, this message translates to:
  /// **'Alliances'**
  String get pacts;

  /// No description provided for @pactsHint.
  ///
  /// In en, this message translates to:
  /// **'Two players can form an alliance and then do not attack each other.'**
  String get pactsHint;

  /// No description provided for @pactsExplained.
  ///
  /// In en, this message translates to:
  /// **'Allies do not attack each other, fight together and can give each other ships. After notice, the alliance holds for {n} more rounds. Only one can win.'**
  String pactsExplained(int n);

  /// No description provided for @shareSight.
  ///
  /// In en, this message translates to:
  /// **'Share sight'**
  String get shareSight;

  /// No description provided for @shareSightHint.
  ///
  /// In en, this message translates to:
  /// **'Only if both want it.'**
  String get shareSightHint;

  /// No description provided for @partner.
  ///
  /// In en, this message translates to:
  /// **'Ally'**
  String get partner;

  /// No description provided for @give.
  ///
  /// In en, this message translates to:
  /// **'Give'**
  String get give;

  /// No description provided for @isOut.
  ///
  /// In en, this message translates to:
  /// **'Out of the game'**
  String get isOut;

  /// No description provided for @offerPact.
  ///
  /// In en, this message translates to:
  /// **'Offer alliance'**
  String get offerPact;

  /// No description provided for @offerGoesOut.
  ///
  /// In en, this message translates to:
  /// **'Your offer goes out at the end of the round.'**
  String get offerGoesOut;

  /// No description provided for @offerAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted, holds from the next round on.'**
  String get offerAccepted;

  /// No description provided for @offerRevoked.
  ///
  /// In en, this message translates to:
  /// **'The offer is off the table.'**
  String get offerRevoked;

  /// No description provided for @offerUntil.
  ///
  /// In en, this message translates to:
  /// **'Your offer stands until round {n}.'**
  String offerUntil(int n);

  /// No description provided for @offersWithSight.
  ///
  /// In en, this message translates to:
  /// **'Offers an alliance with shared sight.'**
  String get offersWithSight;

  /// No description provided for @offersWithoutSight.
  ///
  /// In en, this message translates to:
  /// **'Offers an alliance without shared sight.'**
  String get offersWithoutSight;

  /// No description provided for @onePactOnly.
  ///
  /// In en, this message translates to:
  /// **'You already have an alliance, more than one is not possible.'**
  String get onePactOnly;

  /// No description provided for @pactWithSight.
  ///
  /// In en, this message translates to:
  /// **'Allied, with shared sight'**
  String get pactWithSight;

  /// No description provided for @pactWithoutSight.
  ///
  /// In en, this message translates to:
  /// **'Allied, without shared sight'**
  String get pactWithoutSight;

  /// No description provided for @pactEndsIn.
  ///
  /// In en, this message translates to:
  /// **'The alliance ends with round {n}.'**
  String pactEndsIn(int n);

  /// No description provided for @endPact.
  ///
  /// In en, this message translates to:
  /// **'Give notice'**
  String get endPact;

  /// No description provided for @accept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get accept;

  /// No description provided for @turnDown.
  ///
  /// In en, this message translates to:
  /// **'Turn down'**
  String get turnDown;

  /// No description provided for @revoke.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get revoke;

  /// No description provided for @pactOffered.
  ///
  /// In en, this message translates to:
  /// **'{name} offers you an alliance.'**
  String pactOffered(String name);

  /// No description provided for @pactTurnedDown.
  ///
  /// In en, this message translates to:
  /// **'{name} does not want an alliance with you.'**
  String pactTurnedDown(String name);

  /// No description provided for @pactMade.
  ///
  /// In en, this message translates to:
  /// **'You are now allied with {name}.'**
  String pactMade(String name);

  /// No description provided for @pactEnding.
  ///
  /// In en, this message translates to:
  /// **'Your alliance with {name} ends with round {n}.'**
  String pactEnding(String name, int n);

  /// No description provided for @pactOver.
  ///
  /// In en, this message translates to:
  /// **'Your alliance with {name} is over.'**
  String pactOver(String name);

  /// No description provided for @giftFrom.
  ///
  /// In en, this message translates to:
  /// **'{name} gives you {ships}, on the way to {star}.'**
  String giftFrom(String name, String ships, String star);

  /// No description provided for @turnedBack.
  ///
  /// In en, this message translates to:
  /// **'{ships} return from {name}.'**
  String turnedBack(String ships, String name);

  /// No description provided for @manualGoal.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get manualGoal;

  /// No description provided for @manualGoalText.
  ///
  /// In en, this message translates to:
  /// **'You start with a home star and want to rule the galaxy.\n\nDepending on the goal, the last one left wins, or whoever first holds the chosen share of the production of the whole map. The last player left always wins.\n\nWhoever has neither stars nor fleets is out.'**
  String get manualGoalText;

  /// No description provided for @manualRules.
  ///
  /// In en, this message translates to:
  /// **'Basic and standard'**
  String get manualRules;

  /// No description provided for @manualRulesText.
  ///
  /// In en, this message translates to:
  /// **'Before a new game you choose the rules:\n\n• Basic: there are only fighters, and everything can be seen from the beginning. Good for getting to know the game. You can add the fog.\n• Standard: adds bombers and batteries, the fog, tired fighters, uprisings and alliances. Fog, uprisings and alliances can be switched off one by one.\n\nIf you open the manual during a game, it shows only what that game has.'**
  String get manualRulesText;

  /// No description provided for @manualRound.
  ///
  /// In en, this message translates to:
  /// **'A round'**
  String get manualRound;

  /// No description provided for @manualRoundText.
  ///
  /// In en, this message translates to:
  /// **'Everybody plans at the same time, and nobody sees the orders of the others. Until the end of the round you can take everything back.\n\nThen this happens in turn:\n1. Fleets leave.\n2. Stars produce.\n{uprisings, select, false{3} other{3. Uprisings break out.\n4}}. Fleets arrive and fight.\n\nSo new ships can leave only in the next round, but defend their star at once.'**
  String manualRoundText(String uprisings);

  /// No description provided for @manualControls.
  ///
  /// In en, this message translates to:
  /// **'Controls'**
  String get manualControls;

  /// No description provided for @manualControlsText.
  ///
  /// In en, this message translates to:
  /// **'With a finger:\n• Tap an own star, then tap the target and choose the ships.\n• Tap the target twice to send all.\n• A long press selects a star directly.\n• Drag to move the map, use two fingers to zoom.\n• Tap twice on empty space to see all known stars.\n\nWith the mouse:\n• Left selects a star, right chooses the target.\n• A right double click sends all.\n• The wheel zooms.\n• Esc clears the selection, E ends the round.\n\nThe overview map can be switched off in the settings, in the menu at the top right.'**
  String get manualControlsText;

  /// No description provided for @manualProduction.
  ///
  /// In en, this message translates to:
  /// **'Production'**
  String get manualProduction;

  /// No description provided for @manualProductionText.
  ///
  /// In en, this message translates to:
  /// **'Each of your stars works on one thing:\n\n• Fighters: as many as the production in every round.\n{rules, select, basic{} other{• Bombers: as many as the production every {bomberRounds} rounds.\n}}• Upgrade: takes as many rounds as the production and raises it by 1, up to {maxRate}. Below {upgradeUntil} it goes on by itself.{rules, select, basic{} other{\n• Battery: the first costs as much as {batteryCost} fighters, each further one {batteryCost} more. At most {maxBatteries} per star.}}\n\nSwitching loses the progress.'**
  String manualProductionText(
    String rules,
    int bomberRounds,
    int maxRate,
    int upgradeUntil,
    int batteryCost,
    int maxBatteries,
  );

  /// No description provided for @manualFleets.
  ///
  /// In en, this message translates to:
  /// **'Fleets'**
  String get manualFleets;

  /// No description provided for @manualFleetsText.
  ///
  /// In en, this message translates to:
  /// **'A fleet flies for at least one round and cannot turn back.{rules, select, basic{} other{ Bombers are slower, and a mixed fleet is as fast as its bombers.\n\nFighters get tired on long ways: from round {tiredFrom} on they lose {tiredness} % of their strength in attack per round, down to {minMorale} % at worst. Bombers do not get tired.}}\n\nWith \"Every round\", a star sends everything above the garrison you chose to another own star by itself. This shows as a dotted line and can be stopped at the star.'**
  String manualFleetsText(
    String rules,
    int tiredFrom,
    int tiredness,
    int minMorale,
  );

  /// No description provided for @manualBattle.
  ///
  /// In en, this message translates to:
  /// **'Battle'**
  String get manualBattle;

  /// No description provided for @manualBattleText.
  ///
  /// In en, this message translates to:
  /// **'Help arrives before the attackers. If there are several, the strongest one fights first.\n\nDefenders shoot more often, depending on the setting of the game. So you mostly need clearly more ships than the enemy. When sending, you see the chance if the garrison is known.\n\nIf you take the star of a player, its production drops by {conquestLoss}{rules, select, basic{} other{ and half of the batteries remain}}. Neutral stars lose no production.\n\nIf nobody is left in the end, the star stays with the defender.'**
  String manualBattleText(String rules, int conquestLoss);

  /// No description provided for @manualBombers.
  ///
  /// In en, this message translates to:
  /// **'Batteries and bombers'**
  String get manualBombers;

  /// No description provided for @manualBombersText.
  ///
  /// In en, this message translates to:
  /// **'Batteries shoot at each attacking party before the battle, and each hits {batteryKills} fighters. Only when all fighters are gone, they hit bombers, but only half as many. The yellow dots on the rim show how many batteries a star has.\n\nBombers are the answer: every {bombersPerBattery} bombers destroy one battery before it shoots. Against many batteries that saves ships. Against stars without batteries fighters are better, as a bomber costs as much as two fighters, is slower and defends worse.\n\nFrom {minRaiders} bombers that come through, the production of an enemy star drops as well, by {maxRaidLoss} at most. Both also happen if the attack fails.'**
  String manualBombersText(
    int batteryKills,
    int bombersPerBattery,
    int minRaiders,
    int maxRaidLoss,
  );

  /// No description provided for @manualFog.
  ///
  /// In en, this message translates to:
  /// **'Fog and radar'**
  String get manualFog;

  /// No description provided for @manualFogText.
  ///
  /// In en, this message translates to:
  /// **'You see only what is close to your stars: {rules, select, basic{who owns a star and what it produces} other{who owns a star, what it produces and how many batteries it has}}. You know the garrison only after a battle, it is then shown in brackets. Everything else stays visible as a pale memory.\n\nFleets of others show up as a diamond on the radar if they pass close to one of your stars. Large fleets are noticed from further away. The dotted trail shows where the fleet came from. You do not learn where it is going.'**
  String manualFogText(String rules);

  /// No description provided for @manualUprisings.
  ///
  /// In en, this message translates to:
  /// **'Uprisings'**
  String get manualUprisings;

  /// No description provided for @manualUprisingsText.
  ///
  /// In en, this message translates to:
  /// **'If a player has more than {calm} % of the average strength, their stars may rise. The bigger the lead, the bigger the risk. It is shown at the top and at each star.\n\nThere are {rebels} times as many rebels as the star produces. So a garrison helps, and each battery lowers the risk. With {maxBatteries} batteries a star is safe, home stars and your last star always are.\n\nA star that is lost becomes neutral. After that it is quiet there for {calmRounds} rounds.'**
  String manualUprisingsText(
    int calm,
    int rebels,
    int maxBatteries,
    int calmRounds,
  );

  /// No description provided for @manualPacts.
  ///
  /// In en, this message translates to:
  /// **'Alliances'**
  String get manualPacts;

  /// No description provided for @manualPactsText.
  ///
  /// In en, this message translates to:
  /// **'With three or more players you can offer an alliance to another one with the handshake button. It holds as soon as they accept.\n\nAllies do not attack each other. If their fleets arrive together, they fight as one. The stronger one gets the star, and the remaining ships of the other fly home. Ships you send to a star of your ally are a present.\n\nIf both want it, they also share their sight.\n\nAfter notice, the alliance holds for {notice} more rounds. Whoever gives notice loses the shared sight at once. Only one can win: if only the two are left, the alliance ends by itself.'**
  String manualPactsText(int notice);

  /// No description provided for @manualOpponents.
  ///
  /// In en, this message translates to:
  /// **'Players'**
  String get manualOpponents;

  /// No description provided for @manualOpponentsText.
  ///
  /// In en, this message translates to:
  /// **'Every place but the first can be played by a human or a computer. Several humans pass the device on. Before the game you can give names to everybody.\n\nComputers do not cheat, they only know what you would know in their place. There are {rules, select, basic{three} other{four}} kinds:\n• Balanced\n• Rusher: attacks early{rules, select, basic{ and rarely upgrades} other{, rarely upgrades and forms no alliances}}.{rules, select, basic{} other{\n• Fortress: builds many batteries at its border.}}\n• Economy: upgrades first. The easiest one in a game for two.'**
  String manualOpponentsText(String rules);

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @attackers.
  ///
  /// In en, this message translates to:
  /// **'Attackers'**
  String get attackers;

  /// No description provided for @defenders.
  ///
  /// In en, this message translates to:
  /// **'Defenders'**
  String get defenders;

  /// No description provided for @sent.
  ///
  /// In en, this message translates to:
  /// **'Strength'**
  String get sent;

  /// No description provided for @lostToBatteries.
  ///
  /// In en, this message translates to:
  /// **'Lost to batteries'**
  String get lostToBatteries;

  /// No description provided for @lostInBattle.
  ///
  /// In en, this message translates to:
  /// **'Lost in battle'**
  String get lostInBattle;

  /// No description provided for @leftOver.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get leftOver;

  /// No description provided for @morale.
  ///
  /// In en, this message translates to:
  /// **'Strength of fighters'**
  String get morale;

  /// No description provided for @percent.
  ///
  /// In en, this message translates to:
  /// **'{n} %'**
  String percent(int n);

  /// No description provided for @batteriesDestroyed.
  ///
  /// In en, this message translates to:
  /// **'Batteries destroyed'**
  String get batteriesDestroyed;

  /// No description provided for @createOnline.
  ///
  /// In en, this message translates to:
  /// **'Create an online game'**
  String get createOnline;

  /// No description provided for @joinOnline.
  ///
  /// In en, this message translates to:
  /// **'Join with a code'**
  String get joinOnline;

  /// No description provided for @openGames.
  ///
  /// In en, this message translates to:
  /// **'Open games'**
  String get openGames;

  /// No description provided for @openGamesHint.
  ///
  /// In en, this message translates to:
  /// **'Join without an invitation'**
  String get openGamesHint;

  /// No description provided for @openGamesNone.
  ///
  /// In en, this message translates to:
  /// **'No game is waiting for players at the moment.'**
  String get openGamesNone;

  /// No description provided for @serverInvalid.
  ///
  /// In en, this message translates to:
  /// **'Please enter the address of a server.'**
  String get serverInvalid;

  /// No description provided for @serverPassword.
  ///
  /// In en, this message translates to:
  /// **'Password of the server'**
  String get serverPassword;

  /// No description provided for @seatOpen.
  ///
  /// In en, this message translates to:
  /// **'Player'**
  String get seatOpen;

  /// No description provided for @seatFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get seatFree;

  /// No description provided for @seatFreeForAll.
  ///
  /// In en, this message translates to:
  /// **'Free for everybody'**
  String get seatFreeForAll;

  /// No description provided for @seatFreeInvited.
  ///
  /// In en, this message translates to:
  /// **'Free for invited players'**
  String get seatFreeInvited;

  /// No description provided for @visibleToAll.
  ///
  /// In en, this message translates to:
  /// **'Visible to everybody'**
  String get visibleToAll;

  /// No description provided for @visibleToAllHint.
  ///
  /// In en, this message translates to:
  /// **'Anybody on this server can join. Nobody sees names or the code.'**
  String get visibleToAllHint;

  /// No description provided for @timeForRound.
  ///
  /// In en, this message translates to:
  /// **'Time per round'**
  String get timeForRound;

  /// No description provided for @limitNone.
  ///
  /// In en, this message translates to:
  /// **'No limit'**
  String get limitNone;

  /// No description provided for @limitDays.
  ///
  /// In en, this message translates to:
  /// **'{n} days'**
  String limitDays(int n);

  /// No description provided for @limitHours.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 hour} other{{n} hours}}'**
  String limitHours(int n);

  /// No description provided for @limitMinutes.
  ///
  /// In en, this message translates to:
  /// **'{n} minutes'**
  String limitMinutes(int n);

  /// No description provided for @limitHint.
  ///
  /// In en, this message translates to:
  /// **'Once all have finished, the game goes on at once. If the time runs out before, what has been planned so far counts. The computer plays for those who miss the limit three times in a row, until they return.'**
  String get limitHint;

  /// No description provided for @visibleNeedsLimit.
  ///
  /// In en, this message translates to:
  /// **'A limit is advisable with strangers.'**
  String get visibleNeedsLimit;

  /// No description provided for @createGame.
  ///
  /// In en, this message translates to:
  /// **'Create game'**
  String get createGame;

  /// No description provided for @join.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get join;

  /// No description provided for @codeOrLink.
  ///
  /// In en, this message translates to:
  /// **'Code or link'**
  String get codeOrLink;

  /// No description provided for @codeInvalid.
  ///
  /// In en, this message translates to:
  /// **'This is neither a code nor a link to a game.'**
  String get codeInvalid;

  /// No description provided for @waitingForPlayers.
  ///
  /// In en, this message translates to:
  /// **'Waiting for players'**
  String get waitingForPlayers;

  /// No description provided for @gameCode.
  ///
  /// In en, this message translates to:
  /// **'Code for joining'**
  String get gameCode;

  /// No description provided for @inviteText.
  ///
  /// In en, this message translates to:
  /// **'Play Weltraumschlacht with me: {link}'**
  String inviteText(String link);

  /// No description provided for @scanPrompt.
  ///
  /// In en, this message translates to:
  /// **'Scan the QR code of the game'**
  String get scanPrompt;

  /// No description provided for @scanInvalid.
  ///
  /// In en, this message translates to:
  /// **'This QR code does not belong to a game.'**
  String get scanInvalid;

  /// No description provided for @inviteHint.
  ///
  /// In en, this message translates to:
  /// **'Send the code or the link to the other players. They need the same server. The game starts by itself once everybody is there.'**
  String get inviteHint;

  /// No description provided for @listedHint.
  ///
  /// In en, this message translates to:
  /// **'The game is also in the list of open games.'**
  String get listedHint;

  /// No description provided for @startNow.
  ///
  /// In en, this message translates to:
  /// **'Start now'**
  String get startNow;

  /// No description provided for @startNowHint.
  ///
  /// In en, this message translates to:
  /// **'The computer takes the free places.'**
  String get startNowHint;

  /// No description provided for @leaveGame.
  ///
  /// In en, this message translates to:
  /// **'Leave game'**
  String get leaveGame;

  /// No description provided for @leaveQuestion.
  ///
  /// In en, this message translates to:
  /// **'Leave the game? Your place becomes free again.'**
  String get leaveQuestion;

  /// No description provided for @leaveCreatorQuestion.
  ///
  /// In en, this message translates to:
  /// **'Leave the game? It will be deleted for everybody.'**
  String get leaveCreatorQuestion;

  /// No description provided for @connecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting …'**
  String get connecting;

  /// No description provided for @unreachable.
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached.'**
  String get unreachable;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @reconnect.
  ///
  /// In en, this message translates to:
  /// **'Continue here'**
  String get reconnect;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @srvVersion.
  ///
  /// In en, this message translates to:
  /// **'App and server do not fit together. Please update both.'**
  String get srvVersion;

  /// No description provided for @srvPassword.
  ///
  /// In en, this message translates to:
  /// **'The password is wrong.'**
  String get srvPassword;

  /// No description provided for @srvUnknownCode.
  ///
  /// In en, this message translates to:
  /// **'No waiting game has this code.'**
  String get srvUnknownCode;

  /// No description provided for @srvUnknownTicket.
  ///
  /// In en, this message translates to:
  /// **'This access is no longer valid, or the game has been deleted.'**
  String get srvUnknownTicket;

  /// No description provided for @srvTooLate.
  ///
  /// In en, this message translates to:
  /// **'Too late: the game has started already or is full.'**
  String get srvTooLate;

  /// No description provided for @srvFull.
  ///
  /// In en, this message translates to:
  /// **'The server is full.'**
  String get srvFull;

  /// No description provided for @srvTooMany.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please try again later.'**
  String get srvTooMany;

  /// No description provided for @srvReplaced.
  ///
  /// In en, this message translates to:
  /// **'The game is open on another device.'**
  String get srvReplaced;

  /// No description provided for @srvOther.
  ///
  /// In en, this message translates to:
  /// **'The server refused the request.'**
  String get srvOther;

  /// No description provided for @statusLobby.
  ///
  /// In en, this message translates to:
  /// **'Waiting for players'**
  String get statusLobby;

  /// No description provided for @statusYourTurn.
  ///
  /// In en, this message translates to:
  /// **'Your turn'**
  String get statusYourTurn;

  /// No description provided for @statusWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the others'**
  String get statusWaiting;

  /// No description provided for @leftDays.
  ///
  /// In en, this message translates to:
  /// **'{n} days left'**
  String leftDays(int n);

  /// No description provided for @leftHours.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 hour left} other{{n} hours left}}'**
  String leftHours(int n);

  /// No description provided for @leftMinutes.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 minute left} other{{n} minutes left}}'**
  String leftMinutes(int n);

  /// No description provided for @leftSeconds.
  ///
  /// In en, this message translates to:
  /// **'{n} s left'**
  String leftSeconds(int n);

  /// No description provided for @waitingFor.
  ///
  /// In en, this message translates to:
  /// **'Waiting for {names}'**
  String waitingFor(String names);

  /// No description provided for @othersReady.
  ///
  /// In en, this message translates to:
  /// **'Finished: {names}'**
  String othersReady(String names);

  /// No description provided for @noConnection.
  ///
  /// In en, this message translates to:
  /// **'No connection, trying again'**
  String get noConnection;

  /// No description provided for @computerForYou.
  ///
  /// In en, this message translates to:
  /// **'The computer plays for you'**
  String get computerForYou;

  /// No description provided for @takeOver.
  ///
  /// In en, this message translates to:
  /// **'Play again yourself'**
  String get takeOver;

  /// No description provided for @reopen.
  ///
  /// In en, this message translates to:
  /// **'Change it after all'**
  String get reopen;

  /// No description provided for @handOver.
  ///
  /// In en, this message translates to:
  /// **'Leave it to the computer'**
  String get handOver;

  /// No description provided for @handOverQuestion.
  ///
  /// In en, this message translates to:
  /// **'The computer plays for you until you return. The others no longer have to wait for you.'**
  String get handOverQuestion;

  /// No description provided for @otherDevice.
  ///
  /// In en, this message translates to:
  /// **'Play on another device'**
  String get otherDevice;

  /// No description provided for @newTicket.
  ///
  /// In en, this message translates to:
  /// **'New access'**
  String get newTicket;

  /// No description provided for @newTicketQuestion.
  ///
  /// In en, this message translates to:
  /// **'Create a new link for {name}? The old one will no longer work. All players will be told.'**
  String newTicketQuestion(String name);

  /// No description provided for @seatConnected.
  ///
  /// In en, this message translates to:
  /// **'connected'**
  String get seatConnected;

  /// No description provided for @seatOffline.
  ///
  /// In en, this message translates to:
  /// **'not connected'**
  String get seatOffline;

  /// No description provided for @seatReady.
  ///
  /// In en, this message translates to:
  /// **'finished'**
  String get seatReady;

  /// No description provided for @seatPlanning.
  ///
  /// In en, this message translates to:
  /// **'still planning'**
  String get seatPlanning;

  /// No description provided for @seatAway.
  ///
  /// In en, this message translates to:
  /// **'replaced by the computer'**
  String get seatAway;

  /// No description provided for @missedN.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{missed 1 limit} other{missed {n} limits}}'**
  String missedN(int n);

  /// No description provided for @noticeNewTicket.
  ///
  /// In en, this message translates to:
  /// **'{name} was given a new access.'**
  String noticeNewTicket(String name);

  /// No description provided for @noticeMissed.
  ///
  /// In en, this message translates to:
  /// **'{name} did not finish in time.'**
  String noticeMissed(String name);

  /// No description provided for @noticeMissedYou.
  ///
  /// In en, this message translates to:
  /// **'You did not finish in time.'**
  String get noticeMissedYou;

  /// No description provided for @noticeAway.
  ///
  /// In en, this message translates to:
  /// **'The computer now plays for {name}.'**
  String noticeAway(String name);

  /// No description provided for @noticeReturned.
  ///
  /// In en, this message translates to:
  /// **'{name} is playing again.'**
  String noticeReturned(String name);

  /// No description provided for @noticeReturnedYou.
  ///
  /// In en, this message translates to:
  /// **'You are playing again.'**
  String get noticeReturnedYou;

  /// No description provided for @manualOnline.
  ///
  /// In en, this message translates to:
  /// **'Playing online'**
  String get manualOnline;

  /// No description provided for @manualOnlineText.
  ///
  /// In en, this message translates to:
  /// **'One player creates the game and sends the code or the link to the others. Nobody needs an account: the access to your place is kept on your device.\n\nAll plan at the same time. With \"End round\" you have finished. While others are still planning, you can open your plan again and change it. Once all have finished, the round is played at once. If the time runs out before, your plan counts as it is.\n\nThe computer plays for those who miss the limit {missed} times in a row, until they return. You can also take a break: tap the line below the title bar. It also shows who is still planning, and lets you continue on another device.'**
  String manualOnlineText(int missed);

  /// No description provided for @humansN.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 human} other{{n} humans}}'**
  String humansN(int n);

  /// No description provided for @freeN.
  ///
  /// In en, this message translates to:
  /// **'{n} free'**
  String freeN(int n);

  /// No description provided for @invitedN.
  ///
  /// In en, this message translates to:
  /// **'{n} for invited players'**
  String invitedN(int n);

  /// No description provided for @computersN.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 computer} other{{n} computers}}'**
  String computersN(int n);

  /// No description provided for @computer.
  ///
  /// In en, this message translates to:
  /// **'Computer'**
  String get computer;

  /// No description provided for @legalese.
  ///
  /// In en, this message translates to:
  /// **'© 2026 Christoph Bayer\nFree software under the GNU GPL, version 3, without any warranty.\nSource code: {url}'**
  String legalese(String url);

  /// No description provided for @overviewHint.
  ///
  /// In en, this message translates to:
  /// **'Shows the whole map in the corner as soon as it does not fit on the screen. Tap it to go there.'**
  String get overviewHint;

  /// No description provided for @settingsMap.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get settingsMap;

  /// No description provided for @settingsApp.
  ///
  /// In en, this message translates to:
  /// **'About the app'**
  String get settingsApp;

  /// No description provided for @licensesHint.
  ///
  /// In en, this message translates to:
  /// **'Free software that is part of this app'**
  String get licensesHint;

  /// No description provided for @createOnlineHint.
  ///
  /// In en, this message translates to:
  /// **'You get a code, a link and a QR code to invite others.'**
  String get createOnlineHint;

  /// No description provided for @joinOnlineHint.
  ///
  /// In en, this message translates to:
  /// **'With the code or link you were given'**
  String get joinOnlineHint;

  /// No description provided for @training.
  ///
  /// In en, this message translates to:
  /// **'Training'**
  String get training;

  /// No description provided for @trainingBasicAbout.
  ///
  /// In en, this message translates to:
  /// **'Only fighters and few rules. Here you learn all you need for a first game.'**
  String get trainingBasicAbout;

  /// No description provided for @trainingStandardAbout.
  ///
  /// In en, this message translates to:
  /// **'Now there are batteries, bombers, long journeys, uprisings and pacts too. It is best to play the exercises above first.'**
  String get trainingStandardAbout;

  /// No description provided for @trainingIntro.
  ///
  /// In en, this message translates to:
  /// **'Short tasks that show you the game. Hints appear when they help. There is no time limit, and you can play every exercise as often as you like and in any order.'**
  String get trainingIntro;

  /// No description provided for @exerciseWon.
  ///
  /// In en, this message translates to:
  /// **'Exercise done'**
  String get exerciseWon;

  /// No description provided for @exerciseLost.
  ///
  /// In en, this message translates to:
  /// **'Not done yet'**
  String get exerciseLost;

  /// No description provided for @exerciseLostHint.
  ///
  /// In en, this message translates to:
  /// **'Your last star has fallen. Just try again.'**
  String get exerciseLostHint;

  /// No description provided for @exerciseAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get exerciseAgain;

  /// No description provided for @exerciseNext.
  ///
  /// In en, this message translates to:
  /// **'Next exercise'**
  String get exerciseNext;

  /// No description provided for @toTraining.
  ///
  /// In en, this message translates to:
  /// **'To the training'**
  String get toTraining;

  /// No description provided for @goalRate.
  ///
  /// In en, this message translates to:
  /// **'Goal: production {n} of {goal}'**
  String goalRate(int n, int goal);

  /// No description provided for @goalHidden.
  ///
  /// In en, this message translates to:
  /// **'Goal: find the home star of the enemy'**
  String get goalHidden;

  /// No description provided for @goalStars.
  ///
  /// In en, this message translates to:
  /// **'Goal: {goal, plural, =1{take the marked star} other{{n} of {goal} stars}}'**
  String goalStars(int n, int goal);

  /// No description provided for @goalDefeat.
  ///
  /// In en, this message translates to:
  /// **'Goal: defeat the enemy'**
  String get goalDefeat;

  /// No description provided for @exFirstFleet.
  ///
  /// In en, this message translates to:
  /// **'First fleet'**
  String get exFirstFleet;

  /// No description provided for @exFirstFleetAbout.
  ///
  /// In en, this message translates to:
  /// **'Send ships and take free stars'**
  String get exFirstFleetAbout;

  /// No description provided for @exFirstFleetStory.
  ///
  /// In en, this message translates to:
  /// **'Your home star Alpha has built its first ships. The stars around it belong to nobody yet. Only a few defenders keep watch there, and each star you win will build for you.\n\nSend out your first fleet.'**
  String get exFirstFleetStory;

  /// No description provided for @exFirstFleetTask.
  ///
  /// In en, this message translates to:
  /// **'Take the two marked stars, Vega and Rigel.'**
  String get exFirstFleetTask;

  /// No description provided for @exFirstFleetDone.
  ///
  /// In en, this message translates to:
  /// **'You can now send fleets and take stars. That is the core of the game.'**
  String get exFirstFleetDone;

  /// No description provided for @exGrowth.
  ///
  /// In en, this message translates to:
  /// **'Ships or growth'**
  String get exGrowth;

  /// No description provided for @exGrowthAbout.
  ///
  /// In en, this message translates to:
  /// **'Build fighters or raise the production'**
  String get exGrowthAbout;

  /// No description provided for @exGrowthStory.
  ///
  /// In en, this message translates to:
  /// **'On Alpha they argue: should the shipyard go on building fighters or make itself larger? It cannot do both at once. Those who only upgrade have no ships. Those who only build ships stay small.\n\nNobody threatens you here. Find the right balance.'**
  String get exGrowthStory;

  /// No description provided for @exGrowthTask.
  ///
  /// In en, this message translates to:
  /// **'Reach a production of {goal} on all your stars together.'**
  String exGrowthTask(int goal);

  /// No description provided for @exGrowthDone.
  ///
  /// In en, this message translates to:
  /// **'Upgrades pay off early and where it is quiet. You still need ships.'**
  String get exGrowthDone;

  /// No description provided for @exSupply.
  ///
  /// In en, this message translates to:
  /// **'Supply'**
  String get exSupply;

  /// No description provided for @exSupplyAbout.
  ///
  /// In en, this message translates to:
  /// **'Send ships to the front by themselves'**
  String get exSupplyAbout;

  /// No description provided for @exSupplyStory.
  ///
  /// In en, this message translates to:
  /// **'Four stars are yours already, but Nova is heavily guarded: 60 fighters stand there. None of your stars can do it alone.\n\nAltair is closest to Nova. Let all new ships fly there by themselves instead of giving new orders each round.'**
  String get exSupplyStory;

  /// No description provided for @exSupplyTask.
  ///
  /// In en, this message translates to:
  /// **'Take the strongly held star Nova. Gather enough ships on Altair first.'**
  String get exSupplyTask;

  /// No description provided for @exSupplyDone.
  ///
  /// In en, this message translates to:
  /// **'With \"Every round\", quiet stars supply the front without you having to think of it.'**
  String get exSupplyDone;

  /// No description provided for @exFirstEnemy.
  ///
  /// In en, this message translates to:
  /// **'First enemy'**
  String get exFirstEnemy;

  /// No description provided for @exFirstEnemyAbout.
  ///
  /// In en, this message translates to:
  /// **'Win against a weak computer'**
  String get exFirstEnemyAbout;

  /// No description provided for @exFirstEnemyStory.
  ///
  /// In en, this message translates to:
  /// **'So far the stars have only kept still. Now somebody else builds ships: Red, over there on Beta. Red has only one star, but is already looking for more.\n\nYou begin stronger. Use that while it lasts.'**
  String get exFirstEnemyStory;

  /// No description provided for @exFirstEnemyTask.
  ///
  /// In en, this message translates to:
  /// **'Defeat the red enemy. They begin weaker than you, but build ships as well.'**
  String get exFirstEnemyTask;

  /// No description provided for @exFirstEnemyDone.
  ///
  /// In en, this message translates to:
  /// **'Your first victory over an enemy. A real game works the same way, but there all begin equally strong.'**
  String get exFirstEnemyDone;

  /// No description provided for @exInFog.
  ///
  /// In en, this message translates to:
  /// **'In the fog'**
  String get exInFog;

  /// No description provided for @exInFogAbout.
  ///
  /// In en, this message translates to:
  /// **'Understand fog and radar'**
  String get exInFogAbout;

  /// No description provided for @exInFogStory.
  ///
  /// In en, this message translates to:
  /// **'Thick fog lies over this part of the galaxy. Your stars see only what is around them, and the radar reports foreign fleets, but not where they are going.\n\nSomewhere out there is the home of Red. Feel your way forward star by star.'**
  String get exInFogStory;

  /// No description provided for @exInFogTask.
  ///
  /// In en, this message translates to:
  /// **'The home star of the enemy is somewhere in the fog. Find and take it.'**
  String get exInFogTask;

  /// No description provided for @exInFogDone.
  ///
  /// In en, this message translates to:
  /// **'You manage without seeing everything. Now you are ready for a real game.'**
  String get exInFogDone;

  /// No description provided for @lessonFailed.
  ///
  /// In en, this message translates to:
  /// **'The attack has failed, that happens. Defenders shoot more often. Send more ships at once next time.'**
  String get lessonFailed;

  /// No description provided for @lessonAttacked.
  ///
  /// In en, this message translates to:
  /// **'A foreign fleet is flying to one of your stars. Keep enough ships there or send help, which fights at once.'**
  String get lessonAttacked;

  /// No description provided for @lessonRadar.
  ///
  /// In en, this message translates to:
  /// **'The diamond is a foreign fleet on your radar. You see where it came from, but not where it is going.'**
  String get lessonRadar;

  /// No description provided for @lessonSelect.
  ///
  /// In en, this message translates to:
  /// **'The blue star is yours. {mouse, select, true{Click it.} other{Tap it.}} The number beside it shows how many ships are there.'**
  String lessonSelect(String mouse);

  /// No description provided for @lessonAim.
  ///
  /// In en, this message translates to:
  /// **'Grey stars belong to nobody. {mouse, select, true{Right-click} other{Now tap}} a marked star to choose it as the target.'**
  String lessonAim(String mouse);

  /// No description provided for @lessonSend.
  ///
  /// In en, this message translates to:
  /// **'Here you see how long the flight takes and how good your chance is. Choose the number of ships and then \"Send\".'**
  String get lessonSend;

  /// No description provided for @lessonEndRound.
  ///
  /// In en, this message translates to:
  /// **'The order is given, and you can still take it back. \"End round\" makes everything happen.'**
  String get lessonEndRound;

  /// No description provided for @lessonFlying.
  ///
  /// In en, this message translates to:
  /// **'Your fleet is on its way and cannot turn back. End rounds until it arrives. At home, new fighters join every round.'**
  String get lessonFlying;

  /// No description provided for @lessonTaken.
  ///
  /// In en, this message translates to:
  /// **'The star is yours now and builds fighters itself. You can send fleets from there, too.'**
  String get lessonTaken;

  /// No description provided for @lessonUpgrade.
  ///
  /// In en, this message translates to:
  /// **'Select your star and then \"Upgrade\". It then builds no fighters, but raises its production.'**
  String get lessonUpgrade;

  /// No description provided for @lessonCost.
  ///
  /// In en, this message translates to:
  /// **'An upgrade takes as many rounds as the production. From a production of {until} on, the star builds fighters again afterwards, so choose \"Upgrade\" once more.'**
  String lessonCost(int until);

  /// No description provided for @lessonExpand.
  ///
  /// In en, this message translates to:
  /// **'Stars you take count as well. With a few fighters you grow faster than by upgrades alone.'**
  String get lessonExpand;

  /// No description provided for @lessonTransfer.
  ///
  /// In en, this message translates to:
  /// **'Select Vega, then Altair as the target, and there \"Every round\". From now on all new fighters fly there by themselves.'**
  String get lessonTransfer;

  /// No description provided for @lessonGather.
  ///
  /// In en, this message translates to:
  /// **'Set this up on Alpha and Rigel as well. Wait on Altair until the chance against Nova is good, then attack with all at once.'**
  String get lessonGather;

  /// No description provided for @lessonEnemy.
  ///
  /// In en, this message translates to:
  /// **'Defenders have {n} % of the firepower of attackers. So attack only with clearly more ships, and mind the chance.'**
  String lessonEnemy(int n);

  /// No description provided for @lessonTogether.
  ///
  /// In en, this message translates to:
  /// **'Fleets that arrive in the same round fight together. Gather your ships on a star close to the enemy before you attack.'**
  String get lessonTogether;

  /// No description provided for @lessonFog.
  ///
  /// In en, this message translates to:
  /// **'You only see what lies in the light area around your stars. You do not know the garrison of other stars, only their production.'**
  String get lessonFog;

  /// No description provided for @lessonSight.
  ///
  /// In en, this message translates to:
  /// **'Every new star widens your sight. So you get closer to the enemy star by star.'**
  String get lessonSight;

  /// No description provided for @lessonFound.
  ///
  /// In en, this message translates to:
  /// **'Red is the enemy. You only know how many ships are there after a battle. Better send too many than too few.'**
  String get lessonFound;

  /// No description provided for @awardsGames.
  ///
  /// In en, this message translates to:
  /// **'Games'**
  String get awardsGames;

  /// No description provided for @awardsStandard.
  ///
  /// In en, this message translates to:
  /// **'Only with the standard rules'**
  String get awardsStandard;

  /// No description provided for @awardsNote.
  ///
  /// In en, this message translates to:
  /// **'Finished games count in which you are the only human at this device, online as well. Exercises and missions count only for their own awards.'**
  String get awardsNote;

  /// No description provided for @mdFirstStar.
  ///
  /// In en, this message translates to:
  /// **'First star'**
  String get mdFirstStar;

  /// No description provided for @mdFirstStarHint.
  ///
  /// In en, this message translates to:
  /// **'Took a star'**
  String get mdFirstStarHint;

  /// No description provided for @mdFirstWin.
  ///
  /// In en, this message translates to:
  /// **'First victory'**
  String get mdFirstWin;

  /// No description provided for @mdFirstWinHint.
  ///
  /// In en, this message translates to:
  /// **'Won a game'**
  String get mdFirstWinHint;

  /// No description provided for @mdTenWins.
  ///
  /// In en, this message translates to:
  /// **'Ten victories'**
  String get mdTenWins;

  /// No description provided for @mdTenWinsHint.
  ///
  /// In en, this message translates to:
  /// **'Won {n} games'**
  String mdTenWinsHint(int n);

  /// No description provided for @mdHundredStars.
  ///
  /// In en, this message translates to:
  /// **'Star collector'**
  String get mdHundredStars;

  /// No description provided for @mdHundredStarsHint.
  ///
  /// In en, this message translates to:
  /// **'Took {n} stars altogether'**
  String mdHundredStarsHint(int n);

  /// No description provided for @mdQuickWin.
  ///
  /// In en, this message translates to:
  /// **'Lightning victory'**
  String get mdQuickWin;

  /// No description provided for @mdQuickWinHint.
  ///
  /// In en, this message translates to:
  /// **'Won in round {n} at the latest'**
  String mdQuickWinHint(int n);

  /// No description provided for @mdUnbeaten.
  ///
  /// In en, this message translates to:
  /// **'Unbeaten'**
  String get mdUnbeaten;

  /// No description provided for @mdUnbeatenHint.
  ///
  /// In en, this message translates to:
  /// **'Won without losing a star'**
  String get mdUnbeatenHint;

  /// No description provided for @mdThreeRivals.
  ///
  /// In en, this message translates to:
  /// **'One against three'**
  String get mdThreeRivals;

  /// No description provided for @mdThreeRivalsHint.
  ///
  /// In en, this message translates to:
  /// **'Won against three rivals'**
  String get mdThreeRivalsHint;

  /// No description provided for @mdLargeGalaxy.
  ///
  /// In en, this message translates to:
  /// **'Large galaxy'**
  String get mdLargeGalaxy;

  /// No description provided for @mdLargeGalaxyHint.
  ///
  /// In en, this message translates to:
  /// **'Won in a large galaxy'**
  String get mdLargeGalaxyHint;

  /// No description provided for @mdAllRules.
  ///
  /// In en, this message translates to:
  /// **'Knows all rules'**
  String get mdAllRules;

  /// No description provided for @mdAllRulesHint.
  ///
  /// In en, this message translates to:
  /// **'Won with the basic and the standard rules'**
  String get mdAllRulesHint;

  /// No description provided for @mdAllCharacters.
  ///
  /// In en, this message translates to:
  /// **'Good judge of character'**
  String get mdAllCharacters;

  /// No description provided for @mdAllCharactersHint.
  ///
  /// In en, this message translates to:
  /// **'Won against all four kinds of computers'**
  String get mdAllCharactersHint;

  /// No description provided for @mdHumanWin.
  ///
  /// In en, this message translates to:
  /// **'Human to human'**
  String get mdHumanWin;

  /// No description provided for @mdHumanWinHint.
  ///
  /// In en, this message translates to:
  /// **'Won online against a human'**
  String get mdHumanWinHint;

  /// No description provided for @mdFortress.
  ///
  /// In en, this message translates to:
  /// **'Fortress breaker'**
  String get mdFortress;

  /// No description provided for @mdFortressHint.
  ///
  /// In en, this message translates to:
  /// **'Took a star with {n} batteries'**
  String mdFortressHint(int n);

  /// No description provided for @mdCalm.
  ///
  /// In en, this message translates to:
  /// **'Kept calm'**
  String get mdCalm;

  /// No description provided for @mdCalmHint.
  ///
  /// In en, this message translates to:
  /// **'Put down an uprising'**
  String get mdCalmHint;

  /// No description provided for @mdPartners.
  ///
  /// In en, this message translates to:
  /// **'Strong partners'**
  String get mdPartners;

  /// No description provided for @mdPartnersHint.
  ///
  /// In en, this message translates to:
  /// **'Took a star together with your ally'**
  String get mdPartnersHint;

  /// No description provided for @mdBasicTraining.
  ///
  /// In en, this message translates to:
  /// **'Basic training'**
  String get mdBasicTraining;

  /// No description provided for @mdBasicTrainingHint.
  ///
  /// In en, this message translates to:
  /// **'Completed all five basic exercises'**
  String get mdBasicTrainingHint;

  /// No description provided for @exerciseLostPartner.
  ///
  /// In en, this message translates to:
  /// **'Only two are left, so the pact is over. Begin again and join an attack earlier.'**
  String get exerciseLostPartner;

  /// No description provided for @goalTogether.
  ///
  /// In en, this message translates to:
  /// **'Goal: take a star together with green'**
  String get goalTogether;

  /// No description provided for @exFortress.
  ///
  /// In en, this message translates to:
  /// **'Fortress'**
  String get exFortress;

  /// No description provided for @exFortressAbout.
  ///
  /// In en, this message translates to:
  /// **'Bombers against batteries'**
  String get exFortressAbout;

  /// No description provided for @exFortressStory.
  ///
  /// In en, this message translates to:
  /// **'Nova is a fortress. Five batteries surround the star and fire at all that comes near, even before the battle begins. Fighters alone hardly get through.\n\nYour shipyards can build bombers now. They are slow, but made for just this.'**
  String get exFortressStory;

  /// No description provided for @exFortressTask.
  ///
  /// In en, this message translates to:
  /// **'Take the fortress Nova. It has 5 batteries, the yellow dots at its edge.'**
  String get exFortressTask;

  /// No description provided for @exFortressDone.
  ///
  /// In en, this message translates to:
  /// **'Bombers clear the batteries, fighters do the rest. Use batteries yourself to protect important stars.'**
  String get exFortressDone;

  /// No description provided for @exLongRoad.
  ///
  /// In en, this message translates to:
  /// **'Long ways'**
  String get exLongRoad;

  /// No description provided for @exLongRoadAbout.
  ///
  /// In en, this message translates to:
  /// **'Tired fighters and stopovers'**
  String get exLongRoadAbout;

  /// No description provided for @exLongRoadStory.
  ///
  /// In en, this message translates to:
  /// **'Nova lies at the other end of the map. Those who fly there without a stop arrive tired and fight badly.\n\nTwo small stars lie on the way. They build next to nothing, but your fighters can rest there.'**
  String get exLongRoadStory;

  /// No description provided for @exLongRoadTask.
  ///
  /// In en, this message translates to:
  /// **'Take the distant star Nova. Vega and Rigel lie on the way.'**
  String get exLongRoadTask;

  /// No description provided for @exLongRoadDone.
  ///
  /// In en, this message translates to:
  /// **'Whoever stops on the way arrives rested. So gather your ships close to the target.'**
  String get exLongRoadDone;

  /// No description provided for @exUnrest.
  ///
  /// In en, this message translates to:
  /// **'Unrest'**
  String get exUnrest;

  /// No description provided for @exUnrestAbout.
  ///
  /// In en, this message translates to:
  /// **'Prevent and put down uprisings'**
  String get exUnrestAbout;

  /// No description provided for @exUnrestStory.
  ///
  /// In en, this message translates to:
  /// **'Almost everything here is yours, and Red is far away and weak. But those who are this strong have other worries: there is unrest on your own stars.\n\nIf you send all ships away, an uprising may break out behind you. Conquer Nova without losing what you have at home.'**
  String get exUnrestStory;

  /// No description provided for @exUnrestTask.
  ///
  /// In en, this message translates to:
  /// **'Take Nova and hold your five stars meanwhile. You can take lost stars back.'**
  String get exUnrestTask;

  /// No description provided for @exUnrestDone.
  ///
  /// In en, this message translates to:
  /// **'The further ahead you are, the more unrest there is. Garrisons and batteries keep your stars together.'**
  String get exUnrestDone;

  /// No description provided for @exPartners.
  ///
  /// In en, this message translates to:
  /// **'Stronger together'**
  String get exPartners;

  /// No description provided for @exPartnersAbout.
  ///
  /// In en, this message translates to:
  /// **'Make a pact and attack together'**
  String get exPartnersAbout;

  /// No description provided for @exPartnersStory.
  ///
  /// In en, this message translates to:
  /// **'Red is stronger than you and stronger than Green. Alone it will be hard for both of you.\n\nGreen will listen to you, Red will not. Offer Green a pact, and attack a star so that your fleets arrive in the same round.'**
  String get exPartnersStory;

  /// No description provided for @exPartnersTask.
  ///
  /// In en, this message translates to:
  /// **'Form a pact with green and take a star together.'**
  String get exPartnersTask;

  /// No description provided for @exPartnersDone.
  ///
  /// In en, this message translates to:
  /// **'Together you manage what is too hard alone. But remember: in the end only one can win.'**
  String get exPartnersDone;

  /// No description provided for @lessonRising.
  ///
  /// In en, this message translates to:
  /// **'An uprising! With a large enough garrison it is soon over. You can take a lost star back, and then it stays calm for a long time.'**
  String get lessonRising;

  /// No description provided for @lessonBatteries.
  ///
  /// In en, this message translates to:
  /// **'Before the battle, every battery shoots down up to {n} fighters of each fleet. With fighters alone it gets expensive.'**
  String lessonBatteries(int n);

  /// No description provided for @lessonBombers.
  ///
  /// In en, this message translates to:
  /// **'Every {n} bombers destroy one battery before it shoots. Select one of your stars and then \"Bombers\".'**
  String lessonBombers(int n);

  /// No description provided for @lessonMixed.
  ///
  /// In en, this message translates to:
  /// **'The first bombers are ready. Send them together with many fighters. The fleet then flies as slowly as the bombers, but arrives together.'**
  String get lessonMixed;

  /// No description provided for @lessonTired.
  ///
  /// In en, this message translates to:
  /// **'Nova is far away. From round {from} of a flight on, fighters lose {n} % of their strength per round, down to {min} % at most.'**
  String lessonTired(int from, int n, int min);

  /// No description provided for @lessonStopover.
  ///
  /// In en, this message translates to:
  /// **'Take Vega first and then Rigel. From there the way to Nova is short.'**
  String get lessonStopover;

  /// No description provided for @lessonRested.
  ///
  /// In en, this message translates to:
  /// **'On a star of your own, fighters recover at once. With \"Every round\" you gather them further ahead, star by star.'**
  String get lessonRested;

  /// No description provided for @lessonDanger.
  ///
  /// In en, this message translates to:
  /// **'You are much stronger than red. Then your stars may rise against you. Each star shows how great the danger is.'**
  String get lessonDanger;

  /// No description provided for @lessonBattery.
  ///
  /// In en, this message translates to:
  /// **'Every battery lowers the danger, and with {n} batteries a star is safe. Select a star and then \"Battery\".'**
  String lessonBattery(int n);

  /// No description provided for @lessonGarrison.
  ///
  /// In en, this message translates to:
  /// **'{n} times as many fighters rise as the star produces. Leave more than that behind when you attack Nova. Your home star always stays calm.'**
  String lessonGarrison(int n);

  /// No description provided for @lessonOffer.
  ///
  /// In en, this message translates to:
  /// **'Red is stronger than you and stronger than green. Choose the handshake at the top and offer green, computer 2, a pact with shared sight.'**
  String get lessonOffer;

  /// No description provided for @lessonOffered.
  ///
  /// In en, this message translates to:
  /// **'Your offer goes out at the end of the round. Hold your stars until green answers.'**
  String get lessonOffered;

  /// No description provided for @lessonAllied.
  ///
  /// In en, this message translates to:
  /// **'You are allied and do not attack each other. Gather ships on Vega, from where you reach Altair and Nova in one round.'**
  String get lessonAllied;

  /// No description provided for @lessonJoint.
  ///
  /// In en, this message translates to:
  /// **'Watch the green fleets. When one flies to a star neither of you has, send yours so that it arrives in the same round.'**
  String get lessonJoint;

  /// No description provided for @mdAllTraining.
  ///
  /// In en, this message translates to:
  /// **'Fully trained'**
  String get mdAllTraining;

  /// No description provided for @mdAllTrainingHint.
  ///
  /// In en, this message translates to:
  /// **'Completed all {n} exercises'**
  String mdAllTrainingHint(int n);

  /// No description provided for @settingsSound.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get settingsSound;

  /// No description provided for @sound.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get sound;

  /// No description provided for @soundEffects.
  ///
  /// In en, this message translates to:
  /// **'Effects'**
  String get soundEffects;

  /// No description provided for @ambience.
  ///
  /// In en, this message translates to:
  /// **'Surroundings'**
  String get ambience;

  /// No description provided for @ambienceHint.
  ///
  /// In en, this message translates to:
  /// **'Quiet sounds during a game. With a star large in the middle, you hear what it works on.'**
  String get ambienceHint;

  /// No description provided for @volume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get volume;

  /// No description provided for @titleMusic.
  ///
  /// In en, this message translates to:
  /// **'Music on the start page'**
  String get titleMusic;

  /// No description provided for @playAgain.
  ///
  /// In en, this message translates to:
  /// **'Play again'**
  String get playAgain;

  /// No description provided for @result.
  ///
  /// In en, this message translates to:
  /// **'Result'**
  String get result;

  /// No description provided for @productionByRound.
  ///
  /// In en, this message translates to:
  /// **'Production by round'**
  String get productionByRound;

  /// No description provided for @turningPoint.
  ///
  /// In en, this message translates to:
  /// **'Production by round. Producing the most from round {n} on: {name}.'**
  String turningPoint(int n, String name);

  /// No description provided for @statTaken.
  ///
  /// In en, this message translates to:
  /// **'Conquered'**
  String get statTaken;

  /// No description provided for @statLost.
  ///
  /// In en, this message translates to:
  /// **'Lost'**
  String get statLost;

  /// No description provided for @statFortresses.
  ///
  /// In en, this message translates to:
  /// **'Conquered with all batteries'**
  String get statFortresses;

  /// No description provided for @statTogether.
  ///
  /// In en, this message translates to:
  /// **'Conquered together with an ally'**
  String get statTogether;

  /// No description provided for @statCalmed.
  ///
  /// In en, this message translates to:
  /// **'Uprisings put down'**
  String get statCalmed;

  /// No description provided for @statBattles.
  ///
  /// In en, this message translates to:
  /// **'Battles'**
  String get statBattles;

  /// No description provided for @statAttacksWon.
  ///
  /// In en, this message translates to:
  /// **'Attacks won'**
  String get statAttacksWon;

  /// No description provided for @statAttacksLost.
  ///
  /// In en, this message translates to:
  /// **'Attacks lost'**
  String get statAttacksLost;

  /// No description provided for @statDefencesWon.
  ///
  /// In en, this message translates to:
  /// **'Defences won'**
  String get statDefencesWon;

  /// No description provided for @statDefencesLost.
  ///
  /// In en, this message translates to:
  /// **'Defences lost'**
  String get statDefencesLost;

  /// No description provided for @statBuilt.
  ///
  /// In en, this message translates to:
  /// **'Built'**
  String get statBuilt;

  /// No description provided for @statShipsLost.
  ///
  /// In en, this message translates to:
  /// **'Lost'**
  String get statShipsLost;

  /// No description provided for @statDestroyed.
  ///
  /// In en, this message translates to:
  /// **'Enemy ships destroyed'**
  String get statDestroyed;

  /// No description provided for @statsOwnOnly.
  ///
  /// In en, this message translates to:
  /// **'The game is still running. You can see the numbers of the others when it is over.'**
  String get statsOwnOnly;

  /// No description provided for @shipCost.
  ///
  /// In en, this message translates to:
  /// **'Cost'**
  String get shipCost;

  /// No description provided for @shipAttack.
  ///
  /// In en, this message translates to:
  /// **'Attack'**
  String get shipAttack;

  /// No description provided for @shipDefence.
  ///
  /// In en, this message translates to:
  /// **'Defence'**
  String get shipDefence;

  /// No description provided for @shipSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get shipSpeed;

  /// No description provided for @picGoal.
  ///
  /// In en, this message translates to:
  /// **'Three realms with a free star between them. You are blue. The larger a star, the more it produces.'**
  String get picGoal;

  /// No description provided for @picRound.
  ///
  /// In en, this message translates to:
  /// **'1 Fleet leaves, 2 star produces, 3 uprising, 4 fleet arrives and fights'**
  String get picRound;

  /// No description provided for @picRoundBasic.
  ///
  /// In en, this message translates to:
  /// **'1 Fleet leaves, 2 star produces, 3 fleet arrives and fights'**
  String get picRoundBasic;

  /// No description provided for @picControls.
  ///
  /// In en, this message translates to:
  /// **'1 Choose your star, 2 choose the target'**
  String get picControls;

  /// No description provided for @picProduction.
  ///
  /// In en, this message translates to:
  /// **'The white ring shows how far the upgrade is. Each yellow dot is a battery.'**
  String get picProduction;

  /// No description provided for @picProductionBasic.
  ///
  /// In en, this message translates to:
  /// **'The white ring shows how far the upgrade is.'**
  String get picProductionBasic;

  /// No description provided for @picFleets.
  ///
  /// In en, this message translates to:
  /// **'“18 · 2” means 18 ships and 2 more rounds. The dotted line is an order for every round.'**
  String get picFleets;

  /// No description provided for @picBattle.
  ///
  /// In en, this message translates to:
  /// **'{sent} fighters against {there}: a chance of {chance} % with medium defence.'**
  String picBattle(int sent, int there, int chance);

  /// No description provided for @picBombers.
  ///
  /// In en, this message translates to:
  /// **'Against this star, {many} fighters have a chance of {low} %. {fighters} fighters and {bombers} bombers cost the same and have {high} %.'**
  String picBombers(int many, int low, int fighters, int bombers, int high);

  /// No description provided for @picFog.
  ///
  /// In en, this message translates to:
  /// **'The bright area is what Sol can see. The diamond is a foreign fleet. Mira is only a memory.'**
  String get picFog;

  /// No description provided for @picUprisings.
  ///
  /// In en, this message translates to:
  /// **'Rigel has risen and is neutral now. Vega is safe with 5 batteries.'**
  String get picUprisings;

  /// No description provided for @picPacts.
  ///
  /// In en, this message translates to:
  /// **'Blue and green are allies. Their fleets arrive together and fight side by side.'**
  String get picPacts;

  /// No description provided for @careerRivals.
  ///
  /// In en, this message translates to:
  /// **'With these opponents'**
  String get careerRivals;

  /// No description provided for @careerDeeds.
  ///
  /// In en, this message translates to:
  /// **'In space'**
  String get careerDeeds;

  /// No description provided for @careerStars.
  ///
  /// In en, this message translates to:
  /// **'Stars taken'**
  String get careerStars;

  /// No description provided for @careerFights.
  ///
  /// In en, this message translates to:
  /// **'Battles won'**
  String get careerFights;

  /// No description provided for @careerDestroyed.
  ///
  /// In en, this message translates to:
  /// **'Ships destroyed'**
  String get careerDestroyed;

  /// No description provided for @computerAny.
  ///
  /// In en, this message translates to:
  /// **'Computers in online games'**
  String get computerAny;

  /// No description provided for @computerKind.
  ///
  /// In en, this message translates to:
  /// **'Computer: {kind}'**
  String computerKind(String kind);

  /// No description provided for @campaign.
  ///
  /// In en, this message translates to:
  /// **'Campaign'**
  String get campaign;

  /// No description provided for @campaignsIntro.
  ///
  /// In en, this message translates to:
  /// **'Missions that tell a story together, alone against computers.'**
  String get campaignsIntro;

  /// No description provided for @campaignAbout.
  ///
  /// In en, this message translates to:
  /// **'One after another, the beacons go out in the League of Mira. Find out who is behind it.'**
  String get campaignAbout;

  /// No description provided for @campaignTitle.
  ///
  /// In en, this message translates to:
  /// **'The silent stars'**
  String get campaignTitle;

  /// No description provided for @campaignIntro.
  ///
  /// In en, this message translates to:
  /// **'One after another, the beacons go out in the League of Mira. A story in seven missions with the standard rules. Each begins with forces of its own, and the next one opens once the one before is done.'**
  String get campaignIntro;

  /// No description provided for @campaignHint.
  ///
  /// In en, this message translates to:
  /// **'Extra goals stay done and can also be collected one by one. If the opponent is gone, the goal is always reached.'**
  String get campaignHint;

  /// No description provided for @campaignDone.
  ///
  /// In en, this message translates to:
  /// **'The campaign is done. All beacons are burning again.'**
  String get campaignDone;

  /// No description provided for @toCampaign.
  ///
  /// In en, this message translates to:
  /// **'To the campaign'**
  String get toCampaign;

  /// No description provided for @missionN.
  ///
  /// In en, this message translates to:
  /// **'Mission {n}: {name}'**
  String missionN(int n, String name);

  /// No description provided for @missionLocked.
  ///
  /// In en, this message translates to:
  /// **'Complete the mission before first'**
  String get missionLocked;

  /// No description provided for @missionExtras.
  ///
  /// In en, this message translates to:
  /// **'Extra goals: {n} of {all}'**
  String missionExtras(int n, int all);

  /// No description provided for @missionWonOn.
  ///
  /// In en, this message translates to:
  /// **'Completed on: {level}'**
  String missionWonOn(String level);

  /// No description provided for @missionWon.
  ///
  /// In en, this message translates to:
  /// **'Mission accomplished'**
  String get missionWon;

  /// No description provided for @missionFailed.
  ///
  /// In en, this message translates to:
  /// **'Mission failed'**
  String get missionFailed;

  /// No description provided for @missionLate.
  ///
  /// In en, this message translates to:
  /// **'Time is up. Try once more, perhaps by a more direct way or at an easier level.'**
  String get missionLate;

  /// No description provided for @missionFallen.
  ///
  /// In en, this message translates to:
  /// **'{name} has fallen. Try once more and gather ships there earlier.'**
  String missionFallen(String name);

  /// No description provided for @missionNext.
  ///
  /// In en, this message translates to:
  /// **'Next mission'**
  String get missionNext;

  /// No description provided for @missionOrders.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get missionOrders;

  /// No description provided for @missionLimit.
  ///
  /// In en, this message translates to:
  /// **'No more than {n} rounds'**
  String missionLimit(int n);

  /// No description provided for @roundsLeft.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{last round} other{{n} rounds left}}'**
  String roundsLeft(int n);

  /// No description provided for @missionHoldTime.
  ///
  /// In en, this message translates to:
  /// **'Hold out for {n} rounds'**
  String missionHoldTime(int n);

  /// No description provided for @levelEasy.
  ///
  /// In en, this message translates to:
  /// **'Easy'**
  String get levelEasy;

  /// No description provided for @levelNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get levelNormal;

  /// No description provided for @levelHard.
  ///
  /// In en, this message translates to:
  /// **'Hard'**
  String get levelHard;

  /// No description provided for @goalHold.
  ///
  /// In en, this message translates to:
  /// **'Goal: hold {name}'**
  String goalHold(String name);

  /// No description provided for @goalFree.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{Goal: 1 star left to free} other{Goal: {n} stars left to free}}'**
  String goalFree(int n);

  /// No description provided for @goalTopple.
  ///
  /// In en, this message translates to:
  /// **'Goal: defeat {name}'**
  String goalTopple(String name);

  /// No description provided for @bonusWithin.
  ///
  /// In en, this message translates to:
  /// **'Done within {n} rounds'**
  String bonusWithin(int n);

  /// No description provided for @bonusLoseNone.
  ///
  /// In en, this message translates to:
  /// **'No star lost'**
  String get bonusLoseNone;

  /// No description provided for @bonusOwnToo.
  ///
  /// In en, this message translates to:
  /// **'{names} are yours at the end'**
  String bonusOwnToo(String names);

  /// No description provided for @bonusFewLosses.
  ///
  /// In en, this message translates to:
  /// **'No more than {n} ships lost'**
  String bonusFewLosses(int n);

  /// No description provided for @bonusDestroy.
  ///
  /// In en, this message translates to:
  /// **'At least {n} ships destroyed'**
  String bonusDestroy(int n);

  /// No description provided for @bonusTogether.
  ///
  /// In en, this message translates to:
  /// **'A star taken together with Oriel'**
  String get bonusTogether;

  /// No description provided for @bonusSpare.
  ///
  /// In en, this message translates to:
  /// **'Oriel is still there at the end'**
  String get bonusSpare;

  /// No description provided for @namesAnd.
  ///
  /// In en, this message translates to:
  /// **'{first} and {last}'**
  String namesAnd(String first, String last);

  /// No description provided for @mdCampaign.
  ///
  /// In en, this message translates to:
  /// **'The lights are on'**
  String get mdCampaign;

  /// No description provided for @mdCampaignHint.
  ///
  /// In en, this message translates to:
  /// **'Completed all {n} missions of the campaign'**
  String mdCampaignHint(int n);

  /// No description provided for @mdCampaignAll.
  ///
  /// In en, this message translates to:
  /// **'Nothing left out'**
  String get mdCampaignAll;

  /// No description provided for @mdCampaignAllHint.
  ///
  /// In en, this message translates to:
  /// **'Completed all {n} extra goals of the campaign'**
  String mdCampaignAllHint(int n);

  /// No description provided for @msSilence.
  ///
  /// In en, this message translates to:
  /// **'No signal'**
  String get msSilence;

  /// No description provided for @msSilenceAbout.
  ///
  /// In en, this message translates to:
  /// **'Find out what has happened in the fog'**
  String get msSilenceAbout;

  /// No description provided for @msSilenceBefore.
  ///
  /// In en, this message translates to:
  /// **'A beacon burns at every star in the League of Mira, and has for generations. Three days ago the one at Tarn went out, last night the one at Esk. Nobody answers.\n\nFly there and find out what has happened.'**
  String get msSilenceBefore;

  /// No description provided for @msSilenceGoal.
  ///
  /// In en, this message translates to:
  /// **'Take back Tarn and Esk.'**
  String get msSilenceGoal;

  /// No description provided for @msSilenceAfter.
  ///
  /// In en, this message translates to:
  /// **'The beacons of Tarn and Esk burn again. The strangers call themselves Korvath. One more star is crossed out on their maps: Brigg.'**
  String get msSilenceAfter;

  /// No description provided for @msBrigg.
  ///
  /// In en, this message translates to:
  /// **'Hold Brigg'**
  String get msBrigg;

  /// No description provided for @msBriggAbout.
  ///
  /// In en, this message translates to:
  /// **'One star against two fleets'**
  String get msBriggAbout;

  /// No description provided for @msBriggBefore.
  ///
  /// In en, this message translates to:
  /// **'Brigg is the gate to the League, and Korvath is coming from two sides. A relief fleet is on its way, but still far off.\n\nBuild batteries, gather your ships and hold out.'**
  String get msBriggBefore;

  /// No description provided for @msBriggGoal.
  ///
  /// In en, this message translates to:
  /// **'Hold Brigg for {n} rounds. If the star falls, all is lost.'**
  String msBriggGoal(int n);

  /// No description provided for @msBriggAfter.
  ///
  /// In en, this message translates to:
  /// **'Brigg stands. Intercepted messages now show where the ships come from: a shipyard far out, beyond the void.'**
  String get msBriggAfter;

  /// No description provided for @msPassage.
  ///
  /// In en, this message translates to:
  /// **'Beyond the void'**
  String get msPassage;

  /// No description provided for @msPassageAbout.
  ///
  /// In en, this message translates to:
  /// **'A long way and little time'**
  String get msPassageAbout;

  /// No description provided for @msPassageBefore.
  ///
  /// In en, this message translates to:
  /// **'There is almost nothing between Brigg and the shipyard, only a few barren stars. Those who fly the way without a stop arrive tired.\n\nKorvath does not expect you. Take Holm, the star in front of the shipyard, before that changes.'**
  String get msPassageBefore;

  /// No description provided for @msPassageGoal.
  ///
  /// In en, this message translates to:
  /// **'Conquer Holm.'**
  String get msPassageGoal;

  /// No description provided for @msPassageAfter.
  ///
  /// In en, this message translates to:
  /// **'With Holm, the shipyard falls too. Its stores hold no ore but grain, gathered from occupied stars. People there are starving.'**
  String get msPassageAfter;

  /// No description provided for @msHunger.
  ///
  /// In en, this message translates to:
  /// **'Empty stores'**
  String get msHunger;

  /// No description provided for @msHungerAbout.
  ///
  /// In en, this message translates to:
  /// **'Grow while there is unrest at home'**
  String get msHungerAbout;

  /// No description provided for @msHungerBefore.
  ///
  /// In en, this message translates to:
  /// **'Korvath is far away and weak here. But the stores of the freed stars are empty, and the hungry do not ask which flag is flying. There is unrest everywhere.\n\nRaise enough to supply everybody, and leave enough ships behind.'**
  String get msHungerBefore;

  /// No description provided for @msHungerGoal.
  ///
  /// In en, this message translates to:
  /// **'Bring your stars to a production of {n} together.'**
  String msHungerGoal(int n);

  /// No description provided for @msHungerAfter.
  ///
  /// In en, this message translates to:
  /// **'The stores are filling up, and word gets around. From Oriel, the people of traders, comes a ship with a white lamp at its bow.'**
  String get msHungerAfter;

  /// No description provided for @msOriel.
  ///
  /// In en, this message translates to:
  /// **'The white lamp'**
  String get msOriel;

  /// No description provided for @msOrielAbout.
  ///
  /// In en, this message translates to:
  /// **'Two against Korvath'**
  String get msOrielAbout;

  /// No description provided for @msOrielBefore.
  ///
  /// In en, this message translates to:
  /// **'So far Oriel has traded with everybody and fought nobody. Now the ships of Korvath stand at its door too.\n\nOffer a pact with the handshake at the top. Alone it will be hard for both of you.'**
  String get msOrielBefore;

  /// No description provided for @msOrielGoal.
  ///
  /// In en, this message translates to:
  /// **'Drive Korvath out of Anker, Vell and Grat. What Oriel takes counts too.'**
  String get msOrielGoal;

  /// No description provided for @msOrielAfter.
  ///
  /// In en, this message translates to:
  /// **'Oriel knows Korvath better than many would like. Their sun is dying, it is said. The way there leads through Skarn.'**
  String get msOrielAfter;

  /// No description provided for @msSkarn.
  ///
  /// In en, this message translates to:
  /// **'The ring of Skarn'**
  String get msSkarn;

  /// No description provided for @msSkarnAbout.
  ///
  /// In en, this message translates to:
  /// **'Through two bars with bombers'**
  String get msSkarnAbout;

  /// No description provided for @msSkarnBefore.
  ///
  /// In en, this message translates to:
  /// **'Skarn is a fortress, and Wall and Zinne lie in front of it like two bars. Nobody has ever overcome so many batteries.\n\nYou will not get through without bombers. Take one of the bars first and then Skarn.'**
  String get msSkarnBefore;

  /// No description provided for @msSkarnGoal.
  ///
  /// In en, this message translates to:
  /// **'Conquer Skarn.'**
  String get msSkarnGoal;

  /// No description provided for @msSkarnAfter.
  ///
  /// In en, this message translates to:
  /// **'In Skarn there is a map with all the beacons of the League. Korvath did not put them out to blind you. They needed the energy.'**
  String get msSkarnAfter;

  /// No description provided for @msNightfall.
  ///
  /// In en, this message translates to:
  /// **'Nightfall'**
  String get msNightfall;

  /// No description provided for @msNightfallAbout.
  ///
  /// In en, this message translates to:
  /// **'The last light of Korvath'**
  String get msNightfallAbout;

  /// No description provided for @msNightfallBefore.
  ///
  /// In en, this message translates to:
  /// **'The sun of Korvath has almost gone out. Their worlds are freezing, and their fleet takes what it needs to survive. Nobody has answered your offers.\n\nEnd the war, together with Oriel. Only then can anybody help.'**
  String get msNightfallBefore;

  /// No description provided for @msNightfallGoal.
  ///
  /// In en, this message translates to:
  /// **'Defeat Korvath until it owns no star.'**
  String get msNightfallGoal;

  /// No description provided for @msNightfallAfter.
  ///
  /// In en, this message translates to:
  /// **'Korvath lays down its arms. The first ships land that very evening, with grain, blankets and room for everybody.\n\nA year later all beacons burn again in the League of Mira. Above Nachtfall there is a new one.'**
  String get msNightfallAfter;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
