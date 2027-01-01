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
  String get cancel => 'Abbrechen';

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
  String rateLost(int n) {
    return 'Die Produktion sinkt um $n.';
  }

  @override
  String fortifiedTo(String name, String batteries) {
    return '$name hat jetzt $batteries.';
  }

  @override
  String get rules => 'Regeln';

  @override
  String get rulesBasic => 'Basis';

  @override
  String get rulesBasicHint =>
      'Nur Jäger, und alles ist von Anfang an zu sehen. Gut zum Kennenlernen.';

  @override
  String get rulesStandard => 'Standard';

  @override
  String get rulesStandardHint =>
      'Mit Bombern und Batterien, Nebel, müden Jägern, Aufständen und Bündnissen.';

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
  String get mixed => 'Überraschung';

  @override
  String get balanced => 'Ausgewogen';

  @override
  String get rush => 'Angreifer';

  @override
  String get fortress => 'Festung';

  @override
  String get economy => 'Wirtschaft';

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

  @override
  String get manualGoal => 'Ziel';

  @override
  String get manualGoalText =>
      'Du beginnst mit einem Heimatstern und willst die Galaxie beherrschen.\n\nJe nach Siegbedingung gewinnt, wer als Letzter übrig ist oder wer zuerst den gewählten Anteil an der Produktion der ganzen Karte hält. Der letzte übrige Spieler gewinnt immer.\n\nWer weder Sterne noch Flotten hat, scheidet aus.';

  @override
  String get manualRules => 'Basis und Standard';

  @override
  String get manualRulesText =>
      'Vor einem neuen Spiel wählst du die Regeln:\n\n• Basis: Es gibt nur Jäger, und alles ist von Anfang an zu sehen. Gut zum Kennenlernen. Den Nebel kannst du zuschalten.\n• Standard: Dazu kommen Bomber und Batterien, der Nebel, müde Jäger, Aufstände und Bündnisse. Nebel, Aufstände und Bündnisse kannst du einzeln abschalten.\n\nÖffnest du die Anleitung in einer Partie, zeigt sie nur, was dort gilt.';

  @override
  String get manualRound => 'Eine Runde';

  @override
  String manualRoundText(String uprisings) {
    String _temp0 = intl.Intl.selectLogic(uprisings, {
      'false': '3',
      'other': '3. Aufstände brechen aus.\n4',
    });
    return 'Alle planen gleichzeitig und niemand sieht die Befehle der anderen. Bis zum Ende der Runde kannst du alles zurücknehmen.\n\nDanach geschieht der Reihe nach:\n1. Flotten starten.\n2. Sterne produzieren.\n$_temp0. Flotten kommen an und kämpfen.\n\nNeue Schiffe können also erst in der nächsten Runde losfliegen, verteidigen ihren Stern aber sofort.';
  }

  @override
  String get manualControls => 'Bedienung';

  @override
  String get manualControlsText =>
      'Mit dem Finger:\n• Eigenen Stern antippen, dann das Ziel antippen und die Schiffe wählen.\n• Ziel doppelt antippen schickt alle.\n• Lange drücken wählt einen Stern direkt aus.\n• Ziehen verschiebt die Karte, zwei Finger zoomen.\n• Doppelt ins Leere tippen zeigt alle bekannten Sterne.\n\nMit der Maus:\n• Links wählt einen Stern aus, rechts wählt das Ziel.\n• Rechts doppelt klicken schickt alle.\n• Das Mausrad zoomt.\n• Esc hebt die Auswahl auf, E beendet die Runde.\n\nDie Übersichtskarte lässt sich in den Einstellungen ausschalten, im Menü oben rechts.';

  @override
  String get manualProduction => 'Produktion';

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
          '• Bomber: alle $bomberRounds Runden so viele wie die Produktion.\n',
    });
    String _temp1 = intl.Intl.selectLogic(rules, {
      'basic': '',
      'other':
          '\n• Batterie: Die erste kostet so viel wie $batteryCost Jäger, jede weitere $batteryCost mehr. Höchstens $maxBatteries je Stern.',
    });
    return 'Jeder deiner Sterne arbeitet an einer Sache:\n\n• Jäger: in jeder Runde so viele wie die Produktion.\n$_temp0• Ausbau: dauert so viele Runden wie die Produktion und erhöht sie um 1, höchstens auf $maxRate. Unter $upgradeUntil geht es von selbst weiter.$_temp1\n\nUmschalten verwirft den Fortschritt.';
  }

  @override
  String get manualFleets => 'Flotten';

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
          ' Bomber sind langsamer, eine gemischte Flotte fliegt so schnell wie ihre Bomber.\n\nAuf langen Reisen werden Jäger müde: Ab der $tiredFrom. Runde verlieren sie je Runde $tiredness % Kampfkraft im Angriff, höchstens bis auf $minMorale %. Bomber werden nicht müde.',
    });
    return 'Eine Flotte fliegt mindestens eine Runde und kann nicht umkehren.$_temp0\n\nMit „Jede Runde“ schickt ein Stern von selbst alles, was über deiner gewählten Besatzung liegt, zu einem anderen eigenen Stern. Der Auftrag ist als gepunktete Linie zu sehen und lässt sich am Stern beenden.';
  }

  @override
  String get manualBattle => 'Kampf';

  @override
  String manualBattleText(String rules, int conquestLoss) {
    String _temp0 = intl.Intl.selectLogic(rules, {
      'basic': '',
      'other': ' und die Hälfte der Batterien bleibt',
    });
    return 'Verstärkung kommt vor den Angreifern an. Greifen mehrere an, kämpft der stärkste zuerst.\n\nVerteidiger schießen häufiger, je nach Einstellung beim Spielstart. Du brauchst also meist deutlich mehr Schiffe als der Gegner. Beim Schicken siehst du die Chance, wenn die Besatzung bekannt ist.\n\nEroberst du den Stern eines Spielers, sinkt seine Produktion um $conquestLoss$_temp0. Neutrale Sterne verlieren keine Produktion.\n\nIst am Ende niemand übrig, behält der Verteidiger den Stern.';
  }

  @override
  String get manualBombers => 'Batterien und Bomber';

  @override
  String manualBombersText(
    int batteryKills,
    int bombersPerBattery,
    int minRaiders,
    int maxRaidLoss,
  ) {
    return 'Batterien schießen vor dem Kampf auf jede angreifende Partei, jede trifft $batteryKills Jäger. Erst wenn alle Jäger weg sind, treffen sie Bomber, aber nur halb so viele. Wie viele Batterien ein Stern hat, zeigen die gelben Punkte am Rand.\n\nBomber sind das Mittel dagegen: Je $bombersPerBattery Bomber zerstören eine Batterie, bevor sie schießt. Gegen viele Batterien sparst du damit Schiffe. Gegen Sterne ohne Batterien sind Jäger besser, denn ein Bomber kostet so viel wie zwei Jäger, ist langsamer und verteidigt schwächer.\n\nAb $minRaiders Bombern, die durchkommen, sinkt auch die Produktion eines gegnerischen Sterns, um höchstens $maxRaidLoss. Beides gilt selbst dann, wenn der Angriff scheitert.';
  }

  @override
  String get manualFog => 'Nebel und Radar';

  @override
  String manualFogText(String rules) {
    String _temp0 = intl.Intl.selectLogic(rules, {
      'basic': 'wem ein Stern gehört und was er produziert',
      'other': 'wem ein Stern gehört, was er produziert und wie viele Batterien er hat',
    });
    return 'Du siehst nur, was nahe bei deinen Sternen liegt: $_temp0. Die Besatzung kennst du nur nach einem Kampf, sie steht dann in Klammern. Alles andere bleibt als Erinnerung blass sichtbar.\n\nFremde Flotten erscheinen als Raute auf dem Radar, wenn sie nahe an einem deiner Sterne vorbeifliegen. Große Flotten fallen von weiter weg auf. Die gepunktete Spur zeigt, woher die Flotte kam. Wohin sie will, erfährst du nicht.';
  }

  @override
  String get manualUprisings => 'Aufstände';

  @override
  String manualUprisingsText(
    int calm,
    int rebels,
    int maxBatteries,
    int calmRounds,
  ) {
    return 'Hat ein Spieler mehr als $calm % der durchschnittlichen Stärke, können sich seine Sterne erheben. Je größer der Vorsprung, desto größer die Gefahr. Sie steht oben und an jedem Stern.\n\nEs erheben sich $rebels-mal so viele Jäger, wie der Stern produziert. Eine Besatzung hilft also, und jede Batterie senkt die Gefahr. Mit $maxBatteries Batterien ist ein Stern sicher, Heimatsterne und dein letzter Stern sind es immer.\n\nEin verlorener Stern wird neutral. Danach ist dort $calmRounds Runden Ruhe.';
  }

  @override
  String get manualPacts => 'Bündnisse';

  @override
  String manualPactsText(int notice) {
    return 'Ab drei Spielern kannst du einem anderen über das Handschlag-Zeichen ein Bündnis anbieten. Es gilt, sobald er annimmt.\n\nVerbündete greifen sich nicht an. Kommen ihre Flotten gemeinsam an, kämpfen sie zusammen. Den Stern bekommt der stärkere, die übrigen Schiffe des anderen fliegen heim. Schiffe, die du zu einem Stern deines Verbündeten schickst, sind ein Geschenk.\n\nWollen es beide, teilen sie auch ihre Sicht.\n\nNach einer Kündigung gilt das Bündnis noch $notice Runden. Wer kündigt, verliert die geteilte Sicht sofort. Gewinnen kann nur einer: Sind nur noch die beiden übrig, endet das Bündnis von selbst.';
  }

  @override
  String get manualOpponents => 'Mitspieler';

  @override
  String manualOpponentsText(String rules) {
    String _temp0 = intl.Intl.selectLogic(rules, {
      'basic': 'drei',
      'other': 'vier',
    });
    String _temp1 = intl.Intl.selectLogic(rules, {
      'basic': '',
      'other': ', schließt keine Bündnisse',
    });
    String _temp2 = intl.Intl.selectLogic(rules, {
      'basic': '',
      'other': '\n• Festung: baut viele Batterien an der Grenze.',
    });
    return 'Jeden Platz außer dem ersten kann ein Mensch oder ein Computer spielen. Mehrere Menschen reichen das Gerät weiter. Vor dem Spiel kannst du allen Namen geben.\n\nComputer schummeln nicht, sie wissen nur, was du an ihrer Stelle wüsstest. Es gibt $_temp0 Arten:\n• Ausgewogen\n• Angreifer: greift früh an und baut kaum aus$_temp1.$_temp2\n• Wirtschaft: baut zuerst aus. Zu zweit der leichteste Gegner.';
  }

  @override
  String get details => 'Einzelheiten';

  @override
  String get attackers => 'Angreifer';

  @override
  String get defenders => 'Verteidiger';

  @override
  String get sent => 'Stärke';

  @override
  String get lostToBatteries => 'An Batterien verloren';

  @override
  String get lostInBattle => 'Im Kampf verloren';

  @override
  String get leftOver => 'Übrig';

  @override
  String get morale => 'Kampfkraft';

  @override
  String percent(int n) {
    return '$n %';
  }

  @override
  String get batteriesDestroyed => 'Batterien zerstört';

  @override
  String get createOnline => 'Online-Spiel erstellen';

  @override
  String get joinOnline => 'Mit Code beitreten';

  @override
  String get openGames => 'Offene Spiele';

  @override
  String get openGamesHint => 'Ohne Einladung mitspielen';

  @override
  String get openGamesNone => 'Gerade wartet kein Spiel auf Mitspieler.';

  @override
  String get serverInvalid => 'Bitte die Adresse eines Servers eingeben.';

  @override
  String get serverPassword => 'Passwort des Servers';

  @override
  String get seatOpen => 'Mitspieler';

  @override
  String get seatFree => 'Frei';

  @override
  String get seatFreeForAll => 'Frei für alle';

  @override
  String get seatFreeInvited => 'Frei für Eingeladene';

  @override
  String get visibleToAll => 'Für alle sichtbar';

  @override
  String get visibleToAllHint =>
      'Jeder auf diesem Server kann beitreten. Namen und Code sieht niemand.';

  @override
  String get timeForRound => 'Zeit je Runde';

  @override
  String get limitNone => 'Ohne Frist';

  @override
  String limitDays(int n) {
    return '$n Tage';
  }

  @override
  String limitHours(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Stunden',
      one: '1 Stunde',
    );
    return '$_temp0';
  }

  @override
  String limitMinutes(int n) {
    return '$n Minuten';
  }

  @override
  String get limitHint =>
      'Sind alle fertig, geht es sofort weiter. Endet die Zeit vorher, gilt, was bis dahin geplant ist. Wer dreimal nacheinander die Frist versäumt, wird vom Computer vertreten, bis er zurückkommt.';

  @override
  String get visibleNeedsLimit => 'Mit Unbekannten ist eine Frist ratsam.';

  @override
  String get createGame => 'Spiel erstellen';

  @override
  String get join => 'Beitreten';

  @override
  String get codeOrLink => 'Code oder Link';

  @override
  String get codeInvalid =>
      'Das ist weder ein Code noch ein Link zu einem Spiel.';

  @override
  String get waitingForPlayers => 'Warten auf Mitspieler';

  @override
  String get gameCode => 'Code zum Beitreten';

  @override
  String inviteText(String link) {
    return 'Spiel mit mir Weltraumschlacht: $link';
  }

  @override
  String get scanPrompt => 'QR-Code des Spiels scannen';

  @override
  String get scanInvalid => 'Dieser QR-Code gehört zu keinem Spiel.';

  @override
  String get inviteHint =>
      'Schick den Code oder den Link an deine Mitspieler. Sie brauchen denselben Server. Sind alle da, beginnt das Spiel von selbst.';

  @override
  String get listedHint =>
      'Das Spiel steht auch in der Liste der offenen Spiele.';

  @override
  String get startNow => 'Jetzt starten';

  @override
  String get startNowHint => 'Freie Plätze übernimmt der Computer.';

  @override
  String get leaveGame => 'Spiel verlassen';

  @override
  String get leaveQuestion =>
      'Das Spiel verlassen? Dein Platz wird wieder frei.';

  @override
  String get leaveCreatorQuestion =>
      'Das Spiel verlassen? Es wird dann für alle gelöscht.';

  @override
  String get connecting => 'Verbinde …';

  @override
  String get unreachable => 'Der Server ist nicht erreichbar.';

  @override
  String get retry => 'Noch einmal versuchen';

  @override
  String get reconnect => 'Hier weiterspielen';

  @override
  String get refresh => 'Aktualisieren';

  @override
  String get srvVersion =>
      'App und Server passen nicht zusammen. Bitte beide aktualisieren.';

  @override
  String get srvPassword => 'Das Passwort stimmt nicht.';

  @override
  String get srvUnknownCode => 'Kein wartendes Spiel hat diesen Code.';

  @override
  String get srvUnknownTicket =>
      'Dieser Zugang gilt nicht mehr, oder das Spiel wurde gelöscht.';

  @override
  String get srvTooLate =>
      'Zu spät: Das Spiel hat schon begonnen oder ist voll.';

  @override
  String get srvFull => 'Der Server ist voll.';

  @override
  String get srvTooMany => 'Zu viele Versuche. Bitte später noch einmal.';

  @override
  String get srvReplaced => 'Das Spiel ist auf einem anderen Gerät geöffnet.';

  @override
  String get srvOther => 'Der Server hat die Anfrage abgelehnt.';

  @override
  String get statusLobby => 'Wartet auf Mitspieler';

  @override
  String get statusYourTurn => 'Du bist dran';

  @override
  String get statusWaiting => 'Wartet auf die anderen';

  @override
  String leftDays(int n) {
    return 'noch $n Tage';
  }

  @override
  String leftHours(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'noch $n Stunden',
      one: 'noch 1 Stunde',
    );
    return '$_temp0';
  }

  @override
  String leftMinutes(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'noch $n Minuten',
      one: 'noch 1 Minute',
    );
    return '$_temp0';
  }

  @override
  String leftSeconds(int n) {
    return 'noch $n s';
  }

  @override
  String waitingFor(String names) {
    return 'Warten auf $names';
  }

  @override
  String othersReady(String names) {
    return 'Fertig: $names';
  }

  @override
  String get noConnection => 'Keine Verbindung, neuer Versuch läuft';

  @override
  String get computerForYou => 'Der Computer spielt für dich';

  @override
  String get takeOver => 'Selbst weiterspielen';

  @override
  String get reopen => 'Doch noch ändern';

  @override
  String get handOver => 'Dem Computer überlassen';

  @override
  String get handOverQuestion =>
      'Der Computer spielt für dich, bis du zurückkommst. Die anderen müssen nicht mehr auf dich warten.';

  @override
  String get otherDevice => 'Auf anderem Gerät spielen';

  @override
  String get newTicket => 'Neuer Zugang';

  @override
  String newTicketQuestion(String name) {
    return 'Für $name einen neuen Link erstellen? Der alte gilt dann nicht mehr. Alle Mitspieler werden informiert.';
  }

  @override
  String get seatConnected => 'verbunden';

  @override
  String get seatOffline => 'nicht verbunden';

  @override
  String get seatReady => 'fertig';

  @override
  String get seatPlanning => 'plant noch';

  @override
  String get seatAway => 'vom Computer vertreten';

  @override
  String missedN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Fristen versäumt',
      one: '1 Frist versäumt',
    );
    return '$_temp0';
  }

  @override
  String noticeNewTicket(String name) {
    return '$name hat einen neuen Zugang erhalten.';
  }

  @override
  String noticeMissed(String name) {
    return '$name war nicht rechtzeitig fertig.';
  }

  @override
  String get noticeMissedYou => 'Du warst nicht rechtzeitig fertig.';

  @override
  String noticeAway(String name) {
    return 'Der Computer spielt jetzt für $name.';
  }

  @override
  String noticeReturned(String name) {
    return '$name spielt wieder selbst.';
  }

  @override
  String get noticeReturnedYou => 'Du spielst wieder selbst.';

  @override
  String get manualOnline => 'Online spielen';

  @override
  String manualOnlineText(int missed) {
    return 'Einer erstellt das Spiel und schickt den anderen den Code oder den Link. Ein Konto braucht niemand: Der Zugang zu deinem Platz liegt auf deinem Gerät.\n\nAlle planen gleichzeitig. Mit „Runde beenden“ bist du fertig. Solange andere noch planen, kannst du deinen Plan wieder öffnen und ändern. Sind alle fertig, wird die Runde sofort gespielt. Endet vorher die Zeit, gilt dein Plan so, wie er ist.\n\nWer $missed-mal nacheinander die Frist versäumt, wird vom Computer vertreten, bis er zurückkommt. Du kannst auch selbst eine Pause machen: Tippe auf die Zeile unter der Kopfzeile. Dort steht auch, wer noch plant, und du kannst auf einem anderen Gerät weiterspielen.';
  }

  @override
  String humansN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Menschen',
      one: '1 Mensch',
    );
    return '$_temp0';
  }

  @override
  String freeN(int n) {
    return '$n frei';
  }

  @override
  String invitedN(int n) {
    return '$n für Eingeladene';
  }

  @override
  String computersN(int n) {
    return '$n Computer';
  }

  @override
  String get computer => 'Computer';

  @override
  String legalese(String url) {
    return '© 2026 Christoph Bayer\nFreie Software unter der GNU GPL, Version 3, ohne jede Gewährleistung.\nQuellcode: $url';
  }

  @override
  String get overviewHint =>
      'Zeigt unten in der Ecke die ganze Karte, sobald sie nicht mehr auf den Bildschirm passt. Ein Tipp darauf springt dorthin.';

  @override
  String get settingsMap => 'Karte';

  @override
  String get settingsApp => 'Über die App';

  @override
  String get licensesHint => 'Freie Software, die in der App steckt';

  @override
  String get createOnlineHint =>
      'Du bekommst einen Code, einen Link und einen QR-Code zum Einladen.';

  @override
  String get joinOnlineHint => 'Mit dem Code oder Link, den du bekommen hast';

  @override
  String get training => 'Übungen';

  @override
  String get trainingBasicAbout =>
      'Nur Jäger und wenige Regeln. Hier lernst du alles, was du für ein erstes Spiel brauchst.';

  @override
  String get trainingStandardAbout =>
      'Jetzt kommen Batterien, Bomber, lange Wege, Aufstände und Bündnisse dazu. Am besten spielst du vorher die Übungen oben.';

  @override
  String get trainingIntro =>
      'Kurze Aufgaben, die dir das Spiel zeigen. Hinweise erscheinen, sobald sie helfen. Es gibt keine Frist, und du kannst jede Übung beliebig oft und in jeder Reihenfolge spielen.';

  @override
  String get exerciseWon => 'Übung geschafft';

  @override
  String get exerciseLost => 'Noch nicht geschafft';

  @override
  String get exerciseLostHint =>
      'Dein letzter Stern ist gefallen. Versuch es einfach noch einmal.';

  @override
  String get exerciseAgain => 'Noch einmal';

  @override
  String get exerciseNext => 'Nächste Übung';

  @override
  String get toTraining => 'Zu den Übungen';

  @override
  String goalRate(int n, int goal) {
    return 'Ziel: Produktion $n von $goal';
  }

  @override
  String get goalHidden => 'Ziel: Heimatstern des Gegners finden';

  @override
  String goalStars(int n, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$n von $goal Sternen',
      one: 'den markierten Stern erobern',
    );
    return 'Ziel: $_temp0';
  }

  @override
  String get goalDefeat => 'Ziel: Gegner besiegen';

  @override
  String get exFirstFleet => 'Erste Flotte';

  @override
  String get exFirstFleetAbout => 'Schiffe schicken und freie Sterne erobern';

  @override
  String get exFirstFleetStory =>
      'Dein Heimatstern Alpha hat seine ersten Schiffe gebaut. Ringsum liegen Sterne, die noch niemandem gehören. Nur wenige Verteidiger wachen dort, und jeder Stern, den du gewinnst, baut künftig für dich.\n\nSchick deine erste Flotte los.';

  @override
  String get exFirstFleetTask =>
      'Erobere die beiden markierten Sterne Vega und Rigel.';

  @override
  String get exFirstFleetDone =>
      'Du kannst jetzt Flotten schicken und Sterne erobern. Das ist der Kern des Spiels.';

  @override
  String get exGrowth => 'Werft oder Ausbau';

  @override
  String get exGrowthAbout => 'Jäger bauen oder die Produktion erhöhen';

  @override
  String get exGrowthStory =>
      'Auf Alpha streiten sie: Soll die Werft weiter Jäger bauen oder sich selbst vergrößern? Beides zugleich geht nicht. Wer nur ausbaut, steht ohne Schiffe da. Wer nur Schiffe baut, bleibt klein.\n\nHier bedroht dich niemand. Finde das richtige Maß.';

  @override
  String exGrowthTask(int goal) {
    return 'Erreiche auf deinen Sternen zusammen eine Produktion von $goal.';
  }

  @override
  String get exGrowthDone =>
      'Ausbau lohnt sich früh und dort, wo es ruhig ist. Schiffe brauchst du trotzdem.';

  @override
  String get exSupply => 'Nachschub';

  @override
  String get exSupplyAbout => 'Schiffe von selbst an die Front schicken';

  @override
  String get exSupplyStory =>
      'Vier Sterne gehören dir schon, aber Nova ist schwer bewacht: 60 Jäger stehen dort. Keiner deiner Sterne schafft das allein.\n\nAltair liegt Nova am nächsten. Lass alle neuen Schiffe von selbst dorthin fliegen, statt jede Runde neue Befehle zu geben.';

  @override
  String get exSupplyTask =>
      'Erobere den stark besetzten Stern Nova. Sammle dafür genug Schiffe auf Altair.';

  @override
  String get exSupplyDone =>
      'Mit „Jede Runde“ versorgen ruhige Sterne die Front, ohne dass du daran denken musst.';

  @override
  String get exFirstEnemy => 'Erster Gegner';

  @override
  String get exFirstEnemyAbout => 'Gegen einen schwachen Computer gewinnen';

  @override
  String get exFirstEnemyStory =>
      'Bisher haben die Sterne nur stillgehalten. Jetzt baut noch jemand Schiffe: Rot, drüben auf Beta. Rot hat erst einen Stern, sucht aber schon nach weiteren.\n\nDu beginnst stärker. Nutze das, solange es so ist.';

  @override
  String get exFirstEnemyTask =>
      'Besiege den roten Gegner. Er beginnt schwächer als du, baut aber auch Schiffe.';

  @override
  String get exFirstEnemyDone =>
      'Dein erster Sieg gegen einen Gegner. Ein richtiges Spiel läuft genauso, nur beginnen dort alle gleich stark.';

  @override
  String get exInFog => 'Im Nebel';

  @override
  String get exInFogAbout => 'Nebel und Radar verstehen';

  @override
  String get exInFogStory =>
      'Dichter Nebel liegt über diesem Teil der Galaxie. Deine Sterne sehen nur ihre Umgebung, und das Radar meldet fremde Flotten, aber nicht, wohin sie wollen.\n\nIrgendwo da draußen ist Rot zu Hause. Taste dich Stern für Stern vor.';

  @override
  String get exInFogTask =>
      'Irgendwo im Nebel liegt der Heimatstern des Gegners. Finde und erobere ihn.';

  @override
  String get exInFogDone =>
      'Du kommst auch ohne volle Sicht zurecht. Jetzt bist du bereit für ein richtiges Spiel.';

  @override
  String get lessonFailed =>
      'Der Angriff ist gescheitert, das gehört dazu. Verteidiger schießen häufiger. Schick beim nächsten Mal mehr Schiffe auf einmal.';

  @override
  String get lessonAttacked =>
      'Eine fremde Flotte fliegt zu einem deiner Sterne. Lass dort genug Schiffe stehen oder schick Verstärkung, sie kämpft sofort mit.';

  @override
  String get lessonRadar =>
      'Die Raute ist eine fremde Flotte auf deinem Radar. Du siehst, woher sie kam, aber nicht, wohin sie will.';

  @override
  String lessonSelect(String mouse) {
    String _temp0 = intl.Intl.selectLogic(mouse, {
      'true': 'Klicke ihn an.',
      'other': 'Tippe ihn an.',
    });
    return 'Der blaue Stern gehört dir. $_temp0 Die Zahl daneben zeigt, wie viele Schiffe dort sind.';
  }

  @override
  String lessonAim(String mouse) {
    String _temp0 = intl.Intl.selectLogic(mouse, {
      'true': 'Klicke mit der rechten Maustaste auf',
      'other': 'Tippe jetzt auf',
    });
    return 'Graue Sterne gehören niemandem. $_temp0 einen markierten Stern, um ihn als Ziel zu wählen.';
  }

  @override
  String get lessonSend =>
      'Hier siehst du, wie lange der Flug dauert und wie gut deine Chance ist. Wähle die Zahl der Schiffe und dann „Schicken“.';

  @override
  String get lessonEndRound =>
      'Der Befehl steht, und du kannst ihn noch zurücknehmen. „Runde beenden“ lässt alles geschehen.';

  @override
  String get lessonFlying =>
      'Deine Flotte ist unterwegs und kann nicht umkehren. Beende Runden, bis sie ankommt. Zu Hause kommen in jeder Runde neue Jäger dazu.';

  @override
  String get lessonTaken =>
      'Der Stern gehört jetzt dir und baut selbst Jäger. Auch von dort kannst du Flotten schicken.';

  @override
  String get lessonUpgrade =>
      'Wähle deinen Stern aus und dann „Ausbau“. Er baut dann keine Jäger, steigert aber seine Produktion.';

  @override
  String lessonCost(int until) {
    return 'Ein Ausbau dauert so viele Runden, wie die Produktion beträgt. Ab einer Produktion von $until baut der Stern danach wieder Jäger, wähle dann „Ausbau“ erneut.';
  }

  @override
  String get lessonExpand =>
      'Auch eroberte Sterne zählen mit. Mit ein paar Jägern wächst du schneller als durch Ausbau allein.';

  @override
  String get lessonTransfer =>
      'Wähle Vega aus, dann Altair als Ziel und dort „Jede Runde“. Ab jetzt fliegen alle neuen Jäger von selbst dorthin.';

  @override
  String get lessonGather =>
      'Richte das auch bei Alpha und Rigel ein. Warte auf Altair, bis die Chance gegen Nova gut ist, und greif dann mit allen zugleich an.';

  @override
  String lessonEnemy(int n) {
    return 'Verteidiger haben $n % der Feuerkraft von Angreifern. Greif also nur mit deutlich mehr Schiffen an und achte auf die Chance.';
  }

  @override
  String get lessonTogether =>
      'Flotten, die in derselben Runde ankommen, kämpfen gemeinsam. Sammle deine Schiffe an einem Stern nahe am Gegner, bevor du angreifst.';

  @override
  String get lessonFog =>
      'Du siehst nur, was im hellen Bereich um deine Sterne liegt. Bei fremden Sternen kennst du die Besatzung nicht, nur die Produktion.';

  @override
  String get lessonSight =>
      'Jeder neue Stern erweitert deine Sicht. So kommst du dem Gegner Stern für Stern näher.';

  @override
  String get lessonFound =>
      'Rot ist der Gegner. Wie viele Schiffe dort stehen, weißt du erst nach einem Kampf. Schick lieber zu viele als zu wenige.';

  @override
  String get awardsGames => 'Partien';

  @override
  String get awardsStandard => 'Nur mit den Standardregeln';

  @override
  String get awardsNote =>
      'Es zählen beendete Spiele, in denen du der einzige Mensch an diesem Gerät bist, auch online. Übungen und Missionen zählen nur für ihre eigenen Erfolge.';

  @override
  String get mdFirstStar => 'Erster Stern';

  @override
  String get mdFirstStarHint => 'Einen Stern erobert';

  @override
  String get mdFirstWin => 'Erster Sieg';

  @override
  String get mdFirstWinHint => 'Ein Spiel gewonnen';

  @override
  String get mdTenWins => 'Zehn Siege';

  @override
  String mdTenWinsHint(int n) {
    return '$n Spiele gewonnen';
  }

  @override
  String get mdHundredStars => 'Sternensammler';

  @override
  String mdHundredStarsHint(int n) {
    return 'Insgesamt $n Sterne erobert';
  }

  @override
  String get mdQuickWin => 'Blitzsieg';

  @override
  String mdQuickWinHint(int n) {
    return 'Spätestens in Runde $n gewonnen';
  }

  @override
  String get mdUnbeaten => 'Unbezwungen';

  @override
  String get mdUnbeatenHint => 'Gewonnen, ohne einen Stern zu verlieren';

  @override
  String get mdThreeRivals => 'Einer gegen drei';

  @override
  String get mdThreeRivalsHint => 'Gegen drei Gegner gewonnen';

  @override
  String get mdLargeGalaxy => 'Große Galaxie';

  @override
  String get mdLargeGalaxyHint => 'In einer großen Galaxie gewonnen';

  @override
  String get mdAllRules => 'Kennt alle Regeln';

  @override
  String get mdAllRulesHint => 'Mit Basis- und Standardregeln gewonnen';

  @override
  String get mdAllCharacters => 'Menschenkenntnis';

  @override
  String get mdAllCharactersHint =>
      'Gegen alle vier Arten von Computern gewonnen';

  @override
  String get mdHumanWin => 'Von Mensch zu Mensch';

  @override
  String get mdHumanWinHint => 'Online gegen einen Menschen gewonnen';

  @override
  String get mdFortress => 'Festungsknacker';

  @override
  String mdFortressHint(int n) {
    return 'Einen Stern mit $n Batterien erobert';
  }

  @override
  String get mdCalm => 'Ruhe bewahrt';

  @override
  String get mdCalmHint => 'Einen Aufstand niedergeschlagen';

  @override
  String get mdPartners => 'Starke Partner';

  @override
  String get mdPartnersHint => 'Gemeinsam mit dem Partner einen Stern erobert';

  @override
  String get mdBasicTraining => 'Grundausbildung';

  @override
  String get mdBasicTrainingHint => 'Alle fünf Basis-Übungen geschafft';

  @override
  String get exerciseLostPartner =>
      'Es sind nur noch zwei übrig, und damit ist das Bündnis vorbei. Beginne noch einmal und schließ dich früher einem Angriff an.';

  @override
  String get goalTogether => 'Ziel: einen Stern gemeinsam mit Grün erobern';

  @override
  String get exFortress => 'Festung';

  @override
  String get exFortressAbout => 'Mit Bombern gegen Batterien';

  @override
  String get exFortressStory =>
      'Nova ist eine Festung. Fünf Batterien umgeben den Stern und schießen auf alles, was sich nähert, noch bevor der Kampf beginnt. Jäger allein kommen kaum durch.\n\nDeine Werften können jetzt Bomber bauen. Sie sind langsam, aber genau dafür gemacht.';

  @override
  String get exFortressTask =>
      'Erobere die Festung Nova. Sie hat 5 Batterien, die gelben Punkte am Rand.';

  @override
  String get exFortressDone =>
      'Bomber räumen Batterien weg, Jäger erledigen den Rest. Selbst schützt du mit Batterien wichtige Sterne.';

  @override
  String get exLongRoad => 'Lange Wege';

  @override
  String get exLongRoadAbout => 'Müde Jäger und Zwischenhalte';

  @override
  String get exLongRoadStory =>
      'Nova liegt am anderen Ende der Karte. Wer ohne Halt dorthin fliegt, kommt müde an und kämpft schlecht.\n\nUnterwegs liegen zwei kleine Sterne. Sie bauen fast nichts, aber dort können sich deine Jäger ausruhen.';

  @override
  String get exLongRoadTask =>
      'Erobere den fernen Stern Nova. Vega und Rigel liegen auf dem Weg.';

  @override
  String get exLongRoadDone =>
      'Wer unterwegs Halt macht, kommt ausgeruht an. Sammle deine Schiffe deshalb nahe am Ziel.';

  @override
  String get exUnrest => 'Unruhe';

  @override
  String get exUnrestAbout => 'Aufstände verhindern und niederschlagen';

  @override
  String get exUnrestStory =>
      'Fast alles hier gehört dir, und Rot ist weit weg und schwach. Doch wer so stark ist, hat andere Sorgen: Auf deinen eigenen Sternen gärt es.\n\nSchickst du alle Schiffe fort, kann hinter dir ein Aufstand ausbrechen. Erobere Nova, ohne zu Hause etwas zu verlieren.';

  @override
  String get exUnrestTask =>
      'Erobere Nova und halte dabei deine fünf Sterne. Verlorene Sterne kannst du zurückholen.';

  @override
  String get exUnrestDone =>
      'Je weiter du vorn liegst, desto unruhiger wird es. Besatzungen und Batterien halten deine Sterne zusammen.';

  @override
  String get exPartners => 'Zu zweit stärker';

  @override
  String get exPartnersAbout => 'Ein Bündnis schließen und gemeinsam angreifen';

  @override
  String get exPartnersStory =>
      'Rot ist stärker als du und stärker als Grün. Allein wird es für euch beide schwer.\n\nGrün hört dir zu, Rot nicht. Biete Grün ein Bündnis an und greift einen Stern so an, dass eure Flotten in derselben Runde ankommen.';

  @override
  String get exPartnersTask =>
      'Verbünde dich mit Grün, und erobert einen Stern gemeinsam.';

  @override
  String get exPartnersDone =>
      'Gemeinsam schafft ihr, was allein zu schwer ist. Denk aber daran: Gewinnen kann am Ende nur einer.';

  @override
  String get lessonRising =>
      'Ein Aufstand! Mit genug Besatzung ist er schnell vorbei. Einen verlorenen Stern kannst du zurückerobern, danach bleibt er lange ruhig.';

  @override
  String lessonBatteries(int n) {
    return 'Jede Batterie schießt vor dem Kampf bis zu $n Jäger jeder Flotte ab. Nur mit Jägern wird es teuer.';
  }

  @override
  String lessonBombers(int n) {
    return 'Je $n Bomber zerstören eine Batterie, bevor sie schießt. Wähle einen deiner Sterne aus und dann „Bomber“.';
  }

  @override
  String get lessonMixed =>
      'Die ersten Bomber sind da. Schick sie zusammen mit vielen Jägern. Die Flotte fliegt dann so langsam wie die Bomber, kommt aber gemeinsam an.';

  @override
  String lessonTired(int from, int n, int min) {
    return 'Nova ist weit weg. Ab der $from. Runde im Flug verlieren Jäger je Runde $n % Kampfkraft, höchstens bis auf $min %.';
  }

  @override
  String get lessonStopover =>
      'Erobere zuerst Vega und dann Rigel. Von dort ist der Weg nach Nova kurz.';

  @override
  String get lessonRested =>
      'Auf einem eigenen Stern ruhen sich Jäger sofort aus. Mit „Jede Runde“ sammelst du sie Stern für Stern weiter vorn.';

  @override
  String get lessonDanger =>
      'Du bist viel stärker als Rot. Dann können sich deine Sterne erheben. Wie groß die Gefahr ist, steht an jedem Stern.';

  @override
  String lessonBattery(int n) {
    return 'Jede Batterie senkt die Gefahr, mit $n Batterien ist ein Stern sicher. Wähle einen Stern aus und dann „Batterie“.';
  }

  @override
  String lessonGarrison(int n) {
    return 'Es erheben sich $n-mal so viele Jäger, wie der Stern produziert. Lass mehr als das stehen, wenn du Nova angreifst. Dein Heimatstern bleibt immer ruhig.';
  }

  @override
  String get lessonOffer =>
      'Rot ist stärker als du und stärker als Grün. Wähle oben den Händedruck und biete Grün, Computer 2, ein Bündnis mit geteilter Sicht an.';

  @override
  String get lessonOffered =>
      'Dein Angebot geht am Ende der Runde raus. Halte deine Sterne, bis Grün antwortet.';

  @override
  String get lessonAllied =>
      'Ihr seid verbündet und greift euch nicht an. Sammle Schiffe auf Vega, von dort erreichst du Altair und Nova in einer Runde.';

  @override
  String get lessonJoint =>
      'Achte auf die grünen Flotten. Fliegt eine zu einem Stern, den ihr noch nicht habt, schick deine so los, dass sie in derselben Runde ankommt.';

  @override
  String get mdAllTraining => 'Ausgelernt';

  @override
  String mdAllTrainingHint(int n) {
    return 'Alle $n Übungen geschafft';
  }

  @override
  String get settingsSound => 'Ton';

  @override
  String get sound => 'Ton';

  @override
  String get soundEffects => 'Geräusche';

  @override
  String get ambience => 'Umgebung';

  @override
  String get ambienceHint =>
      'Leise Klänge während der Partie. Ist ein Stern groß in der Mitte, hört man, woran er arbeitet.';

  @override
  String get volume => 'Lautstärke';

  @override
  String get titleMusic => 'Musik auf der Startseite';

  @override
  String get playAgain => 'Noch einmal';

  @override
  String get result => 'Ergebnis';

  @override
  String get productionByRound => 'Produktion je Runde';

  @override
  String turningPoint(int n, String name) {
    return 'Produktion je Runde. Am meisten produzierte ab Runde $n dauerhaft: $name.';
  }

  @override
  String get statTaken => 'Erobert';

  @override
  String get statLost => 'Verloren';

  @override
  String get statFortresses => 'Erobert mit voller Zahl an Batterien';

  @override
  String get statTogether => 'Gemeinsam mit Verbündeten erobert';

  @override
  String get statCalmed => 'Aufstände niedergeschlagen';

  @override
  String get statBattles => 'Kämpfe';

  @override
  String get statAttacksWon => 'Angriffe gewonnen';

  @override
  String get statAttacksLost => 'Angriffe verloren';

  @override
  String get statDefencesWon => 'Verteidigungen gewonnen';

  @override
  String get statDefencesLost => 'Verteidigungen verloren';

  @override
  String get statBuilt => 'Gebaut';

  @override
  String get statShipsLost => 'Verloren';

  @override
  String get statDestroyed => 'Gegnerische zerstört';

  @override
  String get statsOwnOnly =>
      'Das Spiel läuft noch. Die Zahlen der anderen siehst du nach dem Ende.';

  @override
  String get shipCost => 'Kosten';

  @override
  String get shipAttack => 'Angriff';

  @override
  String get shipDefence => 'Verteidigung';

  @override
  String get shipSpeed => 'Tempo';

  @override
  String get picGoal =>
      'Drei Reiche, dazwischen ein freier Stern. Du bist Blau. Je größer ein Stern, desto mehr produziert er.';

  @override
  String get picRound =>
      '1 Flotte startet, 2 Stern produziert, 3 Aufstand, 4 Flotte kommt an und kämpft';

  @override
  String get picRoundBasic =>
      '1 Flotte startet, 2 Stern produziert, 3 Flotte kommt an und kämpft';

  @override
  String get picControls => '1 Eigenen Stern wählen, 2 Ziel wählen';

  @override
  String get picProduction =>
      'Der weiße Ring zeigt, wie weit der Ausbau ist. Jeder gelbe Punkt ist eine Batterie.';

  @override
  String get picProductionBasic =>
      'Der weiße Ring zeigt, wie weit der Ausbau ist.';

  @override
  String get picFleets =>
      '„18 · 2“ heißt: 18 Schiffe, noch 2 Runden. Gepunktet ist ein Auftrag für jede Runde.';

  @override
  String picBattle(int sent, int there, int chance) {
    return '$sent Jäger gegen $there: Chance $chance % bei mittlerer Verteidigung.';
  }

  @override
  String picBombers(int many, int low, int fighters, int bombers, int high) {
    return 'Gegen diesen Stern: $many Jäger haben eine Chance von $low %. $fighters Jäger und $bombers Bomber kosten gleich viel und schaffen $high %.';
  }

  @override
  String get picFog =>
      'Hell ist, was Sol sieht. Die Raute ist eine fremde Flotte. An Mira erinnerst du dich nur.';

  @override
  String get picUprisings =>
      'Rigel hat sich erhoben und ist jetzt neutral. Vega ist mit 5 Batterien sicher.';

  @override
  String get picPacts =>
      'Blau und Grün sind verbündet. Ihre Flotten kommen gemeinsam an und kämpfen zusammen.';

  @override
  String get careerRivals => 'Mit diesen Gegnern';

  @override
  String get careerDeeds => 'Im Weltraum';

  @override
  String get careerStars => 'Eroberte Sterne';

  @override
  String get careerFights => 'Gewonnene Kämpfe';

  @override
  String get careerDestroyed => 'Zerstörte Schiffe';

  @override
  String get computerAny => 'Computer in Online-Spielen';

  @override
  String computerKind(String kind) {
    return 'Computer: $kind';
  }

  @override
  String get campaign => 'Kampagne';

  @override
  String get campaignsIntro =>
      'Zusammenhängende Missionen mit einer Geschichte, allein gegen Computer.';

  @override
  String get campaignAbout =>
      'Eins nach dem anderen erlöschen im Bund von Mira die Leuchtfeuer. Finde heraus, wer dahintersteckt.';

  @override
  String get campaignTitle => 'Die stillen Sterne';

  @override
  String get campaignIntro =>
      'Eins nach dem anderen erlöschen im Bund von Mira die Leuchtfeuer. Eine Geschichte in sieben Missionen mit den Standardregeln. Jede beginnt mit ihrer eigenen Aufstellung, und die nächste öffnet sich, sobald die vorige geschafft ist.';

  @override
  String get campaignHint =>
      'Zusatzziele bleiben geschafft und lassen sich auch nacheinander sammeln. Gibt es den Gegner nicht mehr, ist das Ziel immer erreicht.';

  @override
  String get campaignDone =>
      'Die Kampagne ist geschafft. Alle Leuchtfeuer brennen wieder.';

  @override
  String get toCampaign => 'Zur Kampagne';

  @override
  String missionN(int n, String name) {
    return 'Mission $n: $name';
  }

  @override
  String get missionLocked => 'Erst die vorige Mission schaffen';

  @override
  String missionExtras(int n, int all) {
    return 'Zusatzziele: $n von $all';
  }

  @override
  String missionWonOn(String level) {
    return 'Geschafft auf: $level';
  }

  @override
  String get missionWon => 'Mission erfüllt';

  @override
  String get missionFailed => 'Mission gescheitert';

  @override
  String get missionLate =>
      'Die Zeit ist um. Versuch es noch einmal, vielleicht auf einem direkteren Weg oder in einer leichteren Stufe.';

  @override
  String missionFallen(String name) {
    return '$name ist gefallen. Versuch es noch einmal und zieh dort früher Schiffe zusammen.';
  }

  @override
  String get missionNext => 'Nächste Mission';

  @override
  String get missionOrders => 'Auftrag';

  @override
  String missionLimit(int n) {
    return 'Höchstens $n Runden';
  }

  @override
  String roundsLeft(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'noch $n Runden',
      one: 'letzte Runde',
    );
    return '$_temp0';
  }

  @override
  String missionHoldTime(int n) {
    return '$n Runden durchhalten';
  }

  @override
  String get levelEasy => 'Leicht';

  @override
  String get levelNormal => 'Normal';

  @override
  String get levelHard => 'Schwer';

  @override
  String goalHold(String name) {
    return 'Ziel: $name halten';
  }

  @override
  String goalFree(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Ziel: noch $n Sterne befreien',
      one: 'Ziel: noch 1 Stern befreien',
    );
    return '$_temp0';
  }

  @override
  String goalTopple(String name) {
    return 'Ziel: $name besiegen';
  }

  @override
  String bonusWithin(int n) {
    return 'In höchstens $n Runden geschafft';
  }

  @override
  String get bonusLoseNone => 'Keinen Stern verloren';

  @override
  String bonusOwnToo(String names) {
    return '$names gehören am Ende dir';
  }

  @override
  String bonusFewLosses(int n) {
    return 'Höchstens $n Schiffe verloren';
  }

  @override
  String bonusDestroy(int n) {
    return 'Mindestens $n Schiffe zerstört';
  }

  @override
  String get bonusTogether => 'Einen Stern gemeinsam mit Oriel erobert';

  @override
  String get bonusSpare => 'Oriel ist am Ende noch dabei';

  @override
  String namesAnd(String first, String last) {
    return '$first und $last';
  }

  @override
  String get mdCampaign => 'Die Lichter brennen';

  @override
  String mdCampaignHint(int n) {
    return 'Alle $n Missionen der Kampagne geschafft';
  }

  @override
  String get mdCampaignAll => 'Nichts ausgelassen';

  @override
  String mdCampaignAllHint(int n) {
    return 'Alle $n Zusatzziele der Kampagne geschafft';
  }

  @override
  String get msSilence => 'Kein Signal';

  @override
  String get msSilenceAbout => 'Nachsehen, was im Nebel geschehen ist';

  @override
  String get msSilenceBefore =>
      'An jedem Stern im Bund von Mira brennt ein Leuchtfeuer, seit Generationen. Vor drei Tagen ist das von Tarn erloschen, heute Nacht das von Esk. Niemand antwortet.\n\nFlieg hin und sieh nach, was dort geschehen ist.';

  @override
  String get msSilenceGoal => 'Hol Tarn und Esk zurück.';

  @override
  String get msSilenceAfter =>
      'Die Leuchtfeuer von Tarn und Esk brennen wieder. Die Fremden nennen sich Korvath. In ihren Karten ist noch ein Stern durchgestrichen: Brigg.';

  @override
  String get msBrigg => 'Haltet Brigg';

  @override
  String get msBriggAbout => 'Ein Stern gegen zwei Flotten';

  @override
  String get msBriggBefore =>
      'Brigg ist das Tor zum Bund, und Korvath kommt von zwei Seiten. Eine Hilfsflotte ist unterwegs, aber noch weit entfernt.\n\nBau Batterien, zieh deine Schiffe zusammen und halte durch.';

  @override
  String msBriggGoal(int n) {
    return 'Halte Brigg $n Runden lang. Fällt der Stern, ist alles verloren.';
  }

  @override
  String get msBriggAfter =>
      'Brigg steht. Aus aufgefangenen Funksprüchen ist jetzt klar, woher die Schiffe kommen: aus einer Werft weit draußen, hinter der Leere.';

  @override
  String get msPassage => 'Hinter der Leere';

  @override
  String get msPassageAbout => 'Ein weiter Weg und wenig Zeit';

  @override
  String get msPassageBefore =>
      'Zwischen Brigg und der Werft liegt fast nichts, nur ein paar karge Sterne. Wer den Weg ohne Halt fliegt, kommt müde an.\n\nKorvath rechnet nicht mit dir. Nimm Holm, den Stern vor der Werft, bevor sich das ändert.';

  @override
  String get msPassageGoal => 'Erobere Holm.';

  @override
  String get msPassageAfter =>
      'Mit Holm fällt auch die Werft. In ihren Lagern liegt kein Erz, sondern Getreide, von besetzten Sternen zusammengetragen. Dort hungern die Menschen.';

  @override
  String get msHunger => 'Leere Speicher';

  @override
  String get msHungerAbout => 'Wachsen, ohne dass es zu Hause gärt';

  @override
  String get msHungerBefore =>
      'Korvath ist hier fern und schwach. Aber die Speicher der befreiten Sterne sind leer, und wer hungert, fragt nicht, welche Flagge oben weht. Überall gärt es.\n\nBring genug zusammen, um alle zu versorgen, und lass genug Besatzung zurück.';

  @override
  String msHungerGoal(int n) {
    return 'Bring deine Sterne zusammen auf eine Produktion von $n.';
  }

  @override
  String get msHungerAfter =>
      'Die Speicher füllen sich, und das spricht sich herum. Von Oriel, dem Volk der Händler, kommt ein Schiff mit einer weißen Lampe am Bug.';

  @override
  String get msOriel => 'Die weiße Lampe';

  @override
  String get msOrielAbout => 'Zu zweit gegen Korvath';

  @override
  String get msOrielBefore =>
      'Oriel hat bisher mit allen gehandelt und mit niemandem gekämpft. Jetzt stehen Korvaths Schiffe auch vor Oriels Tür.\n\nBiete oben beim Händedruck ein Bündnis an. Allein wird es für euch beide schwer.';

  @override
  String get msOrielGoal =>
      'Vertreibt Korvath aus Anker, Vell und Grat. Es zählt auch, was Oriel erobert.';

  @override
  String get msOrielAfter =>
      'In Oriel kennt man Korvath besser, als vielen lieb ist. Ihre Sonne stirbt, heißt es. Der Weg dorthin führt durch Skarn.';

  @override
  String get msSkarn => 'Der Ring von Skarn';

  @override
  String get msSkarnAbout => 'Mit Bombern durch zwei Riegel';

  @override
  String get msSkarnBefore =>
      'Skarn ist eine Festung, und davor liegen Wall und Zinne wie zwei Riegel. So viele Batterien hat noch niemand überwunden.\n\nOhne Bomber kommst du hier nicht durch. Nimm erst einen der Riegel und dann Skarn.';

  @override
  String get msSkarnGoal => 'Erobere Skarn.';

  @override
  String get msSkarnAfter =>
      'In Skarn hängt eine Karte mit allen Leuchtfeuern des Bundes. Korvath hat sie nicht gelöscht, um euch zu blenden. Sie haben die Energie gebraucht.';

  @override
  String get msNightfall => 'Nachtfall';

  @override
  String get msNightfallAbout => 'Das letzte Licht von Korvath';

  @override
  String get msNightfallBefore =>
      'Korvaths Sonne ist fast erloschen. Ihre Welten frieren, und ihre Flotte nimmt sich, was sie zum Überleben braucht. Auf deine Angebote hat niemand geantwortet.\n\nBeende den Krieg, gemeinsam mit Oriel. Erst danach lässt sich helfen.';

  @override
  String get msNightfallGoal =>
      'Besiege Korvath, bis ihm kein Stern mehr gehört.';

  @override
  String get msNightfallAfter =>
      'Korvath legt die Waffen nieder. Noch am selben Abend landen die ersten Schiffe, mit Getreide, Decken und Platz für alle.\n\nEin Jahr später brennen im Bund von Mira wieder alle Leuchtfeuer. Über Nachtfall brennt ein neues.';
}
