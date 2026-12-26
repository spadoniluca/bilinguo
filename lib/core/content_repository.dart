import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;

import 'config.dart';
import 'phrase.dart';

enum SyncResult { updated, alreadyCurrent, failed }

/// Frasi disponibili offline, con aggiornamento facoltativo da GitHub.
class ContentRepository extends ChangeNotifier {
  ContentRepository({required Box<String> box, http.Client? client})
      : _box = box,
        _client = client ?? http.Client();

  static const _key = 'phrases';
  static const _timeout = Duration(seconds: 10);

  final Box<String> _box;
  final http.Client _client;

  late PhraseBook _book;
  PhraseBook get book => _book;

  /// Sceglie la versione piu' recente fra quella nell'APK e quella scaricata.
  void load(String bundledJson) {
    _book = PhraseBook.parse(bundledJson);
    final saved = _box.get(_key);
    if (saved == null) return;
    try {
      final downloaded = PhraseBook.parse(saved);
      if (downloaded.version > _book.version) _book = downloaded;
    } catch (_) {
      // Copia salvata illeggibile: restano le frasi dell'APK.
    }
  }

  Future<SyncResult> sync() async {
    try {
      final remote =
          jsonDecode(await _get(AppConfig.versionUrl)) as Map<String, dynamic>;
      if ((remote['version'] as int) <= _book.version) {
        return SyncResult.alreadyCurrent;
      }
      final source = await _get(AppConfig.phrasesUrl);
      // Il file viene controllato prima di essere salvato.
      final next = PhraseBook.parse(source);
      if (next.version <= _book.version) return SyncResult.alreadyCurrent;
      await _box.put(_key, source);
      _book = next;
      notifyListeners();
      return SyncResult.updated;
    } catch (e) {
      debugPrint('Aggiornamento frasi non riuscito: $e');
      return SyncResult.failed;
    }
  }

  Future<String> _get(String url) async {
    final response = await _client.get(Uri.parse(url)).timeout(_timeout);
    if (response.statusCode != 200) {
      throw http.ClientException('HTTP ${response.statusCode}', Uri.parse(url));
    }
    return utf8.decode(response.bodyBytes);
  }
}
