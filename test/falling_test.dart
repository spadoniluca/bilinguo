import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:bilinguo/core/content_repository.dart';
import 'package:bilinguo/core/phrase.dart';
import 'package:bilinguo/core/reward_bank.dart';
import 'package:bilinguo/core/services.dart';
import 'package:bilinguo/core/speech_service.dart';
import 'package:bilinguo/games/falling/falling_engine.dart';
import 'package:bilinguo/games/falling/falling_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

String bundled() => File('assets/content/phrases.json').readAsStringSync();

bool same(String a, String b) => a.toLowerCase() == b.toLowerCase();

void main() {
  group('regole di Pioggia di parole', () {
    FallingEngine engine(Level level, {int seed = 1}) => FallingEngine(
          phrases: PhraseBook.parse(bundled()).byLevel(level),
          level: level,
          random: Random(seed),
        )..next();

    /// Fa piovere finche' non cade una parola che va bene a [test].
    Drop waitFor(FallingEngine e, bool Function(Drop) test) {
      for (var i = 0; i < 2000; i++) {
        final found = e.drops.where(test);
        if (found.isNotEmpty) return found.first;
        e.advance(0.02);
      }
      fail('Parola mai caduta: ${e.phrase.full}');
    }

    test('divide la frase senza punteggiatura', () {
      expect(FallingEngine.split("Excuse me, it's 3,000 years!"),
          ['Excuse', 'me', "it's", '3,000', 'years']);
    });

    test('chi prende sempre quella giusta finisce tutte le frasi', () {
      for (final level in Level.values) {
        final e = engine(level);
        final total = PhraseBook.parse(bundled()).byLevel(level).length;
        for (var n = 0; n < total; n++) {
          while (!e.phraseComplete) {
            final d = waitFor(e, (d) => same(d.word, e.needed));
            expect(e.tap(d), isNot(Catch.wrong));
            for (final c in [0, 1, 2]) {
              final ys = e.drops.where((d) => d.column == c).map((d) => d.y);
              final sorted = ys.toList()..sort();
              for (var i = 1; i < sorted.length; i++) {
                expect(sorted[i] - sorted[i - 1], greaterThan(0.15));
              }
            }
          }
          e.next();
        }
        expect(e.lives, FallingEngine.startingLives);
        expect(e.phrasesDone, total);
      }
    });

    test('una parola fuori ordine toglie una vita e azzera la serie', () {
      final e = engine(Level.easy);
      e.tap(waitFor(e, (d) => same(d.word, e.needed)));
      expect(e.streak, 1);
      final wrong = waitFor(e, (d) => !same(d.word, e.needed));
      final before = e.lives;
      expect(e.tap(wrong), Catch.wrong);
      expect(e.lives, before - 1);
      expect(e.streak, 0);
      expect(e.taken, 1);
      expect(e.mistakes, [e.phrase]);
    });

    test('senza toccare nulla la partita finisce', () {
      final e = engine(Level.easy);
      var lost = 0;
      for (var i = 0; i < 5000 && !e.isOver; i++) {
        if (e.advance(0.02)) lost++;
      }
      expect(e.isOver, isTrue);
      expect(lost, FallingEngine.startingLives);
    });

    test('se diventa quella giusta quando e\' gia\' in basso non si perde', () {
      final e = engine(Level.easy);
      final d = waitFor(e, (d) => same(d.word, e.needed));
      e.drops.clear();
      e.drops.add(d);
      final late = Drop(id: 999, word: e.words[1], column: 0)..y = 0.8;
      e.drops.add(late);
      e.tap(d);
      expect(late.neededFrom, 0.8);
      late.y = 0.999;
      expect(e.advance(0.05), isFalse);
      expect(e.drops, isNot(contains(late)));
      expect(e.lives, FallingEngine.startingLives);
    });
  });

  group('schermata di Pioggia di parole', () {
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

    testWidgets('si gioca fino ai risultati su uno schermo da telefono',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
          home: FallingScreen(services: services, level: Level.easy)));
      expect(find.text('Ready…'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1800));

      final phrase = services.content.book
          .byLevel(Level.easy)
          .firstWhere((p) => find.text(p.italian).evaluate().isNotEmpty);
      final first = find.text(FallingEngine.split(phrase.full).first);
      while (first.evaluate().isEmpty || tester.getCenter(first.first).dy < 300) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.tap(first.first);

      // Poi nessun tocco: tre parole a terra e arriva la schermata finale.
      for (var i = 0; i < 1500; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find.text('Play again').evaluate().isNotEmpty) break;
      }
      expect(find.text('Words to review'), findsOneWidget);
      expect(services.scores.best('falling', Level.easy), 5);
      expect(services.rewards.points, 5);

      await tester.tap(find.text('Play again'));
      await tester.pump();
      expect(find.text('Ready…'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('il tocco prende la parola e la pausa ferma la pioggia',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
          home: FallingScreen(services: services, level: Level.easy)));
      await tester.pump(const Duration(milliseconds: 1800));

      final book = services.content.book.byLevel(Level.easy);
      final phrase =
          book.firstWhere((p) => find.text(p.italian).evaluate().isNotEmpty);
      final words = FallingEngine.split(phrase.full);
      final first = find.text(words.first);
      for (var i = 0; i < 200 && first.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      // A piccoli passi: i salti lunghi vengono accorciati dal gioco.
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      final before = tester.getCenter(first.first);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getCenter(first.first), before);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      await tester.tapAt(before);
      await tester.pump();
      expect(find.text('5'), findsOneWidget);
      expect(find.textContaining('${words.first} __'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
