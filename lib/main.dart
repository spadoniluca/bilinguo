import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'core/content_repository.dart';
import 'core/reward_bank.dart';
import 'core/services.dart';
import 'core/speech_service.dart';
import 'home/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Hive.initFlutter();

  final content = ContentRepository(box: await Hive.openBox<String>('content'))
    ..load(await rootBundle.loadString('assets/content/phrases.json'));
  final speech = SpeechService();
  // Se il motore vocale non risponde, l'app parte lo stesso.
  await speech.init().timeout(const Duration(seconds: 4), onTimeout: () {});

  runApp(BilinguoApp(
    services: Services(
      content: content,
      speech: speech,
      scores: ScoreStore(await Hive.openBox<int>('scores')),
      rewards: RewardBank(await Hive.openBox<int>('rewards'),
          rules: () => content.book.rewards),
    ),
  ));
  unawaited(content.sync());
}

class BilinguoApp extends StatelessWidget {
  const BilinguoApp({super.key, required this.services});
  final Services services;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bilinguo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF5B3FD6)),
      ),
      home: HomeScreen(services: services),
    );
  }
}
