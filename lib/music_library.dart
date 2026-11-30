import 'dart:io';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:file_selector/file_selector.dart';
import 'package:saf/saf.dart';

class MusicFolderSelection {
  const MusicFolderSelection._({
    required this.name,
    this.localPath,
    this.contentUri,
  });

  factory MusicFolderSelection.local(String path) {
    final segments = Uri.file(path).pathSegments
        .where((segment) => segment.isNotEmpty);
    final name = segments.isEmpty ? path : segments.last;

    return MusicFolderSelection._(name: name, localPath: path);
  }

  factory MusicFolderSelection.android(SafDocumentFile directory) {
    return MusicFolderSelection._(
      name: directory.name,
      contentUri: directory.uri,
    );
  }

  factory MusicFolderSelection.androidUri({
    required String name,
    required String uri,
  }) {
    return MusicFolderSelection._(name: name, contentUri: uri);
  }

  final String name;
  final String? localPath;
  final String? contentUri;
}

class MusicTrack {
  const MusicTrack._({
    required this.fileName,
    required this.relativePath,
    this.localPath,
    this.contentUri,
    this.sizeBytes,
  });

  factory MusicTrack.local(File file, String relativePath) {
    return MusicTrack._(
      fileName: file.uri.pathSegments.last,
      relativePath: relativePath,
      localPath: file.path,
    );
  }

  factory MusicTrack.android(SafDocumentFile file, String relativePath) {
    return MusicTrack._(
      fileName: file.name,
      relativePath: relativePath,
      contentUri: file.uri,
      sizeBytes: file.length,
    );
  }

  final String fileName;
  final String relativePath;
  final String? localPath;
  final String? contentUri;
  final int? sizeBytes;

  String get extension {
    final dotIndex = fileName.lastIndexOf('.');
    return dotIndex < 0 ? '' : fileName.substring(dotIndex).toLowerCase();
  }

  String get id => localPath ?? contentUri!;
}

class MusicFolder {
  MusicFolder({
    required this.name,
    required this.relativePath,
    required List<MusicTrack> tracks,
    required List<MusicFolder> subfolders,
  }) : tracks = List.unmodifiable(tracks),
       subfolders = List.unmodifiable(subfolders);

  final String name;
  final String relativePath;
  final List<MusicTrack> tracks;
  final List<MusicFolder> subfolders;

  int get trackCount =>
      tracks.length +
      subfolders.fold(0, (total, folder) => total + folder.trackCount);

  List<MusicTrack> get tracksInDisplayOrder => [
    for (final folder in subfolders) ...folder.tracksInDisplayOrder,
    ...tracks,
  ];

  List<MusicTrack> tracksInSubtree(String relativePath) {
    if (relativePath.isEmpty) {
      return tracksInDisplayOrder;
    }

    final pathPrefix = '$relativePath/';
    return tracksInDisplayOrder
        .where((track) => track.relativePath.startsWith(pathPrefix))
        .toList();
  }
}

class PreparedAudioTrack {
  const PreparedAudioTrack({required this.path, this.temporaryDirectory});

  final String path;
  final Directory? temporaryDirectory;

  Future<void> dispose() async {
    final directory = temporaryDirectory;
    if (directory != null && await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }
}

class MusicTrackDetails {
  const MusicTrackDetails({required this.metadata, required this.sizeBytes});

  final AudioMetadata metadata;
  final int sizeBytes;
}

class MusicLibraryService {
  MusicLibraryService({Saf? saf}) : _saf = saf ?? Saf();

  static const _audioExtensions = {
    '.mp3',
    '.m4a',
    '.mp4',
    '.flac',
    '.ogg',
    '.opus',
    '.wav',
    '.ape',
    '.aif',
    '.aiff',
    '.aifc',
  };

  final Saf _saf;

  Future<MusicFolderSelection?> pickFolder({
    MusicFolderSelection? initialSelection,
  }) async {
    if (Platform.isAndroid) {
      final directory = await _saf.pickDirectory(
        initialUri: initialSelection?.contentUri,
        writePermission: false,
        persistablePermission: true,
      );
      return directory == null ? null : MusicFolderSelection.android(directory);
    }

    final initialPath = initialSelection?.localPath;
    final initialDirectory =
        initialPath != null && await Directory(initialPath).exists()
        ? initialPath
        : null;
    final path = await getDirectoryPath(initialDirectory: initialDirectory);
    return path == null ? null : MusicFolderSelection.local(path);
  }

  Future<MusicFolder> scanFolder(
    MusicFolderSelection selection, {
    required bool includeSubfolders,
  }) async {
    final localPath = selection.localPath;
    if (localPath != null) {
      final root = Directory(localPath);
      if (!await root.exists()) {
        throw FileSystemException(
          'Der ausgewählte Ordner existiert nicht.',
          localPath,
        );
      }

      return _scanLocalFolder(
        root,
        name: selection.name,
        relativePath: '',
        includeSubfolders: includeSubfolders,
      );
    }

    final contentUri = selection.contentUri;
    if (contentUri == null) {
      throw StateError(
        'Die Ordnerauswahl enthält keinen gültigen Speicherort.',
      );
    }

    return _scanAndroidFolder(
      name: selection.name,
      uri: contentUri,
      relativePath: '',
      includeSubfolders: includeSubfolders,
    );
  }

  Future<MusicFolder> _scanLocalFolder(
    Directory directory, {
    required String name,
    required String relativePath,
    required bool includeSubfolders,
  }) async {
    final entries = await directory.list(followLinks: false).toList();
    entries.sort(
      (first, second) =>
          first.path.toLowerCase().compareTo(second.path.toLowerCase()),
    );

    final tracks = <MusicTrack>[];
    final subfolders = <MusicFolder>[];

    for (final entry in entries) {
      if (entry is File && _isAudioFile(entry.path)) {
        final fileName = entry.uri.pathSegments.last;
        tracks.add(
          MusicTrack.local(entry, _joinRelativePath(relativePath, fileName)),
        );
      } else if (includeSubfolders && entry is Directory) {
        final folderName = entry.uri.pathSegments
            .where((segment) => segment.isNotEmpty)
            .last;
        final child = await _scanLocalFolder(
          entry,
          name: folderName,
          relativePath: _joinRelativePath(relativePath, folderName),
          includeSubfolders: true,
        );
        if (child.trackCount > 0) {
          subfolders.add(child);
        }
      }
    }

    return MusicFolder(
      name: name,
      relativePath: relativePath,
      tracks: tracks,
      subfolders: subfolders,
    );
  }

  Future<MusicFolder> _scanAndroidFolder({
    required String name,
    required String uri,
    required String relativePath,
    required bool includeSubfolders,
  }) async {
    final entries = await _saf.list(uri);
    entries.sort(
      (first, second) =>
          first.name.toLowerCase().compareTo(second.name.toLowerCase()),
    );

    final tracks = <MusicTrack>[];
    final subfolders = <MusicFolder>[];

    for (final entry in entries) {
      if (!entry.isDir && _isAudioFile(entry.name)) {
        tracks.add(
          MusicTrack.android(
            entry,
            _joinRelativePath(relativePath, entry.name),
          ),
        );
      } else if (includeSubfolders && entry.isDir) {
        final child = await _scanAndroidFolder(
          name: entry.name,
          uri: entry.uri,
          relativePath: _joinRelativePath(relativePath, entry.name),
          includeSubfolders: true,
        );
        if (child.trackCount > 0) {
          subfolders.add(child);
        }
      }
    }

    return MusicFolder(
      name: name,
      relativePath: relativePath,
      tracks: tracks,
      subfolders: subfolders,
    );
  }

  Future<MusicTrackDetails> readTrackDetails(MusicTrack track) async {
    final contentUri = track.contentUri;
    if (contentUri != null) {
      return _saf.withFileDescriptor(contentUri, 'r', (descriptor) async {
        final file = File(descriptor.path);
        return MusicTrackDetails(
          metadata: readMetadata(file, getImage: false),
          sizeBytes: track.sizeBytes ?? await file.length(),
        );
      });
    }

    final localPath = track.localPath;
    if (localPath == null) {
      throw StateError('Der Musiktitel enthält keinen gültigen Dateipfad.');
    }

    final file = File(localPath);
    return MusicTrackDetails(
      metadata: readMetadata(file, getImage: false),
      sizeBytes: await file.length(),
    );
  }

  Future<PreparedAudioTrack> prepareTrackForPlayback(MusicTrack track) async {
    final localPath = track.localPath;
    if (localPath != null) {
      return PreparedAudioTrack(path: localPath);
    }

    final contentUri = track.contentUri;
    if (contentUri == null) {
      throw StateError('Der Musiktitel enthält keinen gültigen Dateipfad.');
    }

    final temporaryDirectory = await Directory.systemTemp.createTemp(
      'dance-music-player-',
    );
    final destination = File(
      '${temporaryDirectory.path}${Platform.pathSeparator}track${track.extension}',
    );

    try {
      await _saf.copyToLocalFile(contentUri, destination.path);
    } on FileSystemException {
      await temporaryDirectory.delete(recursive: true);
      rethrow;
    } on SafException {
      await temporaryDirectory.delete(recursive: true);
      rethrow;
    }

    return PreparedAudioTrack(
      path: destination.path,
      temporaryDirectory: temporaryDirectory,
    );
  }

  bool _isAudioFile(String path) {
    final name = path.toLowerCase();
    return _audioExtensions.any(name.endsWith);
  }

  String _joinRelativePath(String parent, String child) {
    return parent.isEmpty ? child : '$parent/$child';
  }
}
