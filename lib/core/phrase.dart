import 'dart:convert';

enum Level {
  easy('Easy'),
  hard('Hard');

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

/// Quanto valgono i punti. Si cambia da `phrases.json`, senza rifare l'APK.
class RewardRules {
  const RewardRules({this.pointsPerMinute = 100, this.maxMinutesPerDay = 60});

  final int pointsPerMinute;

  /// Minuti che si possono guadagnare in un giorno.
  final int maxMinutesPerDay;

  factory RewardRules.fromJson(Map<String, dynamic> json) {
    final rules = RewardRules(
      pointsPerMinute: json['pointsPerMinute'] as int,
      maxMinutesPerDay: json['maxMinutesPerDay'] as int,
    );
    if (rules.pointsPerMinute < 1 || rules.maxMinutesPerDay < 0) {
      throw const FormatException('Regole dei minuti non valide');
    }
    return rules;
  }
}

enum EnigmaKind { choice, symbols, code, letters, sentence }

/// Un enigma della tomba: si risolve toccando le tessere nell'ordine giusto.
class Enigma {
  const Enigma({
    required this.id,
    required this.level,
    required this.room,
    required this.title,
    required this.emoji,
    required this.kind,
    required this.text,
    required this.tiles,
    required this.answer,
    required this.hint,
    required this.italian,
    this.spoken = false,
  });

  static const digits = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'];

  final String id;
  final Level level;

  /// Le stanze si attraversano in ordine, da 1 in su.
  final int room;
  final String title;
  final String emoji;
  final EnigmaKind kind;
  final String text;
  final List<String> tiles;
  final List<String> answer;
  final String hint;
  final String italian;

  /// Il testo si ascolta invece di leggerlo.
  final bool spoken;

  factory Enigma.fromJson(Map<String, dynamic> json) {
    List<String> strings(String key) =>
        (json[key] as List).cast<String>().toList();
    final kind = EnigmaKind.values.byName(json['kind'] as String);
    final enigma = Enigma(
      id: json['id'] as String,
      level: Level.values.byName(json['level'] as String),
      room: json['room'] as int,
      title: json['title'] as String,
      emoji: json['emoji'] as String,
      kind: kind,
      text: json['text'] as String,
      tiles: kind == EnigmaKind.code ? digits : strings('tiles'),
      answer: strings('answer'),
      hint: json['hint'] as String,
      italian: json['it'] as String,
      spoken: (json['spoken'] as bool?) ?? false,
    );
    // Le cifre si possono ripetere, le altre tessere si usano una volta.
    final left = [...enigma.tiles];
    final solvable = enigma.answer.every(
        kind == EnigmaKind.code ? enigma.tiles.contains : left.remove);
    if (enigma.answer.isEmpty || !solvable) {
      throw FormatException('Enigma non valido: ${enigma.id}');
    }
    return enigma;
  }
}

class PhraseBook {
  const PhraseBook({
    required this.version,
    required this.phrases,
    required this.words,
    required this.pictures,
    required this.enigmas,
    this.rewards = const RewardRules(),
  });

  /// Immagini mostrate insieme nella sfida a due.
  static const pictureChoices = 4;

  final int version;
  final List<Phrase> phrases;
  final List<Word> words;
  final List<Picture> pictures;
  final List<Enigma> enigmas;
  final RewardRules rewards;

  List<Phrase> byLevel(Level level) =>
      phrases.where((p) => p.level == level).toList();

  List<Word> wordsByLevel(Level level) =>
      words.where((w) => w.level == level).toList();

  List<Picture> picturesByLevel(Level level) =>
      pictures.where((p) => p.level == level).toList();

  List<Enigma> enigmasByLevel(Level level) =>
      enigmas.where((e) => e.level == level).toList();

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
      enigmas: (json['enigmas'] as List)
          .map((e) => Enigma.fromJson(e as Map<String, dynamic>))
          .toList(),
      rewards: json['rewards'] == null
          ? const RewardRules()
          : RewardRules.fromJson(json['rewards'] as Map<String, dynamic>),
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
      final rooms = book.enigmasByLevel(level).map((e) => e.room).toSet();
      if (rooms.isEmpty ||
          !List.generate(rooms.length, (i) => i + 1).every(rooms.contains)) {
        throw FormatException('Manca una stanza per il livello ${level.name}');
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
