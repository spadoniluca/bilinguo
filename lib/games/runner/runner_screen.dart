import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/phrase.dart';
import '../../core/services.dart';
import '../shared/game_widgets.dart';
import 'runner_engine.dart';

enum _Stage { running, feedback, over }

const _sand = Color(0xFFF2D59B);
const _road = Color(0xFF5A5470);
const _gate = Color(0xFFFFC93C);

class RunnerScreen extends StatefulWidget {
  const RunnerScreen({super.key, required this.services, required this.level});

  final Services services;
  final Level level;

  @override
  State<RunnerScreen> createState() => _RunnerScreenState();
}

class _RunnerScreenState extends State<RunnerScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// Momento del tratto (da 0 a 1) in cui si incontra ogni moneta.
  static const _coinTimes = [0.4, 0.65];

  late final AnimationController _run;
  late RunnerEngine _engine;
  _Stage _stage = _Stage.running;
  int _coinsPassed = 0;
  final Set<int> _coinsTaken = {};
  bool _wasRight = false;
  bool _newRecord = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _run = AnimationController(vsync: this)
      ..addListener(_checkCoins)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _reachGate();
      });
    _newGame();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _run.dispose();
    widget.services.speech.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_stage != _Stage.running) return;
    if (state == AppLifecycleState.resumed) {
      _run.forward();
    } else {
      _run.stop();
    }
  }

  void _newGame() {
    _engine = RunnerEngine(
      words: widget.services.content.book.wordsByLevel(widget.level),
      level: widget.level,
    );
    _nextSegment();
  }

  void _nextSegment() {
    setState(() {
      _engine.next();
      _coinsPassed = 0;
      _coinsTaken.clear();
      _stage = _Stage.running;
    });
    _run.duration = _engine.segmentTime;
    _run.forward(from: 0);
  }

  void _checkCoins() {
    if (_stage != _Stage.running) return;
    while (_coinsPassed < _coinTimes.length &&
        _run.value >= _coinTimes[_coinsPassed]) {
      final index = _coinsPassed++;
      if (_engine.passCoin(index)) {
        HapticFeedback.selectionClick();
        setState(() => _coinsTaken.add(index));
      }
    }
  }

  Future<void> _reachGate() async {
    if (_stage != _Stage.running) return;
    final right = _engine.passGate();
    setState(() {
      _wasRight = right;
      _stage = _Stage.feedback;
    });
    right ? HapticFeedback.lightImpact() : HapticFeedback.heavyImpact();

    await Future.wait([
      widget.services.speech.say(_engine.segment.word.english),
      Future<void>.delayed(Duration(milliseconds: right ? 600 : 1800)),
    ]);
    if (!mounted) return;
    if (_engine.isOver) {
      final record =
          widget.services.finish('runner', widget.level, _engine.score);
      setState(() {
        _newRecord = record;
        _stage = _Stage.over;
      });
    } else {
      _nextSegment();
    }
  }

  void _moveTo(int lane) {
    if (_stage == _Stage.running) setState(() => _engine.moveTo(lane));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Run! · ${widget.level.label}')),
      body: SafeArea(
        child: _stage == _Stage.over
            ? GameResults(
                score: _engine.score,
                best: widget.services.scores.best('runner', widget.level),
                bestStreak: _engine.bestStreak,
                newRecord: _newRecord,
                rewards: widget.services.rewards,
                review: [
                  for (final w in _engine.mistakes)
                    ReviewItem(w.english, w.italian),
                ],
                speech: widget.services.speech,
                onReplay: _newGame,
              )
            : _buildGame(),
      ),
    );
  }

  Widget _buildGame() {
    final word = _engine.segment.word;
    final feedback = _stage == _Stage.feedback;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: GameHud(
            lives: _engine.lives,
            maxLives: RunnerEngine.startingLives,
            multiplier: _engine.multiplier,
            score: _engine.score,
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: FittedBox(
            child: Text(
              feedback ? '${word.italian} = ${word.english}' : word.italian,
              style: TextStyle(
                fontSize: 38,
                fontWeight: FontWeight.w900,
                color: !feedback ? null : (_wasRight ? gameGreen : gameRed),
              ),
            ),
          ),
        ),
        Expanded(child: LayoutBuilder(builder: _buildRoad)),
      ],
    );
  }

  Widget _buildRoad(BuildContext context, BoxConstraints box) {
    const gateHeight = 64.0;
    const runnerSize = 60.0;
    final laneWidth = box.maxWidth / RunnerEngine.laneCount;
    final runnerTop = box.maxHeight - runnerSize - 24;
    // Distanza percorsa in un tratto: il cancello parte appena fuori schermo.
    final distance = runnerTop + gateHeight;
    final segment = _engine.segment;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) => _moveTo(d.localPosition.dx ~/ laneWidth),
      onHorizontalDragEnd: (d) {
        final speed = d.primaryVelocity ?? 0;
        if (speed.abs() > 80) _moveTo(_engine.lane + (speed > 0 ? 1 : -1));
      },
      child: ClipRect(
        child: AnimatedBuilder(
          animation: _run,
          builder: (_, __) {
            final travelled = _run.value * distance;
            double topAt(double time) =>
                runnerTop - (time - _run.value) * distance;
            return Stack(
              children: [
                Positioned.fill(
                    child: CustomPaint(painter: _RoadPainter(travelled))),
                for (var i = 0; i < _coinTimes.length; i++)
                  if (!_coinsTaken.contains(i))
                    Positioned(
                      left: segment.coinLanes[i] * laneWidth,
                      top: topAt(_coinTimes[i]),
                      width: laneWidth,
                      child: const Text('🪙',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 34)),
                    ),
                for (var i = 0; i < RunnerEngine.laneCount; i++)
                  Positioned(
                    left: i * laneWidth + 5,
                    top: topAt(1),
                    width: laneWidth - 10,
                    height: gateHeight,
                    child: _Gate(
                      word: segment.lanes[i],
                      color: _gateColor(segment.lanes[i], i),
                    ),
                  ),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 120),
                  left: _engine.lane * laneWidth,
                  top: runnerTop,
                  width: laneWidth,
                  child: Text(
                    _stage == _Stage.feedback && !_wasRight ? '😵' : '🏃',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 46),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Color _gateColor(String word, int lane) {
    if (_stage != _Stage.feedback) return _gate;
    if (word == _engine.segment.word.english) return const Color(0xFF8BE0AE);
    return lane == _engine.lane ? const Color(0xFFFFA8A0) : _gate;
  }
}

class _Gate extends StatelessWidget {
  const _Gate({required this.word, required this.color});
  final String word;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gameInk, width: 3),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(word,
            style: const TextStyle(
                fontSize: 24, fontWeight: FontWeight.w900, color: gameInk)),
      ),
    );
  }
}

/// Strada nel deserto con le righe che scorrono.
class _RoadPainter extends CustomPainter {
  const _RoadPainter(this.travelled);
  final double travelled;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _road);
    final edge = Paint()..color = _sand;
    canvas.drawRect(Rect.fromLTWH(0, 0, 4, size.height), edge);
    canvas.drawRect(Rect.fromLTWH(size.width - 4, 0, 4, size.height), edge);

    const dash = 36.0;
    const step = 72.0;
    final line = Paint()
      ..color = Colors.white
      ..strokeWidth = 4;
    for (var lane = 1; lane < RunnerEngine.laneCount; lane++) {
      final x = size.width * lane / RunnerEngine.laneCount;
      for (var y = travelled % step - step; y < size.height; y += step) {
        canvas.drawLine(Offset(x, y), Offset(x, y + dash), line);
      }
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.travelled != travelled;
}
