import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Short, stable identifier derived from a string.
String stableId(String input, {int length = 16}) {
  final digest = sha1.convert(utf8.encode(input.trim().toLowerCase()));
  return digest.toString().substring(0, length);
}

String songIdForPath(String path) => 'so-${stableId(path)}';

String albumIdFor(String album, String albumArtist) =>
    'al-${stableId('$album\u0000$albumArtist')}';

String artistIdFor(String artist) => 'ar-${stableId(artist)}';
