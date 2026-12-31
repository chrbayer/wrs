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

  /// No description provided for @continueGame.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueGame;

  /// No description provided for @savedGames.
  ///
  /// In en, this message translates to:
  /// **'Saved games'**
  String get savedGames;

  /// No description provided for @noSavedGames.
  ///
  /// In en, this message translates to:
  /// **'No games yet.'**
  String get noSavedGames;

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

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @deleteQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete this game for good?'**
  String get deleteQuestion;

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

  /// No description provided for @batteriesSome.
  ///
  /// In en, this message translates to:
  /// **'Batteries'**
  String get batteriesSome;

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
  /// **'Computer: surprise'**
  String get mixed;

  /// No description provided for @balanced.
  ///
  /// In en, this message translates to:
  /// **'Computer: Balanced'**
  String get balanced;

  /// No description provided for @rush.
  ///
  /// In en, this message translates to:
  /// **'Computer: Rusher'**
  String get rush;

  /// No description provided for @fortress.
  ///
  /// In en, this message translates to:
  /// **'Computer: Fortress'**
  String get fortress;

  /// No description provided for @economy.
  ///
  /// In en, this message translates to:
  /// **'Computer: Economy'**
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

  /// No description provided for @manual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get manual;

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

  /// No description provided for @manualRound.
  ///
  /// In en, this message translates to:
  /// **'A round'**
  String get manualRound;

  /// No description provided for @manualRoundText.
  ///
  /// In en, this message translates to:
  /// **'Everybody plans at the same time, and nobody sees the orders of the others. Until the end of the round you can take everything back.\n\nThen this happens in turn:\n1. Fleets leave.\n2. Stars produce.\n3. Uprisings break out.\n4. Fleets arrive and fight.\n\nSo new ships can leave only in the next round, but defend their star at once.'**
  String get manualRoundText;

  /// No description provided for @manualControls.
  ///
  /// In en, this message translates to:
  /// **'Controls'**
  String get manualControls;

  /// No description provided for @manualControlsText.
  ///
  /// In en, this message translates to:
  /// **'With a finger:\n• Tap an own star, then tap the target and choose the ships.\n• Tap the target twice to send all.\n• A long press selects a star directly.\n• Drag to move the map, use two fingers to zoom.\n• Tap twice on empty space to see all known stars.\n\nWith the mouse:\n• Left selects a star, right chooses the target.\n• A right double click sends all.\n• The wheel zooms.\n• Esc clears the selection, E ends the round.\n\nThe overview map can be switched off in the menu at the top right.'**
  String get manualControlsText;

  /// No description provided for @manualProduction.
  ///
  /// In en, this message translates to:
  /// **'Production'**
  String get manualProduction;

  /// No description provided for @manualProductionText.
  ///
  /// In en, this message translates to:
  /// **'Each of your stars works on one thing:\n\n• Fighters: as many as the production in every round.\n• Bombers: as many as the production every {bomberRounds} rounds.\n• Upgrade: takes as many rounds as the production and raises it by 1, up to {maxRate}. Below {upgradeUntil} it goes on by itself.\n• Battery: the first costs as much as {batteryCost} fighters, each further one {batteryCost} more. At most {maxBatteries} per star.\n\nSwitching loses the progress.'**
  String manualProductionText(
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
  /// **'A fleet flies for at least one round and cannot turn back. Bombers are slower, and a mixed fleet is as fast as its bombers.\n\nFighters get tired on long ways: from round {tiredFrom} on they lose {tiredness} % of their strength in attack per round, down to {minMorale} % at worst. Bombers do not get tired.\n\nWith \"Every round\", a star sends everything above the garrison you chose to another own star by itself. This shows as a dotted line and can be stopped at the star.'**
  String manualFleetsText(int tiredFrom, int tiredness, int minMorale);

  /// No description provided for @manualBattle.
  ///
  /// In en, this message translates to:
  /// **'Battle'**
  String get manualBattle;

  /// No description provided for @manualBattleText.
  ///
  /// In en, this message translates to:
  /// **'Help arrives before the attackers. If there are several, the strongest one fights first.\n\nDefenders shoot more often, depending on the setting of the game. So you mostly need clearly more ships than the enemy. When sending, you see the chance if the garrison is known.\n\nIf you take the star of a player, its production drops by {conquestLoss} and half of the batteries remain. Neutral stars lose no production.\n\nIf nobody is left in the end, the star stays with the defender.'**
  String manualBattleText(int conquestLoss);

  /// No description provided for @manualBombers.
  ///
  /// In en, this message translates to:
  /// **'Batteries and bombers'**
  String get manualBombers;

  /// No description provided for @manualBombersText.
  ///
  /// In en, this message translates to:
  /// **'Batteries shoot at each attacking party before the battle, and each hits {batteryKills} fighters. Only when all fighters are gone, they hit bombers, but only half as many.\n\nBombers are the answer: every {bombersPerBattery} bombers that come through destroy one battery. They attack better than fighters, but defend worse. Send fighters along to draw the fire.\n\nFrom {minRaiders} bombers on, the production of an enemy star drops as well, by {maxRaidLoss} at most. Both also happen if the attack fails.'**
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
  /// **'You see only what is close to your stars: who owns a star, what it produces and whether it has batteries. You know the garrison only after a battle, it is then shown in brackets. Everything else stays visible as a pale memory.\n\nFleets of others show up as a diamond on the radar if they pass close to one of your stars. Large fleets are noticed from further away. The dotted trail shows where the fleet came from. You do not learn where it is going.'**
  String get manualFogText;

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
  /// **'Every place but the first can be played by a human or a computer. Several humans pass the device on.\n\nComputers do not cheat, they only know what you would know in their place. There are four kinds:\n• Balanced\n• Rusher: attacks early, rarely upgrades and forms no alliances.\n• Fortress: builds many batteries at its border.\n• Economy: upgrades first. The easiest one in a game for two.\n\nThere is also the language model: it runs on a server of your own and chooses attacks and stance itself.'**
  String get manualOpponentsText;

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

  /// No description provided for @languageModel.
  ///
  /// In en, this message translates to:
  /// **'Computer: Language model'**
  String get languageModel;

  /// No description provided for @modelAddress.
  ///
  /// In en, this message translates to:
  /// **'Address of the language model'**
  String get modelAddress;

  /// No description provided for @modelAddressHint.
  ///
  /// In en, this message translates to:
  /// **'A server of your own such as llama-server or Ollama. It only gets what the computer in this place may know. If it does not answer, the normal computer decides.'**
  String get modelAddressHint;

  /// No description provided for @modelName.
  ///
  /// In en, this message translates to:
  /// **'Name of the model (only if there are several)'**
  String get modelName;

  /// No description provided for @check.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get check;

  /// No description provided for @modelAnswers.
  ///
  /// In en, this message translates to:
  /// **'The server answers.'**
  String get modelAnswers;

  /// No description provided for @modelSilent.
  ///
  /// In en, this message translates to:
  /// **'No language model answers there.'**
  String get modelSilent;

  /// No description provided for @modelThinks.
  ///
  /// In en, this message translates to:
  /// **'The language model is thinking'**
  String get modelThinks;

  /// No description provided for @modelFailed.
  ///
  /// In en, this message translates to:
  /// **'The language model gave no usable answer. The normal computer has decided.'**
  String get modelFailed;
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
