import 'dart:io';
import 'dart:typed_data';

import 'package:bilinguo/core/content_repository.dart';
import 'package:bilinguo/core/phrase.dart';
import 'package:bilinguo/core/reward_bank.dart';
import 'package:bilinguo/core/services.dart';
import 'package:bilinguo/core/speech_service.dart';
import 'package:bilinguo/games/runner/runner_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

void main() {
  late Services services;

  setUp(() async {
    // Con `bytes` le box restano in memoria.
    services = Services(
      content: ContentRepository(
          box: await Hive.openBox<String>('content', bytes: Uint8List(0)))
        ..load(File('assets/content/phrases.json').readAsStringSync()),
      speech: SpeechService(),
      scores:
          ScoreStore(await Hive.openBox<int>('scores', bytes: Uint8List(0))),
        rewards: RewardBank(
            await Hive.openBox<int>('rewards', bytes: Uint8List(0)),
            rules: () => const RewardRules()),
    );
  });
  tearDown(Hive.close);

  Future<void> open(WidgetTester tester) => tester.pumpWidget(MaterialApp(
      home: RunnerScreen(services: services, level: Level.easy)));

  Future<int> lane(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final width = tester.getSize(find.byType(Scaffold)).width / 3;
    return tester.getCenter(find.text('🏃')).dx ~/ width;
  }

  testWidgets('un tocco porta nella corsia toccata', (tester) async {
    await open(tester);
    await tester.tapAt(const Offset(50, 400));
    expect(await lane(tester), 0);
    await tester.tapAt(const Offset(750, 400));
    expect(await lane(tester), 2);
  });

  testWidgets('uno swipe lento sposta di una sola corsia', (tester) async {
    await open(tester);
    final finger = await tester.startGesture(const Offset(50, 400));
    await tester.pump(const Duration(milliseconds: 150));
    for (var i = 1; i <= 5; i++) {
      await finger.moveBy(const Offset(20, 0),
          timeStamp: Duration(milliseconds: 150 + 20 * i));
    }
    await finger.up(timeStamp: const Duration(milliseconds: 250));
    expect(await lane(tester), 2);
  });
}
