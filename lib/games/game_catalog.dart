import 'package:flutter/material.dart';

import '../core/phrase.dart';
import '../core/services.dart';
import 'duel/duel_screen.dart';
import 'egypt/tomb_screen.dart';
import 'falling/falling_screen.dart';
import 'pizza/pizza_screen.dart';
import 'runner/runner_screen.dart';

typedef GameBuilder = Widget Function(Services services, Level level);

class GameInfo {
  const GameInfo({
    required this.id,
    required this.title,
    required this.tagline,
    required this.emoji,
    this.builder,
    this.twoPlayers = false,
  });

  final String id;
  final String title;
  final String tagline;
  final String emoji;

  /// Null finche' il gioco non e' pronto.
  final GameBuilder? builder;

  /// Si gioca in due: non c'e' un record da mostrare.
  final bool twoPlayers;
}

/// Per aggiungere un gioco basta scrivere la schermata e collegarla qui.
final gameCatalog = <GameInfo>[
  GameInfo(
    id: 'pizza',
    title: 'Pizza or Poop?',
    tagline: 'Catch the right word in 3 seconds',
    emoji: '🍕',
    builder: (services, level) => PizzaScreen(services: services, level: level),
  ),
  GameInfo(
    id: 'falling',
    title: 'Word Rain',
    tagline: 'Catch the falling words in order',
    emoji: '🌧️',
    builder: (services, level) =>
        FallingScreen(services: services, level: level),
  ),
  GameInfo(
    id: 'runner',
    title: 'Run!',
    tagline: 'Switch lanes to the right translation',
    emoji: '🏃',
    builder: (services, level) =>
        RunnerScreen(services: services, level: level),
  ),
  GameInfo(
    id: 'duel',
    title: 'Duel',
    tagline: 'Half a screen each, the fastest wins',
    emoji: '⚔️',
    twoPlayers: true,
    builder: (services, level) => DuelScreen(services: services, level: level),
  ),
  GameInfo(
    id: 'egypt',
    title: "The Pharaoh's Tomb",
    tagline: 'Solve the riddles and escape the pyramid',
    emoji: '🔺',
    builder: (services, level) => TombScreen(services: services, level: level),
  ),
];
