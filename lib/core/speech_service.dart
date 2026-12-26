import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Legge l'inglese con il motore vocale del telefono.
/// Usa solo voci gia' installate, mai quelle che passano da internet.
class SpeechService {
  final FlutterTts _tts = FlutterTts();
  bool _ready = false;

  bool get isAvailable => _ready;

  Future<void> init() async {
    try {
      final voices = (await _tts.getVoices as List?) ?? const [];
      final voice = pickOfflineVoice(voices);
      if (voice == null) return;
      await _tts.setVoice(voice);
      await _tts.setSpeechRate(0.45);
      await _tts.awaitSpeakCompletion(true);
      _ready = true;
    } catch (e) {
      debugPrint('Voce non disponibile: $e');
    }
  }

  @visibleForTesting
  static Map<String, String>? pickOfflineVoice(List<dynamic> voices) {
    final usable = <Map<String, String>>[];
    for (final raw in voices) {
      final v = (raw as Map).map((k, x) => MapEntry('$k', '$x'));
      final locale = (v['locale'] ?? '').replaceAll('_', '-');
      if (!locale.toLowerCase().startsWith('en')) continue;
      if (v['network_required'] != '0') continue;
      if ((v['features'] ?? '').contains('notInstalled')) continue;
      usable.add({'name': v['name'] ?? '', 'locale': v['locale'] ?? ''});
    }
    if (usable.isEmpty) return null;
    int rank(Map<String, String> v) {
      final l = v['locale']!.replaceAll('_', '-').toLowerCase();
      return l == 'en-gb' ? 0 : (l == 'en-us' ? 1 : 2);
    }

    usable.sort((a, b) => rank(a).compareTo(rank(b)));
    return usable.first;
  }

  /// Termina a fine lettura, o dopo 5 secondi se il motore non risponde.
  Future<void> say(String text) async {
    if (!_ready) return;
    try {
      await _tts.stop();
      await _tts
          .speak(text)
          .timeout(const Duration(seconds: 5), onTimeout: () => null);
    } catch (e) {
      debugPrint('Lettura non riuscita: $e');
    }
  }

  Future<void> stop() async {
    if (_ready) await _tts.stop();
  }
}
