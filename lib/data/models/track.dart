import 'package:rill/data/models/ids.dart';

enum TrackSource { local, online }

/// A single playable item. Local library tracks and online results share this
/// model so the player and queue do not need to care where a track comes from.
class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.albumArtist,
    required this.duration,
    this.path,
    this.streamUrl,
    this.coverPath,
    this.coverUrl,
    this.trackNumber = 0,
    this.discNumber = 0,
    this.year,
    this.genre = '',
    this.embeddedLyrics,
    this.bitrate,
    this.sampleRate,
    this.size,
    this.modifiedMs,
    this.addedAtMs = 0,
    this.source = TrackSource.local,
    this.provider,
    this.isPreview = false,
    this.license,
    this.albumId,
    this.artistId,
    this.remoteId,
    this.starred = false,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final String albumArtist;

  /// Absolute local path. Null for online tracks.
  final String? path;

  /// Remote stream URL. Null for local tracks.
  final String? streamUrl;

  final String? coverPath;
  final String? coverUrl;
  final Duration duration;
  final int trackNumber;
  final int discNumber;
  final int? year;
  final String genre;
  final String? embeddedLyrics;
  final int? bitrate;
  final int? sampleRate;
  final int? size;
  final int? modifiedMs;
  final int addedAtMs;
  final TrackSource source;
  final String? provider;
  final bool isPreview;
  final String? license;
  final String? albumId;
  final String? artistId;

  /// Raw Subsonic song ID, used for starring and playlist edits.
  final String? remoteId;

  /// Server-side star state at the time this track was loaded.
  final bool starred;

  bool get isLocal => source == TrackSource.local;

  bool get hasLocalFile => path != null && path!.isNotEmpty;

  /// What media_kit should open.
  String? get playUri {
    if (streamUrl != null && streamUrl!.isNotEmpty) return streamUrl;
    if (path != null && path!.isNotEmpty) return Uri.file(path!).toString();
    return null;
  }

  String get displayAlbum => album.trim().isEmpty ? '未知专辑' : album;

  String get displayArtist => artist.trim().isEmpty ? '未知艺人' : artist;

  Track copyWith({
    String? id,
    String? title,
    String? artist,
    String? album,
    String? albumArtist,
    String? path,
    String? streamUrl,
    String? coverPath,
    String? coverUrl,
    Duration? duration,
    int? trackNumber,
    int? discNumber,
    int? year,
    String? genre,
    String? embeddedLyrics,
    int? bitrate,
    int? sampleRate,
    int? size,
    int? modifiedMs,
    int? addedAtMs,
    TrackSource? source,
    String? provider,
    bool? isPreview,
    String? license,
    String? albumId,
    String? artistId,
    String? remoteId,
    bool? starred,
  }) {
    return Track(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      albumArtist: albumArtist ?? this.albumArtist,
      path: path ?? this.path,
      streamUrl: streamUrl ?? this.streamUrl,
      coverPath: coverPath ?? this.coverPath,
      coverUrl: coverUrl ?? this.coverUrl,
      duration: duration ?? this.duration,
      trackNumber: trackNumber ?? this.trackNumber,
      discNumber: discNumber ?? this.discNumber,
      year: year ?? this.year,
      genre: genre ?? this.genre,
      embeddedLyrics: embeddedLyrics ?? this.embeddedLyrics,
      bitrate: bitrate ?? this.bitrate,
      sampleRate: sampleRate ?? this.sampleRate,
      size: size ?? this.size,
      modifiedMs: modifiedMs ?? this.modifiedMs,
      addedAtMs: addedAtMs ?? this.addedAtMs,
      source: source ?? this.source,
      provider: provider ?? this.provider,
      isPreview: isPreview ?? this.isPreview,
      license: license ?? this.license,
      albumId: albumId ?? this.albumId,
      artistId: artistId ?? this.artistId,
      remoteId: remoteId ?? this.remoteId,
      starred: starred ?? this.starred,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'path': path,
        'title': title,
        'artist': artist,
        'album': album,
        'albumArtist': albumArtist,
        'durationMs': duration.inMilliseconds,
        'trackNumber': trackNumber,
        'discNumber': discNumber,
        'year': year,
        'genre': genre,
        'coverPath': coverPath,
        'lyrics': embeddedLyrics,
        'bitrate': bitrate,
        'sampleRate': sampleRate,
        'size': size,
        'modifiedMs': modifiedMs,
        'addedAtMs': addedAtMs,
        'albumId': albumId,
        'artistId': artistId,
        'remoteId': remoteId,
        'starred': starred,
      };

  static Track fromJson(Map<String, dynamic> json) {
    final path = json['path'] as String? ?? '';
    final album = json['album'] as String? ?? '';
    final albumArtist = json['albumArtist'] as String? ?? '';
    final artist = json['artist'] as String? ?? '';
    return Track(
      id: json['id'] as String? ?? songIdForPath(path),
      path: path,
      title: json['title'] as String? ?? '未知曲目',
      artist: artist,
      album: album,
      albumArtist: albumArtist,
      duration: Duration(milliseconds: (json['durationMs'] as num?)?.toInt() ?? 0),
      trackNumber: (json['trackNumber'] as num?)?.toInt() ?? 0,
      discNumber: (json['discNumber'] as num?)?.toInt() ?? 0,
      year: (json['year'] as num?)?.toInt(),
      genre: json['genre'] as String? ?? '',
      coverPath: json['coverPath'] as String?,
      embeddedLyrics: json['lyrics'] as String?,
      bitrate: (json['bitrate'] as num?)?.toInt(),
      sampleRate: (json['sampleRate'] as num?)?.toInt(),
      size: (json['size'] as num?)?.toInt(),
      modifiedMs: (json['modifiedMs'] as num?)?.toInt(),
      addedAtMs: (json['addedAtMs'] as num?)?.toInt() ?? 0,
      albumId: json['albumId'] as String? ?? albumIdFor(album, albumArtist),
      artistId: json['artistId'] as String? ?? artistIdFor(artist),
      remoteId: json['remoteId'] as String?,
      starred: json['starred'] as bool? ?? false,
    );
  }
}
