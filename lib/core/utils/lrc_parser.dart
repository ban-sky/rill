import 'package:rill/data/models/lyrics.dart';

final RegExp _timeTag = RegExp(
  r'\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]',
);
final RegExp _metaTag = RegExp(r'^\[[a-zA-Z]+:.*\]$');
final RegExp _enhancedTag = RegExp(
  r'<(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?>',
);

/// Parses standard LRC and tolerates common variants (multiple timestamps per
/// line, translations as a second line at the same timestamp, and the
/// "enhanced" word-level tag which is stripped).
Lyrics parseLrc(String raw, {String provider = '本地'}) {
  final text = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final entries = <_TimedText>[];
  var offset = Duration.zero;

  for (final rawLine in text.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    if (_metaTag.hasMatch(line) && !_timeTag.hasMatch(line)) {
      final meta = line.substring(1, line.length - 1);
      final colon = meta.indexOf(':');
      if (colon > 0 && meta.substring(0, colon).toLowerCase() == 'offset') {
        final ms = int.tryParse(meta.substring(colon + 1).trim());
        if (ms != null) offset = Duration(milliseconds: ms);
      }
      continue;
    }

    final matches = _timeTag.allMatches(line).toList();
    if (matches.isEmpty) continue;
    var content = line.replaceAll(_timeTag, '').trim();
    content = content.replaceAll(_enhancedTag, '').trim();
    if (content.isEmpty) continue;

    for (final match in matches) {
      final minutes = int.parse(match.group(1)!);
      final seconds = int.parse(match.group(2)!);
      final fractionText = match.group(3) ?? '0';
      final fraction = fractionText.length == 1
          ? int.parse(fractionText) * 100
          : fractionText.length == 2
              ? int.parse(fractionText) * 10
              : int.parse(fractionText.padRight(3, '0').substring(0, 3));
      entries.add(
        _TimedText(
          Duration(
            minutes: minutes,
            seconds: seconds,
            milliseconds: fraction,
          ),
          content,
        ),
      );
    }
  }

  if (entries.isEmpty) {
    final plain = text
        .split('\n')
        .where((line) => line.trim().isNotEmpty && !_metaTag.hasMatch(line.trim()))
        .join('\n');
    if (plain.trim().isEmpty) {
      return Lyrics(lines: const [], synced: false, provider: provider);
    }
    return Lyrics.unsynced(plain, provider);
  }

  entries.sort((a, b) => a.time.compareTo(b.time));
  final lines = <LyricLine>[];
  for (final entry in entries) {
    final adjusted = entry.time + offset;
    if (adjusted.isNegative) continue;
    if (lines.isNotEmpty && lines.last.time == adjusted) {
      // Same timestamp: usually the translation of the previous line.
      if (lines.last.translation == null) {
        lines[lines.length - 1] =
            lines.last.copyWith(translation: entry.text);
        continue;
      }
    }
    lines.add(LyricLine(time: adjusted, text: entry.text));
  }

  return Lyrics(lines: lines, synced: true, provider: provider);
}

class _TimedText {
  const _TimedText(this.time, this.text);

  final Duration time;
  final String text;
}
