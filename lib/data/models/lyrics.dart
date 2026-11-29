class LyricLine {
  const LyricLine({this.time, required this.text, this.translation});

  final Duration? time;
  final String text;
  final String? translation;

  LyricLine copyWith({Duration? time, String? text, String? translation}) {
    return LyricLine(
      time: time ?? this.time,
      text: text ?? this.text,
      translation: translation ?? this.translation,
    );
  }
}

class Lyrics {
  const Lyrics({
    required this.lines,
    required this.synced,
    required this.provider,
    this.plain,
  });

  final List<LyricLine> lines;
  final bool synced;
  final String provider;
  final String? plain;

  bool get isEmpty => lines.every((line) => line.text.trim().isEmpty);

  String get plainText {
    if (plain != null && plain!.trim().isNotEmpty) return plain!;
    return lines
        .map((line) => line.text)
        .where((text) => text.trim().isNotEmpty)
        .join('\n');
  }

  factory Lyrics.unsynced(String text, String provider) {
    final clean = text.replaceAll('\r\n', '\n').trim();
    return Lyrics(
      lines: clean
          .split('\n')
          .map((line) => LyricLine(text: line.trimRight()))
          .toList(growable: false),
      synced: false,
      provider: provider,
      plain: clean,
    );
  }
}
