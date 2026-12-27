import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:bilinguo/core/content_repository.dart';
import 'package:bilinguo/core/phrase.dart';
import 'package:bilinguo/core/reward_bank.dart';
import 'package:bilinguo/core/services.dart';
import 'package:bilinguo/core/speech_service.dart';
import 'package:bilinguo/games/duel/duel_engine.dart';
import 'package:bilinguo/games/duel/duel_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

String bundled() => File('assets/content/phrases.json').readAsStringSync();

void main() {
  group('regole di Sfida a due', () {
    DuelEngine engine(Level level) => DuelEngine(
          pictures: PhraseBook.parse(bundled()).picturesByLevel(level),
          level: level,
          random: Random(1),
        )..next();

    String wrong(DuelEngine e) =>
        e.options[0].firstWhere((o) => o != e.picture.emoji);

    test('quattro immagini diverse, le stesse per tutti e due', () {
      for (final level in Level.values) {
        final e = engine(level);
        for (var i = 0; i < 200; i++) {
          expect(e.options[0].toSet(), hasLength(4));
          expect(e.options[1].toSet(), e.options[0].toSet());
          expect(e.options[0], contains(e.picture.emoji));
          e.next();
        }
      }
    });

    test('il punto va al primo che tocca quella giusta', () {
      final e = engine(Level.easy);
      expect(e.tap(1, e.picture.emoji), DuelTap.right);
      expect(e.tap(0, e.picture.emoji), DuelTap.ignored);
      expect(e.scores, [0, 1]);
      expect(e.roundWinner, 1);
    });

    test('chi sbaglia aspetta, e se sbagliano in due nessun punto', () {
      final e = engine(Level.easy);
      expect(e.tap(0, wrong(e)), DuelTap.wrong);
      expect(e.tap(0, e.picture.emoji), DuelTap.ignored);
      expect(e.roundOver, isFalse);
      expect(e.tap(1, wrong(e)), DuelTap.wrong);
      expect(e.roundOver, isTrue);
      expect(e.scores, [0, 0]);
      e.next();
      expect(e.blocked, [false, false]);
    });

    test('vince chi arriva prima a cinque', () {
      final e = engine(Level.hard);
      for (var i = 0; i < DuelEngine.pointsToWin; i++) {
        expect(e.winner, isNull);
        e.tap(0, e.picture.emoji);
        if (e.winner == null) e.next();
      }
      expect(e.winner, 0);
    });
  });

  group('schermata di Sfida a due', () {
    late Services services;

    setUp(() async {
      services = Services(
        content: ContentRepository(
            box: await Hive.openBox<String>('content', bytes: Uint8List(0)))
          ..load(bundled()),
        speech: SpeechService(),
        scores:
            ScoreStore(await Hive.openBox<int>('scores', bytes: Uint8List(0))),
        rewards: RewardBank(
            await Hive.openBox<int>('rewards', bytes: Uint8List(0)),
            rules: () => const RewardRules()),
      );
    });
    tearDown(Hive.close);

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
          home: DuelScreen(services: services, level: Level.hard)));
      expect(find.text('Ready…'), findsNWidgets(2));
      await tester.pump(const Duration(milliseconds: 1500));
    }

    /// Senza voce la frase e' scritta: da li' si risale all'immagine.
    Picture current() => services.content.book
        .picturesByLevel(Level.hard)
        .firstWhere((p) => find.text(p.english).evaluate().isNotEmpty);

    testWidgets('una partita intera, vinta da chi sta sopra', (tester) async {
      await open(tester);
      for (var i = 0; i < DuelEngine.pointsToWin; i++) {
        // La meta' di sopra viene prima nella pagina.
        await tester.tap(find.text(current().emoji).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 2200));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1500));
      }
      expect(services.rewards.points, 50);
      expect(find.textContaining('You win!'), findsOneWidget);
      expect(tester.getCenter(find.textContaining('You win!')).dy,
          lessThan(tester.getCenter(find.textContaining('Well played!')).dy));

      await tester.tap(find.text('Rematch'));
      await tester.pump();
      expect(find.text('Ready…'), findsNWidgets(2));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('se nessuno risponde si passa alla frase dopo',
        (tester) async {
      await open(tester);
      final italian = current().italian;
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(DuelEngine.roundTime);
      await tester.pump();
      expect(find.textContaining(italian), findsNWidgets(2));
      await tester.pump(const Duration(milliseconds: 2200));
      await tester.pump();
      expect(find.text('Ready…'), findsNWidgets(2));
      await tester.pumpWidget(const SizedBox());
    });
  });
}
