import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:saf/saf.dart';

import 'package:dance_competition_music_player/music_library.dart';

class _CopyingSaf extends Saf {
  _CopyingSaf(this.bytes);

  final Uint8List bytes;
  String? copiedUri;
  String? destinationPath;

  @override
  Future<void> copyToLocalFile(
    String srcUri,
    String destPath, {
    SafProgressCallback? onProgress,
  }) async {
    copiedUri = srcUri;
    destinationPath = destPath;
    await File(destPath).writeAsBytes(bytes);
  }
}

Uint8List _emptyWaveFile() {
  final bytes = Uint8List(44);
  final data = ByteData.sublistView(bytes);

  void writeTag(int offset, String tag) {
    bytes.setRange(offset, offset + tag.length, tag.codeUnits);
  }

  writeTag(0, 'RIFF');
  data.setUint32(4, 36, Endian.little);
  writeTag(8, 'WAVE');
  writeTag(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, 8000, Endian.little);
  data.setUint32(28, 8000, Endian.little);
  data.setUint16(32, 1, Endian.little);
  data.setUint16(34, 8, Endian.little);
  writeTag(36, 'data');
  data.setUint32(40, 0, Endian.little);

  return bytes;
}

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

  test('reads SAF metadata from a temporary local copy', () async {
    final saf = _CopyingSaf(_emptyWaveFile());
    final androidLibrary = MusicLibraryService(saf: saf);
    final track = MusicTrack.android(
      const SafDocumentFile(
        uri: 'content://music/track',
        name: 'track.mp3',
        isDir: false,
        length: 44,
        lastModified: 0,
      ),
      'track.mp3',
    );

    final details = await androidLibrary.readTrackDetails(track);

    expect(saf.copiedUri, 'content://music/track');
    expect(details.sizeBytes, 44);
    expect(await File(saf.destinationPath!).exists(), isFalse);
  });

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
