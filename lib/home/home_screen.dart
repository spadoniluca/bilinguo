import 'package:flutter/material.dart';

import '../core/content_repository.dart';
import '../core/phrase.dart';
import '../core/services.dart';
import '../games/game_catalog.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.services});
  final Services services;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Level _level = Level.easy;
  bool _syncing = false;

  Future<void> _sync() async {
    setState(() => _syncing = true);
    final result = await widget.services.content.sync();
    if (!mounted) return;
    setState(() => _syncing = false);
    final message = switch (result) {
      SyncResult.updated => 'New phrases downloaded!',
      SyncResult.alreadyCurrent => 'You already have the latest phrases.',
      SyncResult.failed =>
        "Can't download new phrases. You can still play.",
    };
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _open(GameInfo game) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => game.builder!.call(widget.services, _level),
    ));
    if (mounted) setState(() {}); // aggiorna il record
  }

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bilinguo',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
        actions: [
          IconButton(
            tooltip: 'Download new phrases',
            onPressed: _syncing ? null : _sync,
            icon: const Icon(Icons.sync),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<Level>(
            segments: [
              for (final l in Level.values)
                ButtonSegment(value: l, label: Text(l.label)),
            ],
            selected: {_level},
            onSelectionChanged: (s) => setState(() => _level = s.first),
          ),
          const SizedBox(height: 16),
          for (final game in gameCatalog)
            Card(
              child: ListTile(
                enabled: game.builder != null,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: Text(game.emoji, style: const TextStyle(fontSize: 36)),
                title: Text(game.title,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800)),
                subtitle: Text(game.tagline),
                trailing: Text(game.builder == null
                    ? 'Coming soon'
                    : game.twoPlayers
                        ? '👥 2 players'
                        : '🏆 ${services.scores.best(game.id, _level)}'),
                onTap: game.builder == null ? null : () => _open(game),
              ),
            ),
          const SizedBox(height: 16),
          if (!services.speech.isAvailable)
            const Text(
              'English voice not found. Install it in the Android settings '
              '(Text-to-speech, "Sintesi vocale"), then reopen Bilinguo.',
              textAlign: TextAlign.center,
            ),
          const SizedBox(height: 8),
          ListenableBuilder(
            listenable: services.content,
            builder: (_, __) {
              final book = services.content.book;
              return Text(
                '${book.phrases.length} phrases · ${book.words.length} words · '
                '${book.pictures.length} pictures · version ${book.version}',
                textAlign: TextAlign.center,
              );
            },
          ),
        ],
      ),
    );
  }
}
