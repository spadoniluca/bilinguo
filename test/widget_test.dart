import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:bilinguo/core/content_repository.dart';
import 'package:bilinguo/core/phrase.dart';
import 'package:bilinguo/core/speech_service.dart';
import 'package:bilinguo/games/pizza/pizza_engine.dart';
import 'package:bilinguo/games/runner/runner_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

String bundled() => File('assets/content/phrases.json').readAsStringSync();

String withVersion(int version) =>
    jsonEncode({...jsonDecode(bundled()) as Map<String, dynamic>, 'version': version});

void main() {
  test('le frasi incluse sono valide', () {
    final book = PhraseBook.parse(bundled());
    final version = jsonDecode(
        File('assets/content/version.json').readAsStringSync()) as Map;
    expect(book.version, version['version']);
    expect(book.phrases.map((p) => p.id).toSet().length, book.phrases.length);
  });

  test('nei contenuti non ci sono doppioni', () {
    final book = PhraseBook.parse(bundled());
    void unique(Iterable<String> items) {
      final seen = <String>{};
      expect(items.where((i) => !seen.add(i.toLowerCase())), isEmpty);
    }

    unique(book.phrases.map((p) => p.full));
    unique(book.words.map((w) => '${w.level.name} ${w.italian}'));
    unique(book.words.map((w) => '${w.level.name} ${w.topic} ${w.english}'));
    unique(book.pictures.map((p) => '${p.level.name} ${p.topic} ${p.emoji}'));
    unique(book.enigmas.map((e) => e.id));
  });

  group('regole di Pizza o cacca', () {
    PizzaEngine engine(Level level) => PizzaEngine(
          phrases: PhraseBook.parse(bundled()).byLevel(level),
          level: level,
          random: Random(1),
        );

    test('la serie alza il moltiplicatore', () {
      final e = engine(Level.easy);
      for (var i = 0; i < 4; i++) {
        e.next();
        expect(e.answer(e.round.phrase.answer), isTrue);
      }
      expect(e.score, 10 + 10 + 10 + 20);
      expect(e.timeLimit, const Duration(seconds: 3));
    });

    test('tre errori e la partita finisce', () {
      final e = engine(Level.hard);
      for (var i = 0; i < 3; i++) {
        expect(e.isOver, isFalse);
        e.next();
        expect(e.answer(null), isFalse);
      }
      expect(e.isOver, isTrue);
      expect(e.mistakes, hasLength(3));
    });
  });

  group('regole di Corri!', () {
    RunnerEngine engine(Level level) => RunnerEngine(
          words: PhraseBook.parse(bundled()).wordsByLevel(level),
          level: level,
          random: Random(1),
        );

    test('ogni cancello ha tre parole diverse e una sola giusta', () {
      for (final level in Level.values) {
        final e = engine(level);
        for (var i = 0; i < 200; i++) {
          final s = e.next();
          expect(s.lanes.toSet(), hasLength(3), reason: s.word.italian);
          expect(s.lanes.where((w) => w == s.word.english), hasLength(1));
        }
      }
    });

    test('la corsia decide se si passa e si accelera', () {
      final e = engine(Level.easy);
      final start = e.segmentTime;
      e.next();
      e.moveTo(e.segment.lanes.indexOf(e.segment.word.english));
      expect(e.passGate(), isTrue);
      expect(e.score, 10);
      expect(e.segmentTime, lessThan(start));
      e.next();
      e.moveTo((e.segment.lanes.indexOf(e.segment.word.english) + 1) % 3);
      expect(e.passGate(), isFalse);
      expect(e.lives, 2);
    });

    test('non si esce di strada', () {
      final e = engine(Level.easy)..moveTo(9);
      expect(e.lane, 2);
      e.moveTo(-1);
      expect(e.lane, 0);
    });
  });

  group('aggiornamento frasi', () {
    late Directory dir;
    late Box<String> box;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('bilinguo');
      Hive.init(dir.path);
      box = await Hive.openBox<String>('content');
    });
    tearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });

    ContentRepository repo(int remoteVersion, String remotePhrases) =>
        ContentRepository(
          box: box,
          client: MockClient((request) async => http.Response.bytes(
                utf8.encode(request.url.path.endsWith('version.json')
                    ? '{"version": $remoteVersion}'
                    : remotePhrases),
                200,
              )),
        )..load(bundled());

    test('scarica e conserva una versione nuova', () async {
      expect(await repo(99, withVersion(99)).sync(), SyncResult.updated);
      expect(repo(99, '').book.version, 99);
    });

    test('un JSON rotto non tocca le frasi', () async {
      final r = repo(99, '{rotto');
      final before = r.book.version;
      expect(await r.sync(), SyncResult.failed);
      expect(r.book.version, before);
      expect(box.isEmpty, isTrue);
    });
  });

  test('sceglie solo voci inglesi installate nel telefono', () {
    final voice = SpeechService.pickOfflineVoice([
      {'name': 'net', 'locale': 'en-GB', 'network_required': '1', 'features': ''},
      {'name': 'off', 'locale': 'en-GB', 'network_required': '0', 'features': 'notInstalled'},
      {'name': 'it', 'locale': 'it-IT', 'network_required': '0', 'features': ''},
      {'name': 'ok', 'locale': 'en-US', 'network_required': '0', 'features': ''},
    ]);
    expect(voice, {'name': 'ok', 'locale': 'en-US'});
  });
}
