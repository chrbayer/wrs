import 'dart:convert';

import 'package:wrs_core/wrs_core.dart';

import 'computer_player.dart';

/// A turn in which a language model decides where to attack and how to behave.
/// It only chooses from what is possible; all amounts and everything else come
/// from the computer player. How the question gets to a model and back is not
/// known here.
class AdvisedTurn {
  AdvisedTurn(this.view) : options = attackOptions(view);

  final PlayerView view;
  final List<AttackOption> options;

  /// The same in every round, so that a server can keep it.
  static const system =
      '''
You play a strategy game in space against others. Take stars, as each builds ships every round according to its rate. Whoever controls most of the total rate or is the only one left wins.
Rules that matter:
- Attackers need clearly more ships than defenders. Each battery shoots down ${Rules.batteryKills} fighters of an attack, but every ${Rules.bombersPerBattery} bombers destroy one before it shoots. The chances already include this.
- Ships that leave a star no longer defend it.
- Neutral stars do not attack and do not grow. Taking them early is the best way to grow.
- Players who are much stronger than the average suffer from uprisings.
You get numbered attacks with their chance to win. Choose the ones to carry out, most important first. If two use the same star, only the first counts for it. You may choose none. Attacks above 85 % on neutral stars are mostly right.
Also choose a stance for production and the movement of the other ships:
- balanced
- rush: ships instead of upgrades
- fortress: many batteries at the border
- economy: upgrades first
Answer only with JSON: {"thought": "one short sentence", "stance": "balanced", "attacks": [1, 2]}''';

  /// What the answer has to look like.
  static final Map<String, Object> schema = {
    'type': 'object',
    'properties': {
      'thought': {'type': 'string', 'maxLength': 200},
      'stance': {
        'type': 'string',
        'enum': [for (final c in Character.values) c.name],
      },
      'attacks': {
        'type': 'array',
        'items': {'type': 'integer'},
        'maxItems': 12,
      },
    },
    'required': ['thought', 'stance', 'attacks'],
    'additionalProperties': false,
  };

  String get question {
    String who(int? owner) => owner == null
        ? 'neutral'
        : owner == view.partner
        ? 'ally'
        : 'player $owner';
    final goal = view.config.victory.sharePercent;
    final lines = [
      'Round ${view.round}. Goal: ${goal == null ? 'be the only one left' : '$goal % of the total rate'}.',
      'You: ${view.ownStars.length} stars, rate ${view.ownRate} of '
          '${view.totalRate} in total, ${view.ownShips} ships.',
      for (var p = 0; p < view.alive.length; p++)
        if (p != view.player)
          if (view.alive[p])
            '${who(p)}: at least '
                '${view.stars.values.where((s) => s.owner == p).length} stars, '
                'rate ${view.stars.values.fold(0, (sum, s) => s.owner == p ? sum + s.rate : sum)}'
          else
            '${who(p)}: out',
      if (view.blips.isNotEmpty)
        'Radar: ${[for (final b in view.blips) '${b.size.from}+ ships of ${who(b.owner)}'].join(', ')}',
      '',
      'Your stars:',
      for (final s in view.ownStars)
        '${s.name}: rate ${s.rate}, ${s.force!.total} ships, '
            '${s.batteries} batteries${_danger(s)}',
      '',
      options.isEmpty ? 'No attack is possible now.' : 'Attacks:',
      for (final (i, o) in options.indexed)
        '${i + 1}. ${o.target.name} (${who(o.target.owner)}, rate '
            '${o.target.rate}, about ${o.guess} defenders): send '
            '${o.force.total} from '
            '${[for (final s in o.from.keys) s.name].join(', ')}, '
            '${o.rounds} rounds, chance ${o.chance} %',
    ];
    return lines.join('\n');
  }

  String _danger(StarView star) {
    final near = view.stars.values.any(
      (o) =>
          o.owner != null &&
          o.owner != view.player &&
          o.owner != view.partner &&
          star.distanceSquared(o) <= Rules.sight * Rules.sight,
    );
    return near ? ', next to an enemy' : '';
  }

  /// For any server that speaks the language of OpenAI, such as llama-server
  /// or Ollama. Goes to `/v1/chat/completions`.
  Map<String, Object> request({String model = ''}) => {
    if (model.isNotEmpty) 'model': model,
    'messages': [
      {'role': 'system', 'content': system},
      {'role': 'user', 'content': question},
    ],
    'temperature': 0.6,
    'max_tokens': 400,
    'response_format': {
      'type': 'json_schema',
      'json_schema': {'name': 'turn', 'strict': true, 'schema': schema},
    },
    // Thinking takes long and did not make the play any better.
    'chat_template_kwargs': {'enable_thinking': false},
  };

  /// The text in the reply of such a server.
  static String answerIn(String body) {
    if (jsonDecode(body) case {
      'choices': [{'message': {'content': final String text}}, ...],
    }) {
      return text;
    }
    throw FormatException('Not the reply of a language model', body);
  }

  /// Throws a [FormatException] if the answer is of no use.
  List<Command> commands(String answer) {
    if (_firstObject(answer) case {
      'stance': final String stance,
      'attacks': final List<dynamic> attacks,
    }) {
      final character = Character.values.asNameMap()[stance];
      if (character == null) throw FormatException('Unknown stance', stance);
      return commandsWith(view, character.tactic, [
        for (final n in attacks.toSet())
          if (n is int && n > 0 && n <= options.length) options[n - 1],
      ]);
    }
    throw FormatException('No orders', answer);
  }

  /// Models like to think aloud before they answer.
  static Map<String, dynamic>? _firstObject(String text) {
    final start = text.indexOf('{', text.lastIndexOf('</think>') + 1);
    final end = text.lastIndexOf('}');
    if (start < 0 || end < start) return null;
    return switch (jsonDecode(text.substring(start, end + 1))) {
      final Map<String, dynamic> object => object,
      _ => null,
    };
  }
}
