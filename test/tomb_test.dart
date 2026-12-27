import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:bilinguo/core/content_repository.dart';
import 'package:bilinguo/core/phrase.dart';
import 'package:bilinguo/core/reward_bank.dart';
import 'package:bilinguo/core/services.dart';
import 'package:bilinguo/core/speech_service.dart';
import 'package:bilinguo/games/egypt/tomb_engine.dart';
import 'package:bilinguo/games/egypt/tomb_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

String bundled() => File('assets/content/phrases.json').readAsStringSync();

void main() {
  final book = PhraseBook.parse(bundled());

  TombEngine engine(Level level, {int seed = 1}) => TombEngine(
      enigmas: book.enigmasByLevel(level), level: level, random: Random(seed));

  TombTap solve(TombEngine e) {
    var result = TombTap.ignored;
    for (final word in e.enigma.answer) {
      final i = [for (var i = 0; i < e.tiles.length; i++) i]
          .firstWhere((i) => e.tiles[i] == word && !e.isUsed(i));
      result = e.tap(i);
    }
    return result;
  }

  void fail(TombEngine e) {
    final before = e.torches;
    for (var n = 0; e.torches == before; n++) {
      // Sempre la stessa cifra, o le tessere cominciando da una sbagliata.
      final i = e.enigma.kind == EnigmaKind.code
          ? 9
          : [for (var i = 0; i < e.tiles.length; i++) i].firstWhere((i) =>
              !e.isUsed(i) && (n > 0 || e.tiles[i] != e.enigma.answer.first));
      e.tap(i);
    }
  }

  group('enigmi', () {
    test('sei stanze per livello, con piu\' di un enigma ciascuna', () {
      for (final level in Level.values) {
        for (var room = 1; room <= 6; room++) {
          expect(
              book.enigmasByLevel(level).where((e) => e.room == room).length,
              greaterThan(1));
        }
      }
      expect(book.enigmas.map((e) => e.id).toSet(),
          hasLength(book.enigmas.length));
    });

    String answer(String id) =>
        book.enigmas.firstWhere((e) => e.id == id).answer.join(' ');

    test('una sola porta e una sola statua tornano con gli indizi', () {
      final doors = ['Red', 'Blue', 'Green'].where((out) {
        final truths = [out == 'Red', out != 'Blue', out != 'Red'];
        return truths.where((t) => t).length == 1;
      });
      expect(doors, ['Blue']);
      expect(answer('hard-1a'), contains('Blue'));

      final statues = ['Cat', 'Bird', 'Crocodile'].where((key) {
        final truths = [key != 'Cat', key == 'Bird', key != 'Cat'];
        return truths.where((t) => !t).length == 1;
      });
      expect(statues, ['Crocodile']);
      expect(answer('hard-1b'), contains('Crocodile'));
    });

    test('i simboli e il codice difficili hanno una sola soluzione', () {
      List<List<String>> orders(List<String> items) => items.isEmpty
          ? [[]]
          : [
              for (final x in items)
                for (final rest in orders([...items]..remove(x))) [x, ...rest],
            ];
      final a = orders(['☀️', '👁️', '🐍', '🐦']).where((o) =>
          o.last == '🐦' &&
          o.indexOf('👁️') == o.indexOf('☀️') + 1 &&
          o.first != '🐍');
      expect(a.map((o) => o.join(' ')), [answer('hard-2a')]);
      final b = orders(['🐪', '🌙', '⭐', '🐱']).where((o) =>
          o.first == '🐪' &&
          o.indexOf('🌙') < o.indexOf('⭐') &&
          o.indexOf('⭐') < o.indexOf('🐱'));
      expect(b.map((o) => o.join(' ')), [answer('hard-2b')]);

      final codes = [
        for (var x = 0; x < 10; x++)
          for (var y = 0; y < 10; y++)
            if (5 + x + y == 15 && y == x - 4) '5 $x $y',
      ];
      expect(codes, [answer('hard-3b')]);
    });
  });

  group('regole della tomba', () {
    test('chi risolve tutto al primo colpo esce col punteggio pieno', () {
      for (final level in Level.values) {
        for (var seed = 0; seed < 20; seed++) {
          final e = engine(level, seed: seed);
          for (var room = 1; room <= 6; room++) {
            expect(e.roomNumber, room);
            expect(solve(e), TombTap.solved, reason: e.enigma.id);
            e.nextRoom();
          }
          expect(e.isEscaped, isTrue);
          expect(e.score, 6 * 100 + 4 * 25);
        }
      }
    });

    test('errori e aiuti costano punti, gli errori anche una torcia', () {
      final e = engine(Level.hard);
      fail(e);
      e
        ..help()
        ..help()
        ..help();
      expect(e.picked, isEmpty);
      expect(solve(e), TombTap.solved);
      expect(e.torches, 3);
      expect(e.score, 100 - 25 - 15 - 25);
      expect(e.mistakes, hasLength(1));
    });

    test('finite le torce la partita e\' persa', () {
      final e = engine(Level.easy);
      for (var i = 0; i < TombEngine.startingTorches; i++) {
        expect(e.isLost, isFalse);
        fail(e);
      }
      expect(e.isLost, isTrue);
      expect(e.tap(0), TombTap.ignored);
    });
  });

  group('schermata della tomba', () {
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

    // Gli enigmi sono a caso: piu' partite per provarne di diversi.
    for (final (level, n) in [
      for (final level in Level.values)
        for (var n = 1; n <= 8; n++) (level, n),
    ]) {
      testWidgets('dalla prima stanza all\'uscita, ${level.label} $n',
          (tester) async {
        // Schermo piccolo: se qualcosa non ci sta, il test fallisce.
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MaterialApp(
            home: TombScreen(services: services, level: level)));

        for (var room = 1; room <= 6; room++) {
          expect(find.text('Room $room/6'), findsOneWidget);
          final enigma = book
              .enigmasByLevel(level)
              .firstWhere((e) => find.text(e.text).evaluate().isNotEmpty);
          await tester.ensureVisible(find.textContaining('Hint'));
          await tester.pump();
          await tester.tap(find.textContaining('Hint'));
          await tester.pump();
          for (final word in enigma.answer) {
            // Le tessere sono dentro un InkWell, le caselle no.
            final tile = find.ancestor(
                of: find.text(word), matching: find.byType(InkWell));
            // La seconda "we" e' un'altra tessera.
            final n = tile.evaluate().length;
            final used = n > 1 &&
                find.text(word).evaluate().length > n;
            final target = used ? tile.last : tile.first;
            await tester.ensureVisible(target);
            await tester.pump();
            await tester.tap(target);
            await tester.pump();
          }
          await tester.tap(find.byType(FilledButton));
          await tester.pumpAndSettle();
        }
        expect(find.textContaining('You escaped the tomb!'), findsOneWidget);
        expect(services.scores.best('egypt', level), 6 * 85 + 100);
        expect(find.text('Words to review'), findsNothing);
      });
    }
  });
}
