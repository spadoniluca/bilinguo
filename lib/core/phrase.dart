import 'dart:convert';

enum Level {
  easy('Facile'),
  hard('Tosto');

  const Level(this.label);
  final String label;
}

class Phrase {
  const Phrase({
    required this.id,
    required this.level,
    required this.topic,
    required this.text,
    required this.answer,
    required this.wrong,
    required this.italian,
  });

  static const gap = '___';

  final String id;
  final Level level;
  final String topic;

  /// Frase inglese con [gap] al posto della parola mancante.
  final String text;
  final String answer;
  final List<String> wrong;
  final String italian;

  String get full => text.replaceFirst(gap, answer);

  factory Phrase.fromJson(Map<String, dynamic> json) {
    final phrase = Phrase(
      id: json['id'] as String,
      level: Level.values.byName(json['level'] as String),
      topic: json['topic'] as String,
      text: json['text'] as String,
      answer: json['answer'] as String,
      wrong: (json['wrong'] as List).cast<String>().toList(),
      italian: json['it'] as String,
    );
    if (!phrase.text.contains(gap) ||
        phrase.wrong.isEmpty ||
        phrase.wrong.contains(phrase.answer)) {
      throw FormatException('Frase non valida: ${phrase.id}');
    }
    return phrase;
  }
}

class PhraseBook {
  const PhraseBook({required this.version, required this.phrases});

  final int version;
  final List<Phrase> phrases;

  List<Phrase> byLevel(Level level) =>
      phrases.where((p) => p.level == level).toList();

  /// Lancia un errore se il JSON e' rotto o manca un livello.
  factory PhraseBook.parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    final book = PhraseBook(
      version: json['version'] as int,
      phrases: (json['phrases'] as List)
          .map((e) => Phrase.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
    for (final level in Level.values) {
      if (book.byLevel(level).isEmpty) {
        throw FormatException('Nessuna frase per il livello ${level.name}');
      }
    }
    return book;
  }
}
