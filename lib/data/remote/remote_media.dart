import '../models/track.dart';

class RemoteAlbum {
  const RemoteAlbum({
    required this.id,
    required this.name,
    required this.artist,
    required this.songCount,
    this.artistId,
    this.coverUrl,
    this.year,
    this.durationSeconds,
    this.starred = false,
  });

  final String id;
  final String name;
  final String artist;
  final int songCount;
  final String? artistId;
  final String? coverUrl;
  final int? year;
  final int? durationSeconds;
  final bool starred;

  String get displayYear => year == null ? '' : '$year';

  RemoteAlbum copyWith({
    String? name,
    String? artist,
    int? songCount,
    String? artistId,
    String? coverUrl,
    int? year,
    int? durationSeconds,
    bool? starred,
  }) {
    return RemoteAlbum(
      id: id,
      name: name ?? this.name,
      artist: artist ?? this.artist,
      songCount: songCount ?? this.songCount,
      artistId: artistId ?? this.artistId,
      coverUrl: coverUrl ?? this.coverUrl,
      year: year ?? this.year,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      starred: starred ?? this.starred,
    );
  }
}

class RemoteAlbumDetail {
  const RemoteAlbumDetail({required this.album, required this.songs});

  final RemoteAlbum album;
  final List<Track> songs;
}

class RemoteArtist {
  const RemoteArtist({
    required this.id,
    required this.name,
    required this.albumCount,
    this.coverUrl,
    this.starred = false,
  });

  final String id;
  final String name;
  final int albumCount;
  final String? coverUrl;
  final bool starred;
}

class RemoteArtistDetail {
  const RemoteArtistDetail({required this.artist, required this.albums});

  final RemoteArtist artist;
  final List<RemoteAlbum> albums;
}

class RemotePlaylist {
  const RemotePlaylist({
    required this.id,
    required this.name,
    required this.songCount,
    this.owner = '',
    this.comment = '',
    this.durationSeconds = 0,
    this.coverUrl,
    this.isPublic = false,
    this.changedAtMs = 0,
  });

  final String id;
  final String name;
  final int songCount;
  final String owner;
  final String comment;
  final int durationSeconds;
  final String? coverUrl;
  final bool isPublic;
  final int changedAtMs;

  String get description =>
      comment.trim().isEmpty ? '私人歌单 · $songCount 首' : comment.trim();
}

class RemotePlaylistDetail {
  const RemotePlaylistDetail({required this.playlist, required this.songs});

  final RemotePlaylist playlist;
  final List<Track> songs;
}

class RemoteStarred {
  const RemoteStarred({
    this.songs = const [],
    this.albums = const [],
    this.artists = const [],
  });

  final List<Track> songs;
  final List<RemoteAlbum> albums;
  final List<RemoteArtist> artists;

  bool get isEmpty => songs.isEmpty && albums.isEmpty && artists.isEmpty;
}

class RemoteSearchResult {
  const RemoteSearchResult({
    this.albums = const [],
    this.songs = const [],
    this.artists = const [],
  });

  final List<RemoteAlbum> albums;
  final List<Track> songs;
  final List<RemoteArtist> artists;

  bool get isEmpty => albums.isEmpty && songs.isEmpty && artists.isEmpty;
}
