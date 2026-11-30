import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:dance_competition_music_player/music_library.dart';

void main() {
  late Directory musicDirectory;
  late MusicLibraryService library;

  setUp(() async {
    musicDirectory = await Directory.systemTemp.createTemp('music-library-');
    library = MusicLibraryService();

    await File('${musicDirectory.path}/quickstep.mp3').writeAsBytes([1, 2, 3]);
    await File('${musicDirectory.path}/notes.txt').writeAsString('not music');

    final roundOne = Directory('${musicDirectory.path}/Round 1');
    final warmup = Directory('${roundOne.path}/Warmup');
    await warmup.create(recursive: true);
    await File('${roundOne.path}/waltz.flac').writeAsBytes([4, 5]);
    await File('${warmup.path}/samba.ogg').writeAsBytes([6, 7, 8]);
  });

  tearDown(() async {
    await musicDirectory.delete(recursive: true);
  });

  test('recursively scans music files and preserves folder levels', () async {
    final folder = await library.scanFolder(
      MusicFolderSelection.local(musicDirectory.path),
      includeSubfolders: true,
    );

    expect(folder.trackCount, 3);
    expect(folder.tracks.single.fileName, 'quickstep.mp3');
    expect(folder.subfolders.single.name, 'Round 1');
    expect(
      folder.subfolders.single.tracks.single.relativePath,
      'Round 1/waltz.flac',
    );
    expect(
      folder.subfolders.single.subfolders.single.tracks.single.relativePath,
      'Round 1/Warmup/samba.ogg',
    );
  });

  test(
    'does not visit subfolders when recursive scanning is disabled',
    () async {
      final folder = await library.scanFolder(
        MusicFolderSelection.local(musicDirectory.path),
        includeSubfolders: false,
      );

      expect(folder.trackCount, 1);
      expect(folder.tracks.single.fileName, 'quickstep.mp3');
      expect(folder.subfolders, isEmpty);
    },
  );

  test(
    'uses the existing path when preparing a local track for playback',
    () async {
      final track = MusicTrack.local(
        File('${musicDirectory.path}/quickstep.mp3'),
        'quickstep.mp3',
      );

      final preparedTrack = await library.prepareTrackForPlayback(track);

      expect(preparedTrack.path, track.localPath);
      expect(preparedTrack.temporaryDirectory, isNull);
      await preparedTrack.dispose();
    },
  );

  test('limits a playback queue to a folder subtree', () {
    final folder = MusicFolder(
      name: 'Musik',
      relativePath: '',
      tracks: [MusicTrack.local(File('/tmp/root.mp3'), 'root.mp3')],
      subfolders: [
        MusicFolder(
          name: 'Waltz',
          relativePath: 'Waltz',
          tracks: [MusicTrack.local(File('/tmp/waltz.mp3'), 'Waltz/waltz.mp3')],
          subfolders: [
            MusicFolder(
              name: 'Practice',
              relativePath: 'Waltz/Practice',
              tracks: [
                MusicTrack.local(
                  File('/tmp/practice.mp3'),
                  'Waltz/Practice/practice.mp3',
                ),
              ],
              subfolders: [],
            ),
          ],
        ),
        MusicFolder(
          name: 'Samba',
          relativePath: 'Samba',
          tracks: [MusicTrack.local(File('/tmp/samba.mp3'), 'Samba/samba.mp3')],
          subfolders: [],
        ),
      ],
    );

    expect(
      folder
          .tracksInSubtree('Waltz')
          .map((track) => track.relativePath)
          .toList(),
      ['Waltz/Practice/practice.mp3', 'Waltz/waltz.mp3'],
    );
    expect(folder.tracksInSubtree(''), folder.tracksInDisplayOrder);
  });
}
