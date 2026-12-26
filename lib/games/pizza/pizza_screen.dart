import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/phrase.dart';
import '../../core/services.dart';
import 'pizza_engine.dart';

enum _Stage { reading, playing, feedback, over }

const _green = Color(0xFF1B8A4B);
const _red = Color(0xFFC62828);
const _optionColors = [Color(0xFFFFC93C), Color(0xFF7FD8E8)];
const _ink = Color(0xFF1D1B3A);

class PizzaScreen extends StatefulWidget {
  const PizzaScreen({super.key, required this.services, required this.level});

  final Services services;
  final Level level;

  @override
  State<PizzaScreen> createState() => _PizzaScreenState();
}

class _PizzaScreenState extends State<PizzaScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _readingTime = Duration(milliseconds: 1300);

  late final AnimationController _clock;
  late PizzaEngine _engine;
  Timer? _readingTimer;
  _Stage _stage = _Stage.reading;
  String? _choice;
  bool _wasRight = false;
  bool _newRecord = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _answer(null);
      });
    _newGame();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _readingTimer?.cancel();
    _clock.dispose();
    widget.services.speech.stop();
    super.dispose();
  }

  /// Se arriva una telefonata il tempo si ferma.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_stage != _Stage.playing) return;
    if (state == AppLifecycleState.resumed) {
      _clock.forward();
    } else {
      _clock.stop();
    }
  }

  void _newGame() {
    _engine = PizzaEngine(
      phrases: widget.services.content.book.byLevel(widget.level),
      level: widget.level,
    );
    _nextRound();
  }

  void _nextRound() {
    setState(() {
      _engine.next();
      _choice = null;
      _stage = _Stage.reading;
    });
    _readingTimer?.cancel();
    _readingTimer = Timer(_readingTime, () {
      if (!mounted) return;
      setState(() => _stage = _Stage.playing);
      _clock.duration = _engine.timeLimit;
      _clock.forward(from: 0);
    });
  }

  Future<void> _answer(String? choice) async {
    if (_stage != _Stage.playing) return;
    _clock.stop();
    final right = _engine.answer(choice);
    setState(() {
      _choice = choice;
      _wasRight = right;
      _stage = _Stage.feedback;
    });
    right ? HapticFeedback.lightImpact() : HapticFeedback.heavyImpact();

    // Si va avanti quando la frase giusta e' stata letta fino in fondo.
    await Future.wait([
      widget.services.speech.say(_engine.round.phrase.full),
      Future<void>.delayed(Duration(milliseconds: right ? 900 : 1900)),
    ]);
    if (!mounted) return;
    if (_engine.isOver) {
      final record = widget.services.scores
          .submit('pizza', widget.level, _engine.score);
      setState(() {
        _newRecord = record;
        _stage = _Stage.over;
      });
    } else {
      _nextRound();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Pizza o cacca? · ${widget.level.label}')),
      body: SafeArea(
        child: _stage == _Stage.over ? _buildResults() : _buildGame(),
      ),
    );
  }

  Widget _buildGame() {
    final lives = _engine.lives;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Semantics(
                label: 'Vite: $lives',
                excludeSemantics: true,
                child: Text(
                  '❤️' * lives + '🖤' * (PizzaEngine.startingLives - lives),
                  style: const TextStyle(fontSize: 22),
                ),
              ),
              const Spacer(),
              if (_engine.multiplier > 1)
                Text('🔥 x${_engine.multiplier}   ',
                    style: const TextStyle(fontSize: 20)),
              Text('${_engine.score}',
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedBuilder(
            animation: _clock,
            builder: (_, __) => LinearProgressIndicator(
              value: _stage == _Stage.reading ? 1 : 1 - _clock.value,
              minHeight: 14,
              borderRadius: BorderRadius.circular(7),
            ),
          ),
          const SizedBox(height: 20),
          _buildSentence(),
          const SizedBox(height: 12),
          Expanded(
            child: _stage == _Stage.playing
                ? _buildOptions()
                : Center(child: _buildMessage()),
          ),
        ],
      ),
    );
  }

  Widget _buildSentence() {
    final phrase = _engine.round.phrase;
    final parts = phrase.text.split(Phrase.gap);
    final answered = _stage == _Stage.feedback;
    // Nel livello tosto la traduzione arriva solo dopo la risposta.
    final showItalian = widget.level == Level.easy || answered;
    return Column(
      children: [
        Text.rich(
          TextSpan(children: [
            TextSpan(text: parts.first),
            TextSpan(
              text: answered ? phrase.answer : '_____',
              style: TextStyle(
                  color: answered ? (_wasRight ? _green : _red) : null),
            ),
            TextSpan(text: parts.last),
          ]),
          textAlign: TextAlign.center,
          style: const TextStyle(
              fontSize: 30, height: 1.25, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          showItalian ? phrase.italian : '',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18),
        ),
      ],
    );
  }

  Widget _buildMessage() {
    if (_stage == _Stage.reading) {
      return const Text('Pronti…', style: TextStyle(fontSize: 26));
    }
    final text = _wasRight
        ? 'Yes! 🎉'
        : _choice == null
            ? 'Tempo scaduto! ⏰'
            : '$_choice? No! 💩';
    return Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
          fontSize: 36,
          fontWeight: FontWeight.w900,
          color: _wasRight ? _green : _red),
    );
  }

  /// Le due parole scappano in direzioni opposte su due corsie.
  Widget _buildOptions() {
    final sweeps = widget.level == Level.easy ? 1.0 : 2.0;
    return LayoutBuilder(builder: (context, box) {
      final width = min(190.0, box.maxWidth * 0.55);
      final height = min(96.0, box.maxHeight * 0.4);
      final travel = box.maxWidth - width;
      return AnimatedBuilder(
        animation: _clock,
        builder: (_, __) {
          final wave = (1 - cos(_clock.value * sweeps * 2 * pi)) / 2;
          return Stack(children: [
            for (var i = 0; i < 2; i++)
              Positioned(
                left: travel * (i == 0 ? wave : 1 - wave),
                top: box.maxHeight * (i == 0 ? 0.08 : 0.54),
                width: width,
                height: height,
                child: _WordButton(
                  word: _engine.round.options[i],
                  color: _optionColors[i],
                  onHit: _answer,
                ),
              ),
          ]);
        },
      );
    });
  }

  Widget _buildResults() {
    final mistakes = _engine.mistakes;
    final speech = widget.services.speech;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(_newRecord ? 'Nuovo record! 🏆' : 'Partita finita',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
        Text('${_engine.score}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 72, fontWeight: FontWeight.w900)),
        Text(
          'Serie migliore: ${_engine.bestStreak}   ·   '
          'Record: ${widget.services.scores.best('pizza', widget.level)}',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _newGame,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(60)),
          child: const Text('Gioca ancora', style: TextStyle(fontSize: 20)),
        ),
        const SizedBox(height: 24),
        const Text('Da ripassare',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        for (final phrase in mistakes)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(phrase.full),
            subtitle: Text(phrase.italian),
            trailing: speech.isAvailable
                ? IconButton(
                    tooltip: 'Ascolta',
                    icon: const Icon(Icons.volume_up),
                    onPressed: () => speech.say(phrase.full),
                  )
                : null,
          ),
      ],
    );
  }
}

class _WordButton extends StatelessWidget {
  const _WordButton(
      {required this.word, required this.color, required this.onHit});

  final String word;
  final Color color;
  final void Function(String) onHit;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: word,
      excludeSemantics: true,
      onTap: () => onHit(word),
      child: GestureDetector(
        // Conta appena il dito tocca, senza aspettare che si alzi.
        onTapDown: (_) => onHit(word),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _ink, width: 3),
          ),
          child: FittedBox(
            child: Text(word,
                style: const TextStyle(
                    fontSize: 28, fontWeight: FontWeight.w900, color: _ink)),
          ),
        ),
      ),
    );
  }
}
