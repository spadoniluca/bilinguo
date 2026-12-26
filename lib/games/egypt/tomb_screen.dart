import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/phrase.dart';
import '../../core/services.dart';
import '../shared/game_widgets.dart';
import 'tomb_engine.dart';

const _stone = Color(0xFF2A2018);
const _sand = Color(0xFFF2D59B);
const _gold = Color(0xFFFFC93C);
const _solved = Color(0xFF8BE0AE);
const _wrong = Color(0xFFFFA8A0);

class TombScreen extends StatefulWidget {
  const TombScreen({super.key, required this.services, required this.level});

  final Services services;
  final Level level;

  @override
  State<TombScreen> createState() => _TombScreenState();
}

class _TombScreenState extends State<TombScreen> {
  final _scroll = ScrollController();
  late TombEngine _engine;
  Timer? _wrongTimer;
  bool _showWrong = false;
  bool _finished = false;
  bool _newRecord = false;

  @override
  void initState() {
    super.initState();
    _newGame();
  }

  @override
  void dispose() {
    _wrongTimer?.cancel();
    _scroll.dispose();
    widget.services.speech.stop();
    super.dispose();
  }

  void _newGame() {
    setState(() {
      _engine = TombEngine(
        enigmas: widget.services.content.book.enigmasByLevel(widget.level),
        level: widget.level,
      );
      _finished = false;
      _showWrong = false;
    });
    _enterRoom();
  }

  void _enterRoom() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (_engine.enigma.spoken) _say(_engine.enigma.text);
  }

  void _say(String text) => unawaited(widget.services.speech.say(text));

  void _tap(int index) {
    if (_showWrong) return;
    final result = _engine.tap(index);
    if (result == TombTap.ignored) return;
    setState(() {});
    switch (result) {
      case TombTap.added:
      case TombTap.ignored:
        HapticFeedback.selectionClick();
      case TombTap.solved:
        HapticFeedback.lightImpact();
        final enigma = _engine.enigma;
        if (enigma.kind == EnigmaKind.sentence) _say(enigma.answer.join(' '));
        if (enigma.kind == EnigmaKind.letters) {
          _say(enigma.answer.join().toLowerCase());
        }
      case TombTap.wrong:
        HapticFeedback.heavyImpact();
        setState(() => _showWrong = true);
        _wrongTimer?.cancel();
        _wrongTimer = Timer(const Duration(milliseconds: 1300), () {
          if (!mounted) return;
          setState(() => _showWrong = false);
          if (_engine.isLost) _finish();
        });
    }
  }

  void _next() {
    if (_engine.isEscaped) {
      _finish();
      return;
    }
    setState(_engine.nextRoom);
    _enterRoom();
  }

  void _finish() {
    final record =
        widget.services.scores.submit('egypt', widget.level, _engine.score);
    setState(() {
      _newRecord = record;
      _finished = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = Text('La tomba del faraone · ${widget.level.label}');
    if (_finished) {
      return Scaffold(
        appBar: AppBar(title: title),
        body: SafeArea(
          child: GameResults(
            title: _engine.isEscaped
                ? 'Sei uscito dalla tomba! 🎉'
                : 'Le torce sono finite… 🌑',
            score: _engine.score,
            best: widget.services.scores.best('egypt', widget.level),
            newRecord: _newRecord,
            review: [
              for (final e in _engine.mistakes) ReviewItem(e.text, e.italian),
            ],
            speech: widget.services.speech,
            onReplay: _newGame,
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: _stone,
      appBar: AppBar(
          backgroundColor: _stone, foregroundColor: _sand, title: title),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _buildHud(),
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildInscription(),
                    const SizedBox(height: 12),
                    _buildHelp(),
                    const SizedBox(height: 12),
                    if (_engine.enigma.kind != EnigmaKind.choice) ...[
                      _buildSlots(),
                      const SizedBox(height: 16),
                    ],
                    _buildTiles(),
                  ],
                ),
              ),
            ),
            SizedBox(
              height: 76,
              child: Center(child: _buildOutcome()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHud() {
    const style = TextStyle(
        color: _sand, fontSize: 20, fontWeight: FontWeight.w800);
    return Row(
      children: [
        Semantics(
          label: 'Torce: ${_engine.torches}',
          excludeSemantics: true,
          child: Text(
              '🔥' * _engine.torches +
                  '💨' * (TombEngine.startingTorches - _engine.torches),
              style: const TextStyle(fontSize: 20)),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                  'Stanza ${_engine.roomNumber}/${_engine.path.length}',
                  style: style),
            ),
          ),
        ),
        Text('${_engine.score}', style: style),
      ],
    );
  }

  /// La scritta sul muro, oppure la voce del faraone.
  Widget _buildInscription() {
    final enigma = _engine.enigma;
    final speech = widget.services.speech;
    final onlyVoice = enigma.spoken &&
        speech.isAvailable &&
        !_engine.solved &&
        _engine.helps < TombEngine.helpCosts.length;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _sand,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _gold, width: 3),
      ),
      child: Column(
        children: [
          Text(enigma.emoji, style: const TextStyle(fontSize: 44)),
          Text(enigma.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w900, color: gameInk)),
          const SizedBox(height: 8),
          Text(
            onlyVoice ? 'Listen to the pharaoh… 👂' : enigma.text,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 19,
                height: 1.35,
                fontWeight: FontWeight.w600,
                color: gameInk),
          ),
          // Nella frase da tradurre la voce leggerebbe l'italiano.
          if (speech.isAvailable && enigma.kind != EnigmaKind.sentence)
            IconButton(
              tooltip: 'Ascolta',
              color: gameInk,
              iconSize: 32,
              icon: const Icon(Icons.volume_up),
              onPressed: () => _say(enigma.text),
            ),
        ],
      ),
    );
  }

  Widget _buildHelp() {
    final enigma = _engine.enigma;
    // La traduzione della frase finale sarebbe gia' la risposta.
    final steps = enigma.kind == EnigmaKind.sentence
        ? 1
        : TombEngine.helpCosts.length;
    const style = TextStyle(color: _sand, fontSize: 16);
    return Column(
      children: [
        if (_engine.helps >= 1)
          Text('💡 ${enigma.hint}', textAlign: TextAlign.center, style: style),
        if (_engine.helps >= 2)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('🇮🇹 ${enigma.italian}',
                textAlign: TextAlign.center, style: style),
          ),
        if (!_engine.solved && _engine.helps < steps)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: _gold),
            onPressed: () => setState(_engine.help),
            child: Text(
              '${_engine.helps == 0 ? 'Un aiuto' : 'La traduzione'} '
              '(-${TombEngine.helpCosts[_engine.helps]} punti)',
              style: const TextStyle(fontSize: 16),
            ),
          ),
      ],
    );
  }

  /// Le caselle da riempire. Toccandole si toglie l'ultima tessera.
  Widget _buildSlots() {
    final enigma = _engine.enigma;
    final picked = _engine.pickedTiles;
    final wide = enigma.kind == EnigmaKind.sentence;
    return Semantics(
      button: true,
      label: 'Risposta: ${picked.join(' ')}. Tocca per togliere l\'ultima',
      excludeSemantics: true,
      onTap: _undo,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _undo,
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < enigma.answer.length; i++)
              Container(
                constraints: BoxConstraints(minWidth: wide ? 40 : 46),
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: _engine.solved ? _solved : Colors.white12,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _showWrong ? _wrong : _sand),
                ),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    i < picked.length ? picked[i] : '',
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: _engine.solved ? gameInk : _sand),
                  ),
                ),
              ),
            Icon(Icons.backspace_outlined,
                color: _engine.canUndo ? _sand : Colors.transparent),
          ],
        ),
      ),
    );
  }

  void _undo() {
    if (_engine.canUndo) setState(_engine.undo);
  }

  Widget _buildTiles() {
    final kind = _engine.enigma.kind;
    final width = switch (kind) {
      EnigmaKind.choice => double.infinity,
      EnigmaKind.symbols => 76.0,
      EnigmaKind.code => 58.0,
      EnigmaKind.letters => 58.0,
      EnigmaKind.sentence => null,
    };
    return Center(
      child: ConstrainedBox(
        // Il lucchetto ha cinque cifre per riga.
        constraints: BoxConstraints(
            maxWidth: kind == EnigmaKind.code ? 330 : double.infinity),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 10,
          children: [
            for (var i = 0; i < _engine.tiles.length; i++)
              _Tile(
                label: _engine.tiles[i],
                width: width,
                big: kind == EnigmaKind.symbols || kind == EnigmaKind.choice,
                used: _engine.isUsed(i),
                highlighted: kind == EnigmaKind.choice &&
                    _engine.solved &&
                    _engine.picked.contains(i),
                onTap: () => _tap(i),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildOutcome() {
    if (_engine.solved) {
      return FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: _gold,
          foregroundColor: gameInk,
          minimumSize: const Size(260, 56),
        ),
        onPressed: _next,
        child: Text(
          _engine.isEscaped ? 'Esci dalla tomba! ☀️' : 'La porta si apre! 🚪',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
      );
    }
    return Text(
      _showWrong ? 'No! Una torcia si spegne…' : '',
      style: const TextStyle(
          color: _wrong, fontSize: 22, fontWeight: FontWeight.w800),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.width,
    required this.big,
    required this.used,
    required this.highlighted,
    required this.onTap,
  });

  final String label;

  /// Null: larga quanto il testo.
  final double? width;
  final bool big;
  final bool used;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: used && !highlighted ? 0.25 : 1,
      child: Material(
        color: highlighted ? _solved : _gold,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            width: width,
            height: big ? 68 : 54,
            padding: EdgeInsets.symmetric(horizontal: width == null ? 14 : 6),
            child: Center(
              widthFactor: width == null ? 1 : null,
              child: Text(
                label,
                style: TextStyle(
                    fontSize: big ? 28 : 22,
                    fontWeight: FontWeight.w900,
                    color: gameInk),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
