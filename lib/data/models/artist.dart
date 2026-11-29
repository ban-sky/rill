import 'package:rill/data/models/album.dart';
import 'package:rill/data/models/ids.dart';
import 'package:rill/data/models/track.dart';

class Artist {
  const Artist({
    required this.id,
    required this.name,
    required this.tracks,
    required this.albums,
    this.coverPath,
    this.coverUrl,
  });

  final String id;
  final String name;
  final String? coverPath;
  final String? coverUrl;
  final List<Track> tracks;
  final List<Album> albums;

  factory Artist.fromTracks(String name, List<Track> tracks,
      List<Album> albums) {
    final sorted = [...tracks]
      ..sort((a, b) => a.album.toLowerCase().compareTo(b.album.toLowerCase()));
    final coverTrack = sorted.cast<Track?>().firstWhere(
          (track) => track?.coverPath != null || track?.coverUrl != null,
          orElse: () => null,
        );
    return Artist(
      id: artistIdFor(name),
      name: name,
      coverPath: coverTrack?.coverPath,
      coverUrl: coverTrack?.coverUrl,
      tracks: sorted,
      albums: albums,
    );
  }

  String get displayName => name.trim().isEmpty ? '未知艺人' : name;

  int get albumCount => albums.length;

  int get songCount => tracks.length;
}
