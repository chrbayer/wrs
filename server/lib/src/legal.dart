import 'dart:convert';

import 'package:turn_frame_server/turn_frame_server.dart';
import 'package:wrs_protocol/wrs_protocol.dart';

import 'store.dart';

/// Who runs the server. Kept out of the source, as everybody can run one.
class Operator {
  const Operator(this.lines, this.email, {this.logDays});

  /// Name and postal address.
  final List<String> lines;
  final String email;

  /// How long the web server in front keeps its log, if that is known.
  final int? logDays;
}

/// What the pages say has to be true: whoever changes what is stored has to
/// change them too.
LegalPage imprint(Operator operator, {required bool german}) {
  final address = operator.lines.join('\n');
  return german
      ? LegalPage('Impressum', [
          (title: 'Angaben gemäß § 5 DDG', text: address),
          (title: 'Kontakt', text: 'E-Mail: ${operator.email}'),
        ])
      : LegalPage('Legal notice', [
          (title: 'Operator of this server', text: address),
          (title: 'Contact', text: 'Email: ${operator.email}'),
        ]);
}

LegalPage privacy(Operator operator, {required bool german}) {
  final contact = '${operator.lines.join('\n')}\nE-Mail: ${operator.email}';
  final days = operator.logDays;
  const lobby = Store.keepLobby, over = Store.keepFinished;
  const running = Store.keepRunning;
  return german
      ? LegalPage('Datenschutzerklärung', [
          (title: 'Verantwortlich', text: contact),
          (
            title: 'Kurz gesagt',
            text:
                'Es gibt keine Anmeldung, keine Werbung, keine Auswertung '
                'deines Verhaltens und keine Cookies. Wer allein oder an einem '
                'Gerät spielt, überträgt keine Spieldaten an diesen Server.',
          ),
          (
            title: 'Aufruf des Servers',
            text:
                'Bei jeder Verbindung werden technisch bedingt deine '
                'IP-Adresse, der Zeitpunkt, die aufgerufene Adresse und '
                'Angaben zu Browser oder App verarbeitet. Das ist nötig, um '
                'die Inhalte auszuliefern und den Betrieb zu sichern (Art. 6 '
                'Abs. 1 Buchst. f DSGVO). Diese Angaben können in einem '
                'Protokoll des Webservers stehen. ${days == null ? 'Es wird nur so lange aufbewahrt, wie es für den sicheren '
                          'Betrieb nötig ist.' : 'Es wird nach spätestens $days Tagen gelöscht.'}\n\n'
                'Zum Schutz vor Missbrauch merkt sich der Spielserver '
                'IP-Adressen bis zu ${Limiter.longest.inHours + 1} Stunden '
                'im Arbeitsspeicher, um zu viele neue Partien oder '
                'Fehlversuche zu erkennen.',
          ),
          (
            title: 'Online-Partien',
            text:
                'Für eine Online-Partie speichert der Server den Namen, den du '
                'eingibst, die Einstellungen und den Stand der Partie, deine '
                'geplanten Befehle und den Zeitpunkt der letzten Änderung. Du kannst einen erfundenen Namen '
                'verwenden. Deine Mitspieler sehen ihn, ob du gerade '
                'verbunden bist, und deine Züge, soweit die Regeln es '
                'erlauben. Ohne diese '
                'Daten ist das Spiel über den Server nicht möglich (Art. 6 '
                'Abs. 1 Buchst. b DSGVO).\n\n'
                'Machst du eine Partie für alle sichtbar, steht sie bis zum '
                'Start in einer Liste, die jeder abrufen kann. Darin stehen '
                'nur ihre Einstellungen und freien Plätze, keine Namen. Wer '
                'beitritt, sieht die Namen.\n\n'
                'Unberührte Partien werden automatisch gelöscht: wartende '
                'nach $lobby, beendete nach $over und laufende nach $running '
                'Tagen. Auf Wunsch löschen wir eine Partie früher. In '
                'Sicherungskopien können Daten etwas länger stehen.',
          ),
          (
            title: 'Benachrichtigungen',
            text:
                'Nutzt du in der Android-App einen UnifiedPush-Dienst deiner '
                'Wahl, speichert der Server zu deinem Platz im Spiel dessen '
                'Zustelladresse. Beginnt das Spiel oder eine neue Runde oder '
                'tritt jemand deinem Spiel bei, schickt er dorthin ein Signal '
                'ohne Namen und Spieldaten. Für den Dienst gelten dessen '
                'eigene Bestimmungen.',
          ),
          (
            title: 'Auf deinem Gerät',
            text:
                'Einstellungen, gespeicherte Spiele und die Zugänge zu deinen '
                'Online-Partien liegen im Speicher der App oder des Browsers. '
                'Das ist für das Spiel unbedingt nötig (§ 25 Abs. 2 Nr. 2 '
                'TDDDG). Du kannst sie dort jederzeit löschen.',
          ),
          (
            title: 'Weitergabe',
            text:
                'Daten werden nicht verkauft und nur an die genannten '
                'Mitspieler und den von dir gewählten Push-Dienst übertragen. '
                'Schriften und alle anderen Teile der Web-Version kommen von '
                'diesem Server.',
          ),
          (
            title: 'Deine Rechte',
            text:
                'Du hast das Recht auf Auskunft, Berichtigung, Löschung, '
                'Einschränkung der Verarbeitung und Übertragbarkeit deiner '
                'Daten und kannst der Verarbeitung nach Art. 6 Abs. 1 '
                'Buchst. f DSGVO widersprechen. Schreib dazu an '
                '${operator.email}. Da es keine Konten gibt, brauchen wir '
                'Angaben, mit denen sich die Partie finden lässt, etwa die '
                'Spielernamen und den Zeitraum. Du kannst dich außerdem bei '
                'einer Datenschutz-Aufsichtsbehörde beschweren.',
          ),
        ])
      : LegalPage('Privacy policy', [
          (
            title: 'Controller',
            text: contact.replaceFirst('\nE-Mail:', '\nEmail:'),
          ),
          (
            title: 'In short',
            text:
                'There are no accounts, no advertising, no tracking and no '
                'cookies. If you play alone or on one device, no game data is '
                'sent to this server.',
          ),
          (
            title: 'Connecting to the server',
            text:
                'Every connection necessarily involves your IP address, the '
                'time, the address requested and details of your browser or '
                'app. This is needed to deliver the content and to keep the '
                'service secure (Art. 6(1)(f) GDPR). These details may be '
                'written to a log of the web server. ${days == null ? 'It is kept only as long as secure operation requires.' : 'It is deleted after $days days at the latest.'}\n\n'
                'To prevent abuse, the game server remembers IP addresses in '
                'memory for up to ${Limiter.longest.inHours + 1} hours, in '
                'order to notice too many new games or failed attempts.',
          ),
          (
            title: 'Online games',
            text:
                'For an online game the server stores the name you enter, the '
                'settings and state of the game, the orders you have planned '
                'and the time of the last change. You may use a made-up '
                'name. The other players see it, whether you are connected, '
                'and your moves as far as the rules allow. Playing through the server '
                'is not possible without this data (Art. 6(1)(b) GDPR).\n\n'
                'If you make a game visible to everyone, it is in a list that '
                'anybody can fetch until it starts. The list only has its '
                'settings and free seats, no names. Those who join see the '
                'names.\n\n'
                'Games nobody touches are deleted automatically: waiting ones '
                'after $lobby, finished ones after $over and running ones '
                'after $running days. We delete a game earlier on request. '
                'Backups may hold data a little longer.',
          ),
          (
            title: 'Notifications',
            text:
                'If you use a UnifiedPush service of your choice in the '
                'Android app, the server stores its delivery address with '
                'your seat in the game. When the game or a new round begins, '
                'or somebody joins your game, the server sends a signal there '
                'without names or game data. The service has terms of its '
                'own.',
          ),
          (
            title: 'On your device',
            text:
                'Settings, saved games and the access to your online games are '
                'kept in the storage of the app or browser. The game cannot '
                'work without this (section 25(2) no. 2 TDDDG). You can '
                'delete them there at any time.',
          ),
          (
            title: 'Recipients',
            text:
                'Data is not sold, and is only passed on to the other players, '
                'as described above. Fonts and '
                'all other parts of the web version come from this server.',
          ),
          (
            title: 'Your rights',
            text:
                'You have the right to access, rectification, erasure, '
                'restriction of processing and portability of your data, and '
                'may object to processing based on Art. 6(1)(f) GDPR. Write to '
                '${operator.email}. As there are no accounts, we need details '
                'to find the game, such as the names of the players and the '
                'period. You may also complain to a data protection '
                'authority.',
          ),
        ]);
}

/// For browsers, also without scripts: German first, then English.
String legalHtml(LegalPage german, LegalPage english) {
  String text(String s) => const HtmlEscape().convert(s);
  String part(LegalPage page, String language) =>
      '<article lang="$language"><h1>${text(page.title)}</h1>'
      '${[for (final s in page.sections) '<h2>${text(s.title)}</h2>'
            '<p>${text(s.text).replaceAll('\n', '<br>')}</p>'].join()}'
      '</article>';
  return '<!DOCTYPE html><html lang="de"><head><meta charset="utf-8">'
      '<meta name="viewport" content="width=device-width, initial-scale=1">'
      '<title>${text(german.title)} – Weltraumschlacht</title><style>'
      'body{font:1rem/1.5 system-ui,sans-serif;max-width:42rem;margin:auto;'
      'padding:1rem;background:#0d1422;color:#e3e8f0}'
      'h2{font-size:1.1rem;margin-bottom:0}p{margin-top:.25rem}'
      'article+article{border-top:1px solid;margin-top:2rem}a{color:inherit}'
      '</style></head><body><nav><a href="/">Weltraumschlacht</a> · '
      '<a href="/impressum">Impressum</a> · '
      '<a href="/datenschutz">Datenschutz</a></nav>'
      '${part(german, 'de')}${part(english, 'en')}</body></html>';
}
