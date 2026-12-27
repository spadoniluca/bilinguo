import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/phrase.dart';
import '../../core/services.dart';
import '../shared/game_widgets.dart';
import 'duel_engine.dart';

enum _Stage { ready, playing, feedback, over }

const _playerColors = [Color(0xFFFFE3A3), Color(0xFFB9E8F1)];

class DuelScreen extends StatefulWidget {
  const DuelScreen({super.key, required this.services, required this.level});

  final Services services;
  final Level level;

  @override
  State<DuelScreen> createState() => _DuelScreenState();
}

class _DuelScreenState extends State<DuelScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _readyTime = Duration(milliseconds: 1500);

  late final AnimationController _clock;
  late DuelEngine _engine;
  Timer? _readyTimer;
  _Stage _stage = _Stage.ready;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock = AnimationController(vsync: this, duration: DuelEngine.roundTime)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && _stage == _Stage.playing) {
          _engine.timeUp();
          _endRound();
        }
      });
    _newGame();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _readyTimer?.cancel();
    _clock.dispose();
    widget.services.speech.stop();
    super.dispose();
  }

  /// Se arriva una telefonata il tempo si ferma; al ritorno si riascolta.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_stage != _Stage.playing) return;
    if (state == AppLifecycleState.resumed) {
      _clock.forward();
      _listen();
    } else {
      _clock.stop();
    }
  }

  void _newGame() {
    _engine = DuelEngine(
      pictures: widget.services.content.book.picturesByLevel(widget.level),
      level: widget.level,
    );
    _nextRound();
  }

  void _nextRound() {
    setState(() {
      _engine.next();
      _clock.value = 0;
      _stage = _Stage.ready;
    });
    _readyTimer?.cancel();
    _readyTimer = Timer(_readyTime, () {
      if (!mounted) return;
      setState(() => _stage = _Stage.playing);
      _clock.forward(from: 0);
      _listen();
    });
  }

  void _listen() =>
      unawaited(widget.services.speech.say(_engine.picture.english));

  void _tap(int player, String emoji) {
    if (_stage != _Stage.playing) return;
    final result = _engine.tap(player, emoji);
    if (result == DuelTap.ignored) return;
    result == DuelTap.right
        ? HapticFeedback.lightImpact()
        : HapticFeedback.heavyImpact();
    if (_engine.roundOver) {
      _endRound();
    } else {
      setState(() {});
    }
  }

  Future<void> _endRound() async {
    _clock.stop();
    setState(() => _stage = _Stage.feedback);
    await Future.wait([
      widget.services.speech.say(_engine.picture.english),
      Future<void>.delayed(const Duration(milliseconds: 2200)),
    ]);
    if (!mounted) return;
    if (_engine.winner != null) {
      widget.services.rewards.add(_engine.reward);
      setState(() => _stage = _Stage.over);
    } else {
      _nextRound();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Chi sta di fronte vede la sua meta' dritta.
            Expanded(child: RotatedBox(quarterTurns: 2, child: _buildHalf(1))),
            _buildMiddle(),
            Expanded(child: _buildHalf(0)),
          ],
        ),
      ),
    );
  }

  Widget _buildMiddle() {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          IconButton(
            tooltip: 'Exit',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: _stage == _Stage.over
                ? FilledButton(
                    onPressed: _newGame,
                    child:
                        const Text('Rematch', style: TextStyle(fontSize: 20)),
                  )
                : AnimatedBuilder(
                    animation: _clock,
                    builder: (_, __) => LinearProgressIndicator(
                      value: 1 - _clock.value,
                      minHeight: 14,
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
          ),
          IconButton(
            tooltip: 'Listen again',
            icon: const Icon(Icons.volume_up),
            onPressed: _stage == _Stage.playing ? _listen : null,
          ),
        ],
      ),
    );
  }

  Widget _buildHalf(int player) {
    return Container(
      width: double.infinity,
      color: _playerColors[player],
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Semantics(
            label: 'Points: ${_engine.scores[player]}',
            excludeSemantics: true,
            child: Text(
              '⭐' * _engine.scores[player] +
                  '▫️' * (DuelEngine.pointsToWin - _engine.scores[player]),
              style: const TextStyle(fontSize: 22),
            ),
          ),
          SizedBox(height: 66, child: Center(child: _buildMessage(player))),
          Expanded(
            child: _stage == _Stage.over
                ? FittedBox(child: Text(_engine.winner == player ? '🏆' : '👏'))
                : _buildPictures(player),
          ),
        ],
      ),
    );
  }

  Widget _buildMessage(int player) {
    final picture = _engine.picture;
    var color = gameInk;
    final String text;
    switch (_stage) {
      case _Stage.ready:
        text = 'Ready…';
      case _Stage.playing:
        if (_engine.blocked[player]) {
          text = 'No! Wait for the next one';
          color = gameRed;
        } else {
          // Senza voce installata la frase si legge.
          text = widget.services.speech.isAvailable
              ? 'Listen! 👂'
              : picture.english;
        }
      case _Stage.feedback:
        text = '${picture.english}\n${picture.italian}';
        color = _engine.roundWinner == player ? gameGreen : gameInk;
      case _Stage.over:
        final result = _engine.winner == player ? 'You win!' : 'Well played!';
        text = '$result\n+${widget.services.rewards.lastEarned} points';
        color = _engine.winner == player ? gameGreen : gameInk;
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style:
            TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color),
      ),
    );
  }

  Widget _buildPictures(int player) {
    // Le immagini si scoprono insieme alla voce, uguale per tutti e due.
    final hidden = _stage == _Stage.ready;
    final options = _engine.options[player];
    Widget tile(int i) => Expanded(
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: _PictureButton(
              emoji: hidden ? '' : options[i],
              color: _tileColor(player, options[i]),
              onHit: () => _tap(player, options[i]),
            ),
          ),
        );
    return Opacity(
      opacity: _stage == _Stage.playing && _engine.blocked[player] ? 0.35 : 1,
      child: Column(
        children: [
          Expanded(child: Row(children: [tile(0), tile(1)])),
          Expanded(child: Row(children: [tile(2), tile(3)])),
        ],
      ),
    );
  }

  Color _tileColor(int player, String emoji) =>
      _stage == _Stage.feedback && emoji == _engine.picture.emoji
          ? const Color(0xFF8BE0AE)
          : Colors.white;
}

class _PictureButton extends StatelessWidget {
  const _PictureButton(
      {required this.emoji, required this.color, required this.onHit});

  final String emoji;
  final Color color;
  final VoidCallback onHit;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Conta appena il dito tocca: vince il piu' veloce.
      onTapDown: (_) => onHit(),
      child: Container(
        width: double.infinity,
        height: double.infinity,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: gameInk, width: 3),
        ),
        child: FittedBox(
          child: Text(emoji, style: const TextStyle(fontSize: 64)),
        ),
      ),
    );
  }
}
