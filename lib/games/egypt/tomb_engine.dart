import 'dart:math';

import '../../core/phrase.dart';

enum TombTap { added, solved, wrong, ignored }

/// Regole della tomba del faraone, senza grafica.
class TombEngine {
  TombEngine(
      {required List<Enigma> enigmas, required this.level, Random? random})
      : assert(enigmas.isNotEmpty),
        _random = random ?? Random() {
    // Un enigma a caso per ogni stanza, cosi' le partite cambiano.
    final rooms = enigmas.map((e) => e.room).toSet().toList()..sort();
    path = [
      for (final room in rooms) _pick(enigmas.where((e) => e.room == room)),
    ];
    _enter();
  }

  static const startingTorches = 4;
  static const roomPoints = 100;
  static const torchPoints = 25;
  static const mistakeCost = 25;

  /// Costo del primo aiuto (parole difficili) e del secondo (traduzione).
  static const helpCosts = [15, 25];

  final Level level;
  final Random _random;
  late final List<Enigma> path;

  int _index = 0;
  int score = 0;
  int torches = startingTorches;
  int helps = 0;
  int _roomMistakes = 0;
  bool solved = false;
  final List<Enigma> mistakes = [];

  List<String> tiles = const [];

  /// Posizioni delle tessere toccate finora.
  final List<int> picked = [];

  Enigma get enigma => path[_index];
  int get roomNumber => _index + 1;
  bool get isLost => torches == 0;
  bool get isEscaped => solved && _index == path.length - 1;
  bool get canUndo => picked.isNotEmpty && !solved;
  List<String> get pickedTiles => [for (final i in picked) tiles[i]];

  Enigma _pick(Iterable<Enigma> options) =>
      options.elementAt(_random.nextInt(options.length));

  void _enter() {
    solved = false;
    helps = 0;
    _roomMistakes = 0;
    picked.clear();
    tiles = [...enigma.tiles];
    if (enigma.kind == EnigmaKind.code) return;
    // La soluzione non deve essere gia' scritta in ordine.
    do {
      tiles.shuffle(_random);
    } while (enigma.answer.length > 1 &&
        _equal(tiles.take(enigma.answer.length).toList(), enigma.answer));
  }

  static bool _equal(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  bool isUsed(int index) =>
      enigma.kind != EnigmaKind.code && picked.contains(index);

  /// La risposta si controlla da sola quando e' lunga quanto serve.
  TombTap tap(int index) {
    if (solved || isLost || isUsed(index)) return TombTap.ignored;
    picked.add(index);
    if (picked.length < enigma.answer.length) return TombTap.added;
    if (_equal(pickedTiles, enigma.answer)) {
      solved = true;
      var points = roomPoints - mistakeCost * _roomMistakes;
      for (var i = 0; i < helps; i++) {
        points -= helpCosts[i];
      }
      score += max(10, points);
      if (isEscaped) score += torchPoints * torches;
      return TombTap.solved;
    }
    picked.clear();
    torches--;
    _roomMistakes++;
    if (!mistakes.contains(enigma)) mistakes.add(enigma);
    return TombTap.wrong;
  }

  void undo() {
    if (canUndo) picked.removeLast();
  }

  void help() {
    if (!solved && helps < helpCosts.length) helps++;
  }

  void nextRoom() {
    if (!solved || isEscaped) return;
    _index++;
    _enter();
  }
}
