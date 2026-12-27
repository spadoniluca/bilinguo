import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../core/phrase.dart';
import '../../core/services.dart';
import '../shared/game_widgets.dart';
import 'falling_engine.dart';

enum _Stage { reading, playing, feedback, over }

const _sky = [Color(0xFF3E4C7A), Color(0xFF8FA8D6)];
const _dropColors = [Color(0xFFFFC93C), Color(0xFF7FD8E8), Color(0xFFFFB3C7)];

class FallingScreen extends StatefulWidget {
  const FallingScreen({super.key, required this.services, required this.level});

  final Services services;
  final Level level;

  @override
  State<FallingScreen> createState() => _FallingScreenState();
}

class _FallingScreenState extends State<FallingScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _readingTime = Duration(milliseconds: 1800);

  late final Ticker _ticker;
  late FallingEngine _engine;
  Duration _lastTick = Duration.zero;
  Timer? _readingTimer;
  Timer? _alertTimer;
  _Stage _stage = _Stage.reading;
  String? _alert;
  bool _newRecord = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_tick);
    _newGame();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _readingTimer?.cancel();
    _alertTimer?.cancel();
    _ticker.dispose();
    widget.services.speech.stop();
    super.dispose();
  }

  /// Se arriva una telefonata la pioggia si ferma.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_stage != _Stage.playing) return;
    if (state == AppLifecycleState.resumed) {
      _startRain();
    } else {
      _ticker.stop();
    }
  }

  void _startRain() {
    _lastTick = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
  }

  void _newGame() {
    _engine = FallingEngine(
      phrases: widget.services.content.book.byLevel(widget.level),
      level: widget.level,
    );
    _nextPhrase();
  }

  void _nextPhrase() {
    _alertTimer?.cancel();
    setState(() {
      _engine.next();
      _alert = null;
      _stage = _Stage.reading;
    });
    _readingTimer?.cancel();
    _readingTimer = Timer(_readingTime, () {
      if (!mounted) return;
      setState(() => _stage = _Stage.playing);
      _startRain();
    });
  }

  void _tick(Duration elapsed) {
    final seconds = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    final needed = _engine.needed;
    // Dopo un blocco del telefono le parole non saltano di colpo a terra.
    final lost = _engine.advance(seconds.clamp(0.0, 0.1));
    if (lost) {
      _showMistake('"$needed" hit the ground!');
    } else {
      setState(() {});
    }
  }

  void _tap(Drop drop) {
    if (_stage != _Stage.playing) return;
    switch (_engine.tap(drop)) {
      case Catch.right:
        HapticFeedback.selectionClick();
        setState(() {});
        unawaited(widget.services.speech.say(drop.word));
      case Catch.wrong:
        _showMistake('"${drop.word}"? No!');
      case Catch.phraseDone:
        HapticFeedback.lightImpact();
        _finishPhrase();
    }
  }

  void _showMistake(String message) {
    HapticFeedback.heavyImpact();
    _alertTimer?.cancel();
    if (_engine.isOver) {
      _finishPhrase();
      return;
    }
    setState(() => _alert = message);
    _alertTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _alert = null);
    });
  }

  /// Fa sentire la frase intera, poi passa alla prossima o ai risultati.
  Future<void> _finishPhrase() async {
    _ticker.stop();
    _alertTimer?.cancel();
    setState(() {
      _alert = null;
      _stage = _Stage.feedback;
    });
    await Future.wait([
      widget.services.speech.say(_engine.phrase.full),
      Future<void>.delayed(
          Duration(milliseconds: _engine.isOver ? 1900 : 1100)),
    ]);
    if (!mounted) return;
    if (_engine.isOver) {
      final record =
          widget.services.finish('falling', widget.level, _engine.score);
      setState(() {
        _newRecord = record;
        _stage = _Stage.over;
      });
    } else {
      _nextPhrase();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Word Rain · ${widget.level.label}')),
      body: SafeArea(
        child: _stage == _Stage.over
            ? GameResults(
                score: _engine.score,
                best: widget.services.scores.best('falling', widget.level),
                bestStreak: _engine.bestStreak,
                newRecord: _newRecord,
                rewards: widget.services.rewards,
                review: [
                  for (final p in _engine.mistakes)
                    ReviewItem(p.full, p.italian),
                ],
                speech: widget.services.speech,
                onReplay: _newGame,
              )
            : _buildGame(),
      ),
    );
  }

  Widget _buildGame() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: GameHud(
            lives: _engine.lives,
            maxLives: FallingEngine.startingLives,
            multiplier: _engine.multiplier,
            score: _engine.score,
          ),
        ),
        // Altezza fissa: la pioggia non deve spostarsi mentre si compone.
        SizedBox(
          height: 124,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: _buildSentence(),
          ),
        ),
        Expanded(child: LayoutBuilder(builder: _buildRain)),
      ],
    );
  }

  Widget _buildSentence() {
    final feedback = _stage == _Stage.feedback;
    final String english;
    if (feedback) {
      english = _engine.phrase.full;
    } else {
      english = [
        ..._engine.words.take(_engine.taken),
        for (var i = _engine.taken; i < _engine.words.length; i++) '__',
      ].join(' ');
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width - 32),
        child: Column(
          children: [
            Text(_engine.phrase.italian,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20)),
            const SizedBox(height: 6),
            Text(
              english,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color:
                    !feedback ? null : (_engine.isOver ? gameRed : gameGreen),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRain(BuildContext context, BoxConstraints box) {
    const dropHeight = 60.0;
    final columnWidth = box.maxWidth / FallingEngine.columnCount;
    final message = switch (_stage) {
      _Stage.reading => 'Ready…',
      _Stage.feedback => _engine.isOver ? 'Game over! ☔' : 'Yes! 🎉',
      _ => _alert,
    };
    return ClipRect(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: _sky,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 10,
              child: Container(color: const Color(0xFF4F8A4B)),
            ),
            for (final drop in _engine.drops)
              Positioned(
                key: ValueKey(drop.id),
                left: drop.column * columnWidth + 4,
                top: drop.y * box.maxHeight - dropHeight * (1 - drop.y),
                width: columnWidth - 8,
                height: dropHeight,
                child: _DropButton(
                  word: drop.word,
                  color: _dropColors[drop.id % _dropColors.length],
                  onHit: () => _tap(drop),
                ),
              ),
            if (message != null)
              // I tocchi passano alle parole sotto il messaggio.
              IgnorePointer(
                child: Align(
                  alignment: const Alignment(0, 0.6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: _alert != null || _engine.isOver
                            ? gameRed
                            : gameInk,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DropButton extends StatelessWidget {
  const _DropButton(
      {required this.word, required this.color, required this.onHit});

  final String word;
  final Color color;
  final VoidCallback onHit;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: word,
      excludeSemantics: true,
      onTap: onHit,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // Conta appena il dito tocca: la parola si sta muovendo.
        onTapDown: (_) => onHit(),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: gameInk, width: 3),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(word,
                style: const TextStyle(
                    fontSize: 26, fontWeight: FontWeight.w900, color: gameInk)),
          ),
        ),
      ),
    );
  }
}
