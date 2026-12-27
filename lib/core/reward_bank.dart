import 'dart:math';

import 'package:hive_flutter/hive_flutter.dart';

import 'phrase.dart';

/// Minuti usati a partire da [start].
class RewardUse {
  const RewardUse(this.start, this.minutes);
  final DateTime start;
  final int minutes;
  DateTime get end => start.add(Duration(minutes: minutes));
}

/// Il salvadanaio: i punti di tutti i giochi, che diventano minuti di telefono.
///
/// Si conservano i punti, non i minuti: quelli che avanzano valgono per dopo.
class RewardBank {
  RewardBank(this._box,
      {required RewardRules Function() rules, DateTime Function()? now})
      : _rules = rules,
        _now = now ?? DateTime.now;

  static const _points = 'points';
  static const _day = 'day';
  static const _today = 'today';
  static const _use = 'use_';

  final Box<int> _box;
  final RewardRules Function() _rules;
  final DateTime Function() _now;

  /// Punti messi da parte con l'ultima partita.
  int lastEarned = 0;

  RewardRules get rules => _rules();
  int get points => _box.get(_points) ?? 0;
  int get minutes => points ~/ rules.pointsPerMinute;
  int get pointsToNextMinute =>
      rules.pointsPerMinute - points % rules.pointsPerMinute;

  int get _dayNumber {
    final t = _now();
    return t.year * 10000 + t.month * 100 + t.day;
  }

  int get _earnedToday =>
      _box.get(_day) == _dayNumber ? _box.get(_today) ?? 0 : 0;

  int get _dailyPoints => rules.maxMinutesPerDay * rules.pointsPerMinute;
  bool get limitReached => _earnedToday >= _dailyPoints;

  /// Mette da parte i punti di una partita, fino al massimo del giorno.
  void add(int score) {
    final before = _earnedToday;
    lastEarned = min(max(0, score), max(0, _dailyPoints - before));
    _box.put(_day, _dayNumber);
    _box.put(_today, before + lastEarned);
    _box.put(_points, points + lastEarned);
  }

  /// Scala i minuti e fa partire il tempo. False se non bastano.
  bool use(int amount) {
    if (amount <= 0 || amount > minutes) return false;
    // Se il tempo di prima non e' finito, quello nuovo si aggiunge in coda.
    final now = _now();
    final last = history.isEmpty ? null : history.first.end;
    final start = last != null && last.isAfter(now) ? last : now;
    _box.put(_points, points - amount * rules.pointsPerMinute);
    _box.put('$_use${start.millisecondsSinceEpoch}', amount);
    return true;
  }

  /// Minuti usati, dal piu' recente.
  List<RewardUse> get history => [
        for (final key in _box.keys.whereType<String>())
          if (key.startsWith(_use))
            RewardUse(
              DateTime.fromMillisecondsSinceEpoch(
                  int.parse(key.substring(_use.length))),
              _box.get(key)!,
            ),
      ]..sort((a, b) => b.start.compareTo(a.start));

  /// Tempo che resta da usare adesso.
  Duration get timeLeft {
    final uses = history;
    if (uses.isEmpty) return Duration.zero;
    final left = uses.first.end.difference(_now());
    return left.isNegative ? Duration.zero : left;
  }
}
