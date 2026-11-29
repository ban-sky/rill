import 'package:flutter_test/flutter_test.dart';
import 'package:rill/data/models/ids.dart';
import 'package:rill/data/models/track.dart';

void main() {
  test('stable ids are deterministic and case insensitive', () {
    expect(stableId('Hello'), stableId(' hello '));
    expect(songIdForPath(r'C:\Music\A.mp3'), startsWith('so-'));
    expect(albumIdFor('Album', 'Artist'), startsWith('al-'));
    expect(artistIdFor('Artist'), startsWith('ar-'));
  });

  test('track json round trip keeps core metadata', () {
    const track = Track(
      id: 'so-test',
      title: '夜航',
      artist: '溪边',
      album: '静水',
      albumArtist: '溪边',
      duration: Duration(minutes: 4, seconds: 12),
      path: '/music/静水/夜航.flac',
      trackNumber: 2,
      discNumber: 1,
      year: 2025,
      genre: 'Ambient',
      size: 1234567,
      modifiedMs: 1700000000000,
      albumId: 'al-test',
      artistId: 'ar-test',
    );

    final restored = Track.fromJson(track.toJson());
    expect(restored.id, track.id);
    expect(restored.title, track.title);
    expect(restored.duration, track.duration);
    expect(restored.path, track.path);
    expect(restored.playUri, startsWith('file://'));
    expect(restored.isLocal, isTrue);
    expect(restored.displayAlbum, '静水');
  });

  test('online track uses stream url and exposes preview flag', () {
    const track = Track(
      id: 'on-test',
      title: 'Preview',
      artist: 'Artist',
      album: 'Album',
      albumArtist: 'Artist',
      duration: Duration(seconds: 30),
      streamUrl: 'https://example.com/audio.mp3',
      source: TrackSource.online,
      provider: 'iTunes',
      isPreview: true,
      license: 'Preview',
    );
    expect(track.playUri, 'https://example.com/audio.mp3');
    expect(track.isPreview, isTrue);
    expect(track.isLocal, isFalse);
  });
}
