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

/// Una parola italiana con la sua traduzione.
class Word {
  const Word({
    required this.level,
    required this.topic,
    required this.italian,
    required this.english,
    this.wrong = const [],
  });

  final Level level;
  final String topic;
  final String italian;
  final String english;

  /// Se vuota, le parole sbagliate si pescano dallo stesso argomento.
  final List<String> wrong;

  factory Word.fromJson(Map<String, dynamic> json) => Word(
        level: Level.values.byName(json['level'] as String),
        topic: json['topic'] as String,
        italian: json['it'] as String,
        english: json['en'] as String,
        wrong: ((json['wrong'] as List?) ?? const []).cast<String>().toList(),
      );
}

/// Una frase da ascoltare, con l'immagine (un'emoji) che le corrisponde.
class Picture {
  const Picture({
    required this.level,
    required this.topic,
    required this.emoji,
    required this.english,
    required this.italian,
  });

  final Level level;

  /// Le immagini sbagliate si pescano dallo stesso argomento.
  final String topic;
  final String emoji;
  final String english;
  final String italian;

  factory Picture.fromJson(Map<String, dynamic> json) => Picture(
        level: Level.values.byName(json['level'] as String),
        topic: json['topic'] as String,
        emoji: json['emoji'] as String,
        english: json['en'] as String,
        italian: json['it'] as String,
      );
}

class PhraseBook {
  const PhraseBook({
    required this.version,
    required this.phrases,
    required this.words,
    required this.pictures,
  });

  /// Immagini mostrate insieme nella sfida a due.
  static const pictureChoices = 4;

  final int version;
  final List<Phrase> phrases;
  final List<Word> words;
  final List<Picture> pictures;

  List<Phrase> byLevel(Level level) =>
      phrases.where((p) => p.level == level).toList();

  List<Word> wordsByLevel(Level level) =>
      words.where((w) => w.level == level).toList();

  List<Picture> picturesByLevel(Level level) =>
      pictures.where((p) => p.level == level).toList();

  /// Lancia un errore se il JSON e' rotto o manca un livello.
  factory PhraseBook.parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    final book = PhraseBook(
      version: json['version'] as int,
      phrases: (json['phrases'] as List)
          .map((e) => Phrase.fromJson(e as Map<String, dynamic>))
          .toList(),
      words: (json['words'] as List)
          .map((e) => Word.fromJson(e as Map<String, dynamic>))
          .toList(),
      pictures: (json['pictures'] as List)
          .map((e) => Picture.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
    for (final level in Level.values) {
      if (book.byLevel(level).isEmpty) {
        throw FormatException('Nessuna frase per il livello ${level.name}');
      }
      final words = book.wordsByLevel(level);
      if (words.isEmpty) {
        throw FormatException('Nessuna parola per il livello ${level.name}');
      }
      for (final word in words) {
        final sameTopic = words.where((w) => w.topic == word.topic).length;
        if (word.wrong.contains(word.english) ||
            (word.wrong.length < 2 && sameTopic < 3)) {
          throw FormatException('Parola non valida: ${word.italian}');
        }
      }
      final pictures = book.picturesByLevel(level);
      if (pictures.isEmpty) {
        throw FormatException('Nessuna immagine per il livello ${level.name}');
      }
      for (final picture in pictures) {
        final sameTopic = pictures.where((p) => p.topic == picture.topic);
        if (sameTopic.map((p) => p.emoji).toSet().length < pictureChoices) {
          throw FormatException('Poche immagini per: ${picture.topic}');
        }
      }
    }
    return book;
  }
}
