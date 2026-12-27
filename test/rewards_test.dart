import 'dart:io';
import 'dart:typed_data';

import 'package:bilinguo/core/content_repository.dart';
import 'package:bilinguo/core/phrase.dart';
import 'package:bilinguo/core/reward_bank.dart';
import 'package:bilinguo/core/services.dart';
import 'package:bilinguo/core/speech_service.dart';
import 'package:bilinguo/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

void main() {
  late Box<int> box;
  late DateTime now;
  late RewardBank bank;

  setUp(() async {
    box = await Hive.openBox<int>('rewards', bytes: Uint8List(0));
    now = DateTime(2027, 1, 5, 17);
    bank = RewardBank(box, rules: () => const RewardRules(), now: () => now);
  });
  tearDown(Hive.close);

  test('i punti di piu\' partite si sommano e quelli che avanzano restano', () {
    bank.add(70);
    expect(bank.minutes, 0);
    bank.add(180);
    expect(bank.minutes, 2);
    expect(bank.pointsToNextMinute, 50);
  });

  test('c\'e\' un massimo al giorno, e il giorno dopo si riparte', () {
    bank.add(5900);
    expect(bank.limitReached, isFalse);
    bank.add(300);
    expect(bank.lastEarned, 100);
    expect(bank.minutes, 60);
    expect(bank.limitReached, isTrue);
    now = now.add(const Duration(days: 1));
    bank.add(300);
    expect(bank.minutes, 63);
  });

  test('usare i minuti li scala e fa partire il tempo', () {
    bank.add(2050);
    expect(bank.use(30), isFalse);
    expect(bank.use(15), isTrue);
    expect(bank.minutes, 5);
    expect(bank.points, 550);
    now = now.add(const Duration(minutes: 10));
    expect(bank.timeLeft, const Duration(minutes: 5));
    // Il nuovo tempo si aggiunge a quello che resta.
    expect(bank.use(5), isTrue);
    expect(bank.timeLeft, const Duration(minutes: 10));
    expect(bank.history.map((u) => u.minutes), [5, 15]);
    now = now.add(const Duration(hours: 1));
    expect(bank.timeLeft, Duration.zero);
  });

  test('le regole si leggono da phrases.json', () {
    final book = PhraseBook.parse(
        File('assets/content/phrases.json').readAsStringSync());
    expect(book.rewards.pointsPerMinute, greaterThan(0));
    expect(
        () =>
            RewardRules.fromJson({'pointsPerMinute': 0, 'maxMinutesPerDay': 1}),
        throwsFormatException);
  });

  testWidgets('dalla schermata iniziale si usano i minuti', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final services = await tester.runAsync(() async => Services(
          content: ContentRepository(
              box: await Hive.openBox<String>('content', bytes: Uint8List(0)))
            ..load(File('assets/content/phrases.json').readAsStringSync()),
          speech: SpeechService(),
          scores: ScoreStore(
              await Hive.openBox<int>('scores', bytes: Uint8List(0))),
          rewards: bank,
        ));
    bank.add(1230);
    await tester.pumpWidget(MaterialApp(home: HomeScreen(services: services!)));
    expect(find.text('12 minutes'), findsOneWidget);
    await tester.tap(find.text('12 minutes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15 min')); // non bastano: spento
    await tester.pump();
    expect(find.text('Start'), findsNothing);
    await tester.tap(find.text('10 min'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.text('⏱️ 2 min'), findsOneWidget);
    expect(find.textContaining('Time left: 10:00'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('History'), 100,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('History'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('2 minutes'), findsOneWidget);
  });
}
