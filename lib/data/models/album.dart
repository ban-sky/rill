import 'package:rill/data/models/ids.dart';
import 'package:rill/data/models/track.dart';

class Album {
  const Album({
    required this.id,
    required this.title,
    required this.artist,
    required this.albumArtist,
    required this.tracks,
    this.year,
    this.coverPath,
    this.coverUrl,
  });

  final String id;
  final String title;
  final String artist;
  final String albumArtist;
  final int? year;
  final String? coverPath;
  final String? coverUrl;
  final List<Track> tracks;

  Duration get duration => tracks.fold(
        Duration.zero,
        (sum, track) => sum + track.duration,
      );

  int get songCount => tracks.length;

  String get displayTitle => title.trim().isEmpty ? '未知专辑' : title;

  String get displayArtist => artist.trim().isEmpty ? '未知艺人' : artist;

  String get artistId => artistIdFor(displayArtist);

  factory Album.fromTracks(List<Track> tracks) {
    final sorted = [...tracks]..sort(_compareTracks);
    final first = sorted.first;
    final title = first.album;
    final albumArtist = first.albumArtist.trim().isEmpty
        ? first.artist
        : first.albumArtist;
    final coverTrack = sorted.cast<Track?>().firstWhere(
          (track) => track?.coverPath != null || track?.coverUrl != null,
          orElse: () => null,
        );
    return Album(
      id: first.albumId ?? albumIdFor(title, albumArtist),
      title: title,
      artist: albumArtist.trim().isEmpty ? first.artist : albumArtist,
      albumArtist: albumArtist,
      year: _firstYear(sorted),
      coverPath: coverTrack?.coverPath,
      coverUrl: coverTrack?.coverUrl,
      tracks: sorted,
    );
  }

  static int? _firstYear(List<Track> tracks) {
    for (final track in tracks) {
      final year = track.year;
      if (year != null && year > 0) return year;
    }
    return null;
  }

  static int _compareTracks(Track a, Track b) {
    final disc = a.discNumber.compareTo(b.discNumber);
    if (disc != 0) return disc;
    final no = a.trackNumber.compareTo(b.trackNumber);
    if (no != 0) return no;
    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  }
}
