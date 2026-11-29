import 'package:flutter_test/flutter_test.dart';
import 'package:rill/core/utils/lrc_parser.dart';
import 'package:rill/core/utils/format.dart';

void main() {
  group('parseLrc', () {
    test('parses timestamps and merges translation at the same time', () {
      final lyrics = parseLrc('''
[00:01.00]第一行
[00:01.00]First line
[00:02.50]第二行
[00:03.123]第三行
''', provider: '测试');
      expect(lyrics.synced, isTrue);
      expect(lyrics.provider, '测试');
      expect(lyrics.lines, hasLength(3));
      expect(lyrics.lines.first.text, '第一行');
      expect(lyrics.lines.first.translation, 'First line');
      expect(lyrics.lines[1].time, const Duration(seconds: 2, milliseconds: 500));
      expect(lyrics.lines[2].time, const Duration(seconds: 3, milliseconds: 123));
    });

    test('applies positive offset and handles multiple timestamps', () {
      final lyrics = parseLrc('''
[offset:500]
[00:01.00][00:05.00]副歌
''');
      expect(lyrics.lines, hasLength(2));
      expect(lyrics.lines.first.time, const Duration(milliseconds: 1500));
      expect(lyrics.lines.last.time, const Duration(milliseconds: 5500));
    });

    test('falls back to plain text when no timestamp exists', () {
      final lyrics = parseLrc('这是没有时间轴的歌词\n第二行');
      expect(lyrics.synced, isFalse);
      expect(lyrics.plainText, '这是没有时间轴的歌词\n第二行');
    });
  });

  group('formatters', () {
    test('duration', () {
      expect(formatDuration(const Duration(minutes: 3, seconds: 7)), '3:07');
      expect(formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)),
          '1:02:03');
      expect(formatDuration(Duration.zero), '--:--');
    });

    test('count and bytes', () {
      expect(formatCount(9999), '9999');
      expect(formatCount(10000), '1.0 万');
      expect(formatBytes(1536), '1.5 KB');
      expect(formatBytes(null), '');
    });
  });
}
