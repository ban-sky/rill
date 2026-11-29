import '../models/track.dart';

class RemoteAlbum {
  const RemoteAlbum({
    required this.id,
    required this.name,
    required this.artist,
    required this.songCount,
    this.coverUrl,
    this.year,
    this.durationSeconds,
  });

  final String id;
  final String name;
  final String artist;
  final int songCount;
  final String? coverUrl;
  final int? year;
  final int? durationSeconds;
}

class RemoteAlbumDetail {
  const RemoteAlbumDetail({required this.album, required this.songs});

  final RemoteAlbum album;
  final List<Track> songs;
}

class RemoteSearchResult {
  const RemoteSearchResult({required this.albums, required this.songs});

  final List<RemoteAlbum> albums;
  final List<Track> songs;

  bool get isEmpty => albums.isEmpty && songs.isEmpty;
}
