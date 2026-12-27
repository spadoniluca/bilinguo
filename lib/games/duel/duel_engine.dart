import 'dart:math';

import '../../core/phrase.dart';

enum DuelTap { right, wrong, ignored }

/// Regole della sfida a due, senza grafica. I giocatori sono 0 e 1.
class DuelEngine {
  DuelEngine(
      {required List<Picture> pictures, required this.level, Random? random})
      : assert(pictures.isNotEmpty),
        _pictures = pictures,
        _random = random ?? Random();

  static const pointsToWin = 5;

  /// Punti per il salvadanaio a ogni immagine indovinata, da chiunque.
  static const rewardPoints = 10;

  /// Dopo questo tempo la manche finisce senza punti.
  static const roundTime = Duration(seconds: 12);

  final Level level;
  final List<Picture> _pictures;
  final Random _random;
  final List<Picture> _deck = [];

  final List<int> scores = [0, 0];

  /// Chi ha sbagliato aspetta la frase dopo.
  final List<bool> blocked = [false, false];

  late Picture picture;

  /// Le stesse immagini per tutti e due, in ordine diverso: cosi' non serve
  /// guardare dove tocca l'altro.
  List<List<String>> options = const [[], []];

  int? roundWinner;
  bool roundOver = true;

  int? get winner {
    final i = scores.indexWhere((s) => s >= pointsToWin);
    return i < 0 ? null : i;
  }

  int get reward => (scores[0] + scores[1]) * rewardPoints;

  void next() {
    if (_deck.isEmpty) _deck.addAll([..._pictures]..shuffle(_random));
    picture = _deck.removeLast();
    final others = _pictures
        .where((p) => p.topic == picture.topic && p.emoji != picture.emoji)
        .map((p) => p.emoji)
        .toSet()
        .toList()
      ..shuffle(_random);
    final choices = [
      picture.emoji,
      ...others.take(PhraseBook.pictureChoices - 1),
    ];
    options = [
      for (var i = 0; i < 2; i++) [...choices]..shuffle(_random),
    ];
    blocked.fillRange(0, 2, false);
    roundWinner = null;
    roundOver = false;
  }

  DuelTap tap(int player, String emoji) {
    if (roundOver || blocked[player]) return DuelTap.ignored;
    if (emoji == picture.emoji) {
      scores[player]++;
      roundWinner = player;
      roundOver = true;
      return DuelTap.right;
    }
    blocked[player] = true;
    if (blocked.every((b) => b)) roundOver = true;
    return DuelTap.wrong;
  }

  void timeUp() => roundOver = true;
}
