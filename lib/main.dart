import 'dart:async';
import 'dart:io';

import 'package:audio_decoder/audio_decoder.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saf/saf.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'music_library.dart';
import 'music_loudness_analyzer.dart';
import 'music_tempo_analyzer.dart';

enum PlaybackMode { playNext, singleTrack, repeatCurrent }

enum DashboardViewMode { player, competition, training }

enum DashboardDensity { normal, compact }

enum CompetitionTimerStatus {
  ready,
  running,
  paused,
  boosting,
  holdingPeak,
  fadingOut,
  finished,
}

enum AppFontChoice {
  sansSerif('Sans Serif', 'sans-serif'),
  serif('Serif', 'serif'),
  monospace('Monospace', 'monospace'),
  lobster('Lobster', 'Lobster');

  const AppFontChoice(this.label, this.fontFamily);

  final String label;
  final String fontFamily;
}

enum AppFontScale {
  small('Klein', 0.85),
  normal('Normal', 1.0),
  large('Groß', 1.15),
  extraLarge('Sehr groß', 1.30);

  const AppFontScale(this.label, this.factor);

  final String label;
  final double factor;
}

const _maximumPlayerVolumePercent = 70;
const _maximumPlayerVolumeDisplayPercent = 100;
const _maximumVolumeBoostPercent = 30;
const _maximumTimerVolumePercent = 100;
const _volumeBoostRampDuration = Duration(milliseconds: 500);
const _volumeBoostRampInterval = Duration(milliseconds: 50);
const _peakVolumeHoldDuration = Duration(milliseconds: 500);
const _minimumPlaybackRate = 0.5;
const _maximumPlaybackRate = 2.0;

int _playerVolumeDisplayPercent(int playerVolumePercent) =>
    (playerVolumePercent /
            _maximumPlayerVolumePercent *
            _maximumPlayerVolumeDisplayPercent)
        .round();

int _playerVolumePercentFromDisplay(double displayPercent) =>
    (displayPercent /
            _maximumPlayerVolumeDisplayPercent *
            _maximumPlayerVolumePercent)
        .round();

enum _CompetitionDurationChoice {
  oneMinute,
  oneMinuteThirtySeconds,
  twoMinutes,
  twoMinutesThirtySeconds,
  threeMinutes,
  custom,
}

void main() {
  runApp(const DanceMusicApp());
}

class DanceMusicApp extends StatefulWidget {
  const DanceMusicApp({super.key});

  @override
  State<DanceMusicApp> createState() => _DanceMusicAppState();
}

class _DanceMusicAppState extends State<DanceMusicApp> {
  static const _fontChoiceKey = 'appFontChoice';
  static const _fontScaleKey = 'appFontScale';
  static const _themeModeKey = 'appThemeMode';
  static const _volumeNormalizationKey = 'volumeNormalizationEnabled';
  static const _playTrackOnSelectionKey = 'playTrackOnSelection';

  AppFontChoice _fontChoice = AppFontChoice.sansSerif;
  AppFontScale _fontScale = AppFontScale.normal;
  ThemeMode _themeMode = ThemeMode.light;
  bool _volumeNormalizationEnabled = false;
  bool _playTrackOnSelection = false;

  @override
  void initState() {
    super.initState();
    unawaited(_restoreFontChoice());
  }

  Future<void> _restoreFontChoice() async {
    final preferences = await SharedPreferences.getInstance();
    final savedChoice = preferences.getString(_fontChoiceKey);
    final fontChoice = AppFontChoice.values.firstWhere(
      (choice) => choice.name == savedChoice,
      orElse: () => AppFontChoice.sansSerif,
    );
    final savedFontScale = preferences.getString(_fontScaleKey);
    final fontScale = AppFontScale.values.firstWhere(
      (scale) => scale.name == savedFontScale,
      orElse: () => AppFontScale.normal,
    );
    final savedThemeMode = preferences.getString(_themeModeKey);
    final themeMode = ThemeMode.values.firstWhere(
      (mode) => mode.name == savedThemeMode,
      orElse: () => ThemeMode.light,
    );
    final volumeNormalizationEnabled =
        preferences.getBool(_volumeNormalizationKey) ?? false;
    final playTrackOnSelection =
        preferences.getBool(_playTrackOnSelectionKey) ?? false;
    if (!mounted ||
        (fontChoice == _fontChoice &&
            fontScale == _fontScale &&
            themeMode == _themeMode &&
            volumeNormalizationEnabled == _volumeNormalizationEnabled &&
            playTrackOnSelection == _playTrackOnSelection)) {
      return;
    }

    setState(() {
      _fontChoice = fontChoice;
      _fontScale = fontScale;
      _themeMode = themeMode;
      _volumeNormalizationEnabled = volumeNormalizationEnabled;
      _playTrackOnSelection = playTrackOnSelection;
    });
  }

  Future<bool> _saveFontChoice(AppFontChoice fontChoice) async {
    setState(() {
      _fontChoice = fontChoice;
    });
    final preferences = await SharedPreferences.getInstance();
    return preferences.setString(_fontChoiceKey, fontChoice.name);
  }

  Future<bool> _saveFontScale(AppFontScale fontScale) async {
    setState(() {
      _fontScale = fontScale;
    });
    final preferences = await SharedPreferences.getInstance();
    return preferences.setString(_fontScaleKey, fontScale.name);
  }

  Future<bool> _saveThemeMode(ThemeMode themeMode) async {
    setState(() {
      _themeMode = themeMode;
    });
    final preferences = await SharedPreferences.getInstance();
    return preferences.setString(_themeModeKey, themeMode.name);
  }

  Future<bool> _saveVolumeNormalization(bool enabled) async {
    setState(() {
      _volumeNormalizationEnabled = enabled;
    });
    final preferences = await SharedPreferences.getInstance();
    return preferences.setBool(_volumeNormalizationKey, enabled);
  }

  Future<bool> _savePlayTrackOnSelection(bool enabled) async {
    setState(() {
      _playTrackOnSelection = enabled;
    });
    final preferences = await SharedPreferences.getInstance();
    return preferences.setBool(_playTrackOnSelectionKey, enabled);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF176B61),
      surface: const Color(0xFFF7F8FA),
    );
    final darkColorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF176B61),
      brightness: Brightness.dark,
    );
    final lightTheme = ThemeData(
      fontFamily: _fontChoice.fontFamily,
      colorScheme: colorScheme,
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xFFF7F8FA),
    );
    final darkTheme = ThemeData(
      fontFamily: _fontChoice.fontFamily,
      colorScheme: darkColorScheme,
      useMaterial3: true,
      scaffoldBackgroundColor: darkColorScheme.surface,
    );
    return MaterialApp(
      title: 'Dance Competition Music Player',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: _themeMode,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(_fontScale.factor)),
        child: child!,
      ),
      home: MusicDashboard(
        fontChoice: _fontChoice,
        onFontChoiceChanged: _saveFontChoice,
        fontScale: _fontScale,
        onFontScaleChanged: _saveFontScale,
        themeMode: _themeMode,
        onThemeModeChanged: _saveThemeMode,
        volumeNormalizationEnabled: _volumeNormalizationEnabled,
        onVolumeNormalizationChanged: _saveVolumeNormalization,
        playTrackOnSelection: _playTrackOnSelection,
        onPlayTrackOnSelectionChanged: _savePlayTrackOnSelection,
      ),
    );
  }
}

class MusicDashboard extends StatefulWidget {
  const MusicDashboard({
    required this.fontChoice,
    required this.onFontChoiceChanged,
    required this.fontScale,
    required this.onFontScaleChanged,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.volumeNormalizationEnabled,
    required this.onVolumeNormalizationChanged,
    required this.playTrackOnSelection,
    required this.onPlayTrackOnSelectionChanged,
    super.key,
  });

  final AppFontChoice fontChoice;
  final Future<bool> Function(AppFontChoice fontChoice) onFontChoiceChanged;
  final AppFontScale fontScale;
  final Future<bool> Function(AppFontScale fontScale) onFontScaleChanged;
  final ThemeMode themeMode;
  final Future<bool> Function(ThemeMode themeMode) onThemeModeChanged;
  final bool volumeNormalizationEnabled;
  final Future<bool> Function(bool enabled) onVolumeNormalizationChanged;
  final bool playTrackOnSelection;
  final Future<bool> Function(bool enabled) onPlayTrackOnSelectionChanged;

  @override
  State<MusicDashboard> createState() => _MusicDashboardState();
}

class _MusicDashboardState extends State<MusicDashboard> {
  static const _lastFolderLocationKey = 'lastMusicFolderLocation';
  static const _lastFolderNameKey = 'lastMusicFolderName';
  static const _includeSubfoldersKey = 'includeSubfolders';
  static const _customCompetitionDurationKey = 'customCompetitionDuration';

  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _library = MusicLibraryService();
  final _loudnessAnalyzer = MusicLoudnessAnalyzer();
  final _tempoAnalyzer = MusicTempoAnalyzer();
  final _playlistSearchController = TextEditingController();

  AudioPlayer? _audioPlayer;
  StreamSubscription<PlayerState>? _playerStateSubscription;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration>? _durationSubscription;
  StreamSubscription<void>? _completionSubscription;
  PreparedAudioTrack? _preparedAudioTrack;

  MusicFolder? _musicFolder;
  MusicFolderSelection? _lastFolderSelection;
  List<MusicTrack> _tracksInOrder = const [];
  MusicTrack? _selectedTrack;
  MusicTrack? _playingTrack;
  final Map<String, TrackTempoAnalysis> _tempoCache = {};
  final Map<String, double> _loudnessGainCache = {};
  TrackTempoAnalysis? _selectedTrackTempo;
  String? _tempoAnalysisError;
  int _tempoAnalysisRequestId = 0;
  int _loudnessAnalysisRequestId = 0;
  bool _isAnalyzingTempo = false;
  bool _includeSubfolders = true;
  bool _isScanning = false;
  bool _isPreparingTrack = false;
  bool _isPlaying = false;
  bool _isPaused = false;
  bool _isSeeking = false;
  int _playbackRequestId = 0;
  PlaybackMode _playbackMode = PlaybackMode.playNext;
  DashboardViewMode _viewMode = DashboardViewMode.player;
  DashboardDensity _dashboardDensity = DashboardDensity.normal;
  bool _isSidebarPinned = true;
  CompetitionTimerStatus _competitionTimerStatus = CompetitionTimerStatus.ready;
  double _volumeBoostProgress = 0;
  _CompetitionDurationChoice _competitionDurationChoice =
      _CompetitionDurationChoice.twoMinutes;
  Duration _competitionDuration = const Duration(minutes: 2);
  Duration _competitionRemaining = const Duration(minutes: 2);
  String _customDurationText = '1:30';
  bool _isCustomDurationValid = true;
  Duration _fadeOutDuration = const Duration(seconds: 5);
  int _playerVolumePercent = _maximumPlayerVolumePercent;
  int _volumeBoostPercent = _maximumVolumeBoostPercent;
  double _playbackRate = 1;
  double _fadeOutVolume = 1;
  Timer? _competitionTimer;
  Timer? _volumeBoostRampTimer;
  Timer? _peakHoldTimer;
  Timer? _fadeOutTimer;
  Duration _position = Duration.zero;
  Duration? _duration;
  double _loudnessGain = 1;

  @override
  void initState() {
    super.initState();
    unawaited(_restoreSavedPreferences());
  }

  Future<void> _chooseMusicFolder() async {
    final includeSubfolders = await showDialog<bool>(
      context: context,
      builder: (context) =>
          _FolderScanOptionsDialog(includeSubfolders: _includeSubfolders),
    );
    if (includeSubfolders == null || !mounted) {
      return;
    }

    setState(() {
      _isScanning = true;
    });

    try {
      final selection = await _library.pickFolder(
        initialSelection: _lastFolderSelection,
      );
      if (selection == null || !mounted) {
        return;
      }

      final folder = await _library.scanFolder(
        selection,
        includeSubfolders: includeSubfolders,
      );
      if (!mounted) {
        return;
      }

      await _stopPlayback();
      if (!mounted) {
        return;
      }

      await _saveLastMusicFolder(selection, includeSubfolders);
      _playlistSearchController.clear();
      setState(() {
        _musicFolder = folder;
        _lastFolderSelection = selection;
        _tracksInOrder = folder.tracksInDisplayOrder;
        _selectedTrack = null;
        _includeSubfolders = includeSubfolders;
      });
      _loadSelectedTrackTempo(null);
    } on FileSystemException catch (error) {
      _showFolderError(error.message);
    } on SafException catch (error) {
      _showFolderError(error.message);
    } on PlatformException catch (error) {
      _showFolderError(
        error.message ?? 'Der Ordner konnte nicht geöffnet werden.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isScanning = false;
        });
      }
    }
  }

  Future<void> _restoreSavedPreferences() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) {
      return;
    }

    final customDurationText = preferences.getString(
      _customCompetitionDurationKey,
    );
    if (customDurationText != null &&
        _parseCustomDuration(customDurationText) != null) {
      setState(() {
        _customDurationText = customDurationText.trim();
      });
    }

    final location = preferences.getString(_lastFolderLocationKey);
    if (location == null || location.isEmpty) {
      return;
    }

    final selection = Platform.isAndroid
        ? MusicFolderSelection.androidUri(
            name: preferences.getString(_lastFolderNameKey) ?? 'Musik',
            uri: location,
          )
        : MusicFolderSelection.local(location);
    final includeSubfolders =
        preferences.getBool(_includeSubfoldersKey) ?? true;
    setState(() {
      _isScanning = true;
    });

    try {
      final folder = await _library.scanFolder(
        selection,
        includeSubfolders: includeSubfolders,
      );
      if (!mounted) {
        return;
      }

      setState(() {
        _musicFolder = folder;
        _lastFolderSelection = selection;
        _tracksInOrder = folder.tracksInDisplayOrder;
        _includeSubfolders = includeSubfolders;
      });
    } on FileSystemException catch (error) {
      await _handleLastFolderRestoreError(error.message);
    } on SafException catch (error) {
      await _handleLastFolderRestoreError(error.message);
    } on PlatformException catch (error) {
      await _handleLastFolderRestoreError(
        error.message ??
            'Der zuletzt ausgewählte Ordner konnte nicht geöffnet werden.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isScanning = false;
        });
      }
    }
  }

  Future<void> _handleLastFolderRestoreError(String message) async {
    final preferences = await SharedPreferences.getInstance();
    final removed = await preferences.remove(_lastFolderLocationKey);
    await preferences.remove(_lastFolderNameKey);
    if (!mounted) {
      return;
    }

    setState(() {
      _lastFolderSelection = null;
    });
    _showFolderError(
      removed
          ? message
          : '$message Die gespeicherte Auswahl konnte nicht gelöscht werden.',
    );
  }

  Future<void> _saveLastMusicFolder(
    MusicFolderSelection selection,
    bool includeSubfolders,
  ) async {
    final location = selection.localPath ?? selection.contentUri;
    if (location == null) {
      _showFolderError('Der ausgewählte Ordner enthält keinen Speicherort.');
      return;
    }

    final preferences = await SharedPreferences.getInstance();
    final results = await Future.wait([
      preferences.setString(_lastFolderLocationKey, location),
      preferences.setString(_lastFolderNameKey, selection.name),
      preferences.setBool(_includeSubfoldersKey, includeSubfolders),
    ]);
    if (results.any((saved) => !saved)) {
      _showFolderError('Die Ordnerauswahl konnte nicht gespeichert werden.');
    }
  }

  Future<void> _saveCustomCompetitionDuration(String value) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _customCompetitionDurationKey,
      value,
    );
    if (!saved && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Die freie Zeit konnte nicht gespeichert werden.'),
          ),
        );
    }
  }

  void _showFolderError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Ordner konnte nicht gelesen werden: $message')),
      );
  }

  void _showTrackDetails(MusicTrack track) {
    final details = _library.readTrackDetails(track);
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (context) =>
            _TrackDetailsSheet(track: track, details: details),
      ),
    );
  }

  void _selectTrack(MusicTrack track) {
    if (_isPreparingTrack) {
      return;
    }

    if (_selectedTrack?.id == track.id) {
      return;
    }

    if (_playingTrack != null) {
      unawaited(_stopPlayback());
    }

    setState(() {
      _selectedTrack = track;
    });
    _loadSelectedTrackTempo(track);
  }

  void _loadSelectedTrackTempo(MusicTrack? track) {
    final requestId = ++_tempoAnalysisRequestId;
    if (track == null) {
      setState(() {
        _selectedTrackTempo = null;
        _tempoAnalysisError = null;
        _isAnalyzingTempo = false;
      });
      return;
    }

    final cachedAnalysis = _tempoCache[track.id];
    if (cachedAnalysis != null) {
      setState(() {
        _selectedTrackTempo = cachedAnalysis;
        _tempoAnalysisError = null;
        _isAnalyzingTempo = false;
      });
      return;
    }

    setState(() {
      _selectedTrackTempo = null;
      _tempoAnalysisError = null;
      _isAnalyzingTempo = true;
    });
    unawaited(_analyzeTrackTempo(track, requestId));
  }

  Future<void> _loadLoudnessGain(
    MusicTrack track,
    String path, {
    required bool enabled,
  }) async {
    final requestId = ++_loudnessAnalysisRequestId;
    if (!enabled) {
      if (mounted) {
        setState(() {
          _loudnessGain = 1;
        });
      }
      return;
    }

    final cachedGain = _loudnessGainCache[track.id];
    if (cachedGain != null) {
      if (mounted && _playingTrack?.id == track.id) {
        setState(() {
          _loudnessGain = cachedGain;
        });
      }
      return;
    }

    var gain = 1.0;
    try {
      gain = await _loudnessAnalyzer.analyze(path);
      _loudnessGainCache[track.id] = gain;
    } on AudioConversionException catch (error) {
      _showPlayerMessage(
        'Lautstärkeausgleich für diesen Titel nicht verfügbar: '
        '${error.message}',
      );
    } on FileSystemException catch (error) {
      _showPlayerMessage(
        'Lautstärkeausgleich für diesen Titel nicht verfügbar: '
        '${error.message}',
      );
    } on PlatformException catch (error) {
      _showPlayerMessage(
        'Lautstärkeausgleich für diesen Titel nicht verfügbar: '
        '${error.message ?? error.code}',
      );
    }

    if (!mounted ||
        requestId != _loudnessAnalysisRequestId ||
        _playingTrack?.id != track.id) {
      return;
    }
    setState(() {
      _loudnessGain = gain;
    });
  }

  Future<void> _analyzeTrackTempo(MusicTrack track, int requestId) async {
    PreparedAudioTrack? preparedTrack;
    TrackTempoAnalysis? analysis;
    String? errorMessage;

    try {
      preparedTrack = await _library.prepareTrackForPlayback(track);
      analysis = await _tempoAnalyzer.analyze(preparedTrack.path);
      _tempoCache[track.id] = analysis;
    } on AudioConversionException catch (error) {
      errorMessage = error.toString();
    } on FileSystemException catch (error) {
      errorMessage = error.message;
    } on PlatformException catch (error) {
      errorMessage = error.message ?? error.code;
    } on SafException catch (error) {
      errorMessage = error.message;
    } finally {
      if (preparedTrack != null) {
        try {
          await preparedTrack.dispose();
        } on FileSystemException catch (error) {
          _showPlayerMessage(
            'Temporäre Audiodatei konnte nicht gelöscht werden: '
            '${error.message}',
          );
        }
      }
    }

    if (!mounted || requestId != _tempoAnalysisRequestId) {
      return;
    }
    setState(() {
      _selectedTrackTempo = analysis;
      _tempoAnalysisError = errorMessage ?? analysis?.message;
      _isAnalyzingTempo = false;
    });
  }

  void _selectTrackFromPlaylist(MusicTrack track) {
    if (_isPreparingTrack) {
      return;
    }
    if (_playbackRate != 1 && _selectedTrack?.id != track.id) {
      unawaited(_confirmNormalSpeedAndPlay(track));
      return;
    }

    if (widget.playTrackOnSelection) {
      unawaited(_playTrack(track));
    } else {
      _selectTrack(track);
    }
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      _scaffoldKey.currentState?.closeDrawer();
    }
  }

  Future<void> _confirmNormalSpeedAndPlay(MusicTrack track) async {
    final shouldResetSpeed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Wiedergabegeschwindigkeit zurücksetzen?'),
        content: Text(
          'Die Geschwindigkeit ist auf ${_formatPlaybackRate(_playbackRate)} '
          'eingestellt. Soll auf Normaltempo (1×) zurückgesetzt und der '
          'ausgewählte Titel abgespielt werden?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Nicht Zurücksetzen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Normaltempo & abspielen'),
          ),
        ],
      ),
    );
    if (shouldResetSpeed == null || !mounted) {
      return;
    }

    if (shouldResetSpeed) {
      _setPlaybackRate(1);
    }
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      _scaffoldKey.currentState?.closeDrawer();
    }
    await _playTrack(track);
  }

  void _setSidebarPinned(bool isPinned) {
    setState(() {
      _isSidebarPinned = isPinned;
    });
    if (isPinned) {
      _scaffoldKey.currentState?.closeDrawer();
    }
  }

  AudioPlayer _getAudioPlayer() {
    final existingPlayer = _audioPlayer;
    if (existingPlayer != null) {
      return existingPlayer;
    }

    final player = AudioPlayer();
    _audioPlayer = player;
    _playerStateSubscription = player.onPlayerStateChanged.listen((state) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isPlaying = state == PlayerState.playing;
        _isPaused = state == PlayerState.paused;
      });
    });
    _positionSubscription = player.onPositionChanged.listen((position) {
      if (!mounted || _isSeeking) {
        return;
      }
      setState(() {
        _position = position;
      });
    });
    _durationSubscription = player.onDurationChanged.listen((duration) {
      if (!mounted) {
        return;
      }
      setState(() {
        _duration = duration;
      });
    });
    _completionSubscription = player.onPlayerComplete.listen((_) {
      unawaited(_handlePlaybackCompletion());
    });

    return player;
  }

  Future<void> _togglePlayback() async {
    final track = _selectedTrack;
    if (track == null || _isPreparingTrack) {
      return;
    }

    final player = _audioPlayer;
    try {
      if (player != null &&
          _playingTrack?.id == track.id &&
          player.state == PlayerState.playing) {
        await player.pause();
      } else if (player != null &&
          _playingTrack?.id == track.id &&
          player.state == PlayerState.paused) {
        await player.resume();
      } else {
        await _playTrack(track);
      }
    } on PlatformException catch (error) {
      _showPlaybackError(error.message ?? error.code);
    }
  }

  Future<void> _playTrack(
    MusicTrack track, {
    bool reusePreparedTrack = false,
  }) async {
    if (_isPreparingTrack) {
      return;
    }

    final requestId = ++_playbackRequestId;
    PreparedAudioTrack? preparedTrack;
    if (reusePreparedTrack && _playingTrack?.id == track.id) {
      preparedTrack = _preparedAudioTrack;
    }

    setState(() {
      _isPreparingTrack = true;
      _isSeeking = false;
      if (_competitionTimerStatus == CompetitionTimerStatus.finished) {
        _competitionTimerStatus = CompetitionTimerStatus.ready;
        _competitionRemaining = _competitionDuration;
      }
    });

    try {
      final player = _getAudioPlayer();
      await player.stop();
      if (preparedTrack == null) {
        await _releasePreparedAudioTrack();
        preparedTrack = await _library.prepareTrackForPlayback(track);
      }
      if (!mounted || requestId != _playbackRequestId) {
        if (!identical(preparedTrack, _preparedAudioTrack)) {
          await preparedTrack.dispose();
        }
        return;
      }

      _preparedAudioTrack = preparedTrack;
      setState(() {
        _selectedTrack = track;
        _playingTrack = track;
        _position = Duration.zero;
        _duration = null;
        _isPlaying = false;
        _isPaused = false;
      });
      _loadSelectedTrackTempo(track);
      await _loadLoudnessGain(
        track,
        preparedTrack.path,
        enabled: widget.volumeNormalizationEnabled,
      );
      if (!mounted || requestId != _playbackRequestId) {
        return;
      }

      await player.play(
        DeviceFileSource(preparedTrack.path),
        volume: _effectivePlaybackVolume(_currentPlaybackVolume),
      );
      if (_playbackRate != 1) {
        await _applyPlaybackRate(_playbackRate);
      }
      await _applyPlaybackVolume(_currentPlaybackVolume);
    } on PlatformException catch (error) {
      _showPlaybackError(error.message ?? error.code);
    } on FileSystemException catch (error) {
      _showPlaybackError(error.message);
    } on SafException catch (error) {
      _showPlaybackError(error.message);
    } finally {
      if (mounted && requestId == _playbackRequestId) {
        setState(() {
          _isPreparingTrack = false;
        });
      }
    }
  }

  Future<void> _stopPlayback({bool resetCompetitionTimer = true}) async {
    ++_playbackRequestId;
    _competitionTimer?.cancel();
    _volumeBoostRampTimer?.cancel();
    _peakHoldTimer?.cancel();
    _fadeOutTimer?.cancel();
    if (mounted) {
      setState(() {
        _competitionTimerStatus = resetCompetitionTimer
            ? CompetitionTimerStatus.ready
            : CompetitionTimerStatus.finished;
        _competitionRemaining = resetCompetitionTimer
            ? _competitionDuration
            : Duration.zero;
        _volumeBoostProgress = 0;
        _fadeOutVolume = 1;
      });
    }

    try {
      final player = _audioPlayer;
      if (player != null) {
        await player.stop();
      }
      await _releasePreparedAudioTrack();
      if (!mounted) {
        return;
      }

      setState(() {
        _playingTrack = null;
        _isPreparingTrack = false;
        _isPlaying = false;
        _isPaused = false;
        _isSeeking = false;
        _position = Duration.zero;
        _duration = null;
      });
    } on PlatformException catch (error) {
      _showPlaybackError(error.message ?? error.code);
    } on FileSystemException catch (error) {
      _showPlaybackError(error.message);
    }
  }

  Future<void> _playAdjacentTrack(int offset) async {
    if (_isPreparingTrack) {
      return;
    }

    final trackQueue = _getPlaybackQueue(_selectedTrack);
    if (trackQueue.isEmpty) {
      return;
    }

    final selectedIndex = _selectedTrack == null
        ? -1
        : trackQueue.indexWhere((track) => track.id == _selectedTrack!.id);
    final nextIndex = selectedIndex < 0
        ? (offset > 0 ? 0 : -1)
        : selectedIndex + offset;
    if (nextIndex < 0 || nextIndex >= trackQueue.length) {
      _showPlayerMessage(
        offset > 0
            ? 'Das Ende dieses Ordners ist erreicht.'
            : 'Der Anfang dieses Ordners ist erreicht.',
      );
      return;
    }

    await _playTrack(trackQueue[nextIndex]);
  }

  void _previewSeek(Duration position) {
    if (!mounted) {
      return;
    }

    setState(() {
      _isSeeking = true;
      _position = position;
    });
  }

  Future<void> _seekTo(Duration position) async {
    final player = _audioPlayer;
    if (player == null) {
      return;
    }

    try {
      await player.seek(position);
    } on PlatformException catch (error) {
      _showPlaybackError(error.message ?? error.code);
    } finally {
      if (mounted) {
        setState(() {
          _isSeeking = false;
          _position = position;
        });
      }
    }
  }

  List<MusicTrack> _getPlaybackQueue(MusicTrack? track) {
    final folder = _musicFolder;
    if (track == null || folder == null) {
      return _tracksInOrder;
    }

    final separatorIndex = track.relativePath.lastIndexOf('/');
    final folderPath = separatorIndex < 0
        ? ''
        : track.relativePath.substring(0, separatorIndex);
    return folder.tracksInSubtree(folderPath);
  }

  Future<void> _handlePlaybackCompletion() async {
    final track = _playingTrack;
    if (track == null || !mounted) {
      return;
    }

    switch (_playbackMode) {
      case PlaybackMode.playNext:
        final trackQueue = _getPlaybackQueue(track);
        final currentIndex = trackQueue.indexWhere(
          (queuedTrack) => queuedTrack.id == track.id,
        );
        if (currentIndex >= 0 && currentIndex < trackQueue.length - 1) {
          final nextTrack = trackQueue[currentIndex + 1];
          if (_playbackRate != 1) {
            await _confirmNormalSpeedAndPlay(nextTrack);
          } else {
            await _playTrack(nextTrack);
          }
        } else {
          await _stopPlayback();
        }
        return;
      case PlaybackMode.singleTrack:
        await _stopPlayback();
        return;
      case PlaybackMode.repeatCurrent:
        await _playTrack(track, reusePreparedTrack: true);
        return;
    }
  }

  void _showPlaybackError(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Wiedergabe fehlgeschlagen: $message')),
      );
  }

  void _showPlayerMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _releasePreparedAudioTrack() async {
    final preparedTrack = _preparedAudioTrack;
    _preparedAudioTrack = null;
    if (preparedTrack != null) {
      await preparedTrack.dispose();
    }
  }

  @override
  void dispose() {
    _competitionTimer?.cancel();
    _volumeBoostRampTimer?.cancel();
    _peakHoldTimer?.cancel();
    _fadeOutTimer?.cancel();
    _playlistSearchController.dispose();
    unawaited(_disposeAudioPlayer());
    super.dispose();
  }

  Future<void> _disposeAudioPlayer() async {
    await _playerStateSubscription?.cancel();
    await _positionSubscription?.cancel();
    await _durationSubscription?.cancel();
    await _completionSubscription?.cancel();
    await _audioPlayer?.dispose();
    await _releasePreparedAudioTrack();
  }

  int get _selectedTrackIndex {
    final track = _selectedTrack;
    if (track == null) {
      return -1;
    }
    return _getPlaybackQueue(track)
        .indexWhere((queuedTrack) => queuedTrack.id == track.id);
  }

  int get _selectedQueueLength => _getPlaybackQueue(_selectedTrack).length;

  bool get _canPlayNext => _selectedTrack == null
      ? _selectedQueueLength > 0
      : _selectedTrackIndex >= 0 &&
            _selectedTrackIndex < _selectedQueueLength - 1;

  bool get _canPlayPrevious => _selectedTrackIndex > 0;

  double get _normalPlaybackVolume => _playerVolumePercent / 100;

  double _effectivePlaybackVolume(double volume) =>
      (volume * _loudnessGain).clamp(0, 1).toDouble();

  bool get _isCompetitionTimerActive =>
      _competitionTimerStatus == CompetitionTimerStatus.running ||
      _competitionTimerStatus == CompetitionTimerStatus.boosting ||
      _competitionTimerStatus == CompetitionTimerStatus.holdingPeak ||
      _competitionTimerStatus == CompetitionTimerStatus.fadingOut;

  int get _competitionPlaybackVolumePercent =>
      (_playerVolumePercent + _volumeBoostPercent)
          .clamp(0, _maximumTimerVolumePercent)
          .toInt();

  double get _currentPlaybackVolume => switch (_competitionTimerStatus) {
    CompetitionTimerStatus.running => _normalPlaybackVolume,
    CompetitionTimerStatus.boosting =>
      _normalPlaybackVolume +
          ((_competitionPlaybackVolumePercent / 100) - _normalPlaybackVolume) *
              _volumeBoostProgress,
    CompetitionTimerStatus.holdingPeak =>
      _competitionPlaybackVolumePercent / 100,
    CompetitionTimerStatus.fadingOut =>
      (_competitionPlaybackVolumePercent / 100) * _fadeOutVolume,
    _ => _normalPlaybackVolume,
  };

  Duration? _parseCustomDuration(String value) {
    final match = RegExp(r'^(\d+):([0-5]\d)$').firstMatch(value.trim());
    if (match == null) {
      return null;
    }

    final minutes = int.tryParse(match.group(1)!);
    final seconds = int.tryParse(match.group(2)!);
    if (minutes == null || seconds == null) {
      return null;
    }
    final duration = Duration(minutes: minutes, seconds: seconds);
    return duration == Duration.zero ? null : duration;
  }

  void _setCompetitionDurationChoice(_CompetitionDurationChoice choice) {
    if (_isCompetitionTimerActive) {
      return;
    }

    final duration = switch (choice) {
      _CompetitionDurationChoice.oneMinute => const Duration(minutes: 1),
      _CompetitionDurationChoice.oneMinuteThirtySeconds => const Duration(
        minutes: 1,
        seconds: 30,
      ),
      _CompetitionDurationChoice.twoMinutes => const Duration(minutes: 2),
      _CompetitionDurationChoice.twoMinutesThirtySeconds => const Duration(
        minutes: 2,
        seconds: 30,
      ),
      _CompetitionDurationChoice.threeMinutes => const Duration(minutes: 3),
      _CompetitionDurationChoice.custom => _parseCustomDuration(
        _customDurationText,
      ),
    };

    _competitionTimer?.cancel();
    setState(() {
      _competitionDurationChoice = choice;
      _isCustomDurationValid = duration != null;
      if (duration != null) {
        _competitionDuration = duration;
        _competitionRemaining = duration;
      }
      _competitionTimerStatus = CompetitionTimerStatus.ready;
    });
    unawaited(_applyPlaybackVolume(_normalPlaybackVolume));
  }

  void _setCustomDuration(String value) {
    if (_isCompetitionTimerActive) {
      return;
    }

    final duration = _parseCustomDuration(value);
    setState(() {
      _customDurationText = value;
      _isCustomDurationValid = duration != null;
      if (duration != null) {
        _competitionDuration = duration;
        _competitionRemaining = duration;
        _competitionTimerStatus = CompetitionTimerStatus.ready;
      }
    });
    if (duration != null) {
      unawaited(_saveCustomCompetitionDuration(value.trim()));
    }
  }

  void _setFadeOutDuration(int seconds) {
    if (_isCompetitionTimerActive) {
      return;
    }
    setState(() {
      _fadeOutDuration = Duration(seconds: seconds);
    });
  }

  void _setVolumeBoost(int percent) {
    final limitedPercent = percent.clamp(0, _maximumVolumeBoostPercent).toInt();
    setState(() {
      _volumeBoostPercent = limitedPercent;
    });
    if (!_isCompetitionTimerActive) {
      unawaited(_applyPlaybackVolume(_normalPlaybackVolume));
    }
  }

  void _setPlayerVolume(int percent) {
    final limitedPercent = percent
        .clamp(0, _maximumPlayerVolumePercent)
        .toInt();
    setState(() {
      _playerVolumePercent = limitedPercent;
    });
    if (!_isCompetitionTimerActive) {
      unawaited(_applyPlaybackVolume(_normalPlaybackVolume));
    }
  }

  Future<void> _startCompetitionTimer() async {
    if (!_isPlaying || !_isCustomDurationValid || _isCompetitionTimerActive) {
      return;
    }

    final remaining =
        _competitionTimerStatus == CompetitionTimerStatus.paused &&
            _competitionRemaining > Duration.zero
        ? _competitionRemaining
        : _competitionDuration;
    setState(() {
      _competitionRemaining = remaining;
      _competitionTimerStatus = CompetitionTimerStatus.running;
      _volumeBoostProgress = 0;
    });
    await _applyPlaybackVolume(_currentPlaybackVolume);
    if (!mounted || _competitionTimerStatus != CompetitionTimerStatus.running) {
      return;
    }

    _competitionTimer?.cancel();
    _competitionTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      final remainingTime = _competitionRemaining - const Duration(seconds: 1);
      if (remainingTime <= Duration.zero) {
        timer.cancel();
        setState(() {
          _competitionRemaining = Duration.zero;
          _competitionTimerStatus = CompetitionTimerStatus.boosting;
          _volumeBoostProgress = 0;
          _fadeOutVolume = 1;
        });
        _beginVolumeBoostRamp();
        return;
      }

      setState(() {
        _competitionRemaining = remainingTime;
      });
    });
  }

  void _pauseCompetitionTimer() {
    if (_competitionTimerStatus != CompetitionTimerStatus.running) {
      return;
    }

    _competitionTimer?.cancel();
    setState(() {
      _competitionTimerStatus = CompetitionTimerStatus.paused;
    });
    unawaited(_applyPlaybackVolume(_normalPlaybackVolume));
  }

  void _resetCompetitionTimer() {
    _competitionTimer?.cancel();
    _volumeBoostRampTimer?.cancel();
    _peakHoldTimer?.cancel();
    _fadeOutTimer?.cancel();
    setState(() {
      _competitionRemaining = _competitionDuration;
      _competitionTimerStatus = CompetitionTimerStatus.ready;
      _volumeBoostProgress = 0;
      _fadeOutVolume = 1;
    });
    unawaited(_applyPlaybackVolume(_normalPlaybackVolume));
  }

  void _beginVolumeBoostRamp() {
    _volumeBoostRampTimer?.cancel();
    final stopwatch = Stopwatch()..start();
    _volumeBoostRampTimer = Timer.periodic(_volumeBoostRampInterval, (timer) {
      if (!mounted ||
          _competitionTimerStatus != CompetitionTimerStatus.boosting) {
        timer.cancel();
        return;
      }

      final progress =
          (stopwatch.elapsedMicroseconds /
                  _volumeBoostRampDuration.inMicroseconds)
              .clamp(0, 1)
              .toDouble();
      setState(() {
        _volumeBoostProgress = progress;
        if (progress >= 1) {
          _competitionTimerStatus = CompetitionTimerStatus.holdingPeak;
        }
      });
      unawaited(_applyPlaybackVolume(_currentPlaybackVolume));

      if (progress >= 1) {
        timer.cancel();
        _volumeBoostRampTimer = null;
        _peakHoldTimer?.cancel();
        _peakHoldTimer = Timer(_peakVolumeHoldDuration, () {
          _peakHoldTimer = null;
          if (!mounted ||
              _competitionTimerStatus != CompetitionTimerStatus.holdingPeak) {
            return;
          }

          setState(() {
            _competitionTimerStatus = CompetitionTimerStatus.fadingOut;
          });
          _beginFadeOut();
        });
      }
    });
  }

  void _beginFadeOut() {
    _fadeOutTimer?.cancel();
    final fadeDuration = _fadeOutDuration;
    if (fadeDuration <= Duration.zero) {
      unawaited(_finishCompetitionTimer());
      return;
    }

    final stopwatch = Stopwatch()..start();
    _fadeOutTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      final progress =
          (stopwatch.elapsedMilliseconds / fadeDuration.inMilliseconds)
              .clamp(0, 1)
              .toDouble();
      setState(() {
        _fadeOutVolume = 1 - progress;
      });
      unawaited(_applyPlaybackVolume(_currentPlaybackVolume));

      if (progress >= 1) {
        timer.cancel();
        unawaited(_finishCompetitionTimer());
      }
    });
  }

  Future<void> _finishCompetitionTimer() async {
    _fadeOutTimer?.cancel();
    await _applyPlaybackVolume(0);
    await _stopPlayback(resetCompetitionTimer: false);
  }

  Future<void> _applyPlaybackVolume(double volume) async {
    final player = _audioPlayer;
    if (player == null) {
      return;
    }

    try {
      await player.setVolume(_effectivePlaybackVolume(volume));
    } on PlatformException catch (error) {
      _showPlaybackError(error.message ?? error.code);
    }
  }

  void _setPlaybackRate(double playbackRate) {
    final rate = playbackRate
        .clamp(_minimumPlaybackRate, _maximumPlaybackRate)
        .toDouble();
    setState(() {
      _playbackRate = rate;
    });

    if (_playingTrack != null && !_isPreparingTrack) {
      unawaited(_applyPlaybackRate(rate));
    }
  }

  Future<void> _applyPlaybackRate(double playbackRate) async {
    final player = _audioPlayer;
    if (player == null) {
      return;
    }

    try {
      await player.setPlaybackRate(playbackRate);
    } on PlatformException catch (error) {
      _showPlaybackError(error.message ?? error.code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWideScreen = MediaQuery.sizeOf(context).width >= 760;
    return Scaffold(
      key: _scaffoldKey,
      drawer: isWideScreen && _isSidebarPinned
          ? null
          : _buildPlaylistDrawer(showPinControl: isWideScreen),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 760) {
              return _buildCompactLayout();
            }

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  child: _buildTopControls(
                    showPlaylistButton: !_isSidebarPinned,
                  ),
                ),
                Expanded(
                  child: Row(
                    children: [
                      if (_isSidebarPinned) ...[
                        SizedBox(
                          width: 340,
                          child: _buildPlaylistPanel(
                            compact: false,
                            showPinControl: true,
                          ),
                        ),
                        const VerticalDivider(width: 1, thickness: 1),
                      ],
                      Expanded(
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: _buildViewModeSelector(),
                            ),
                            Expanded(
                              child: _buildViewModeContent(compact: false),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildCompactLayout() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTopControls(showPlaylistButton: true),
          const SizedBox(height: 16),
          _buildViewModeSelector(),
          const SizedBox(height: 16),
          _buildViewModeContent(compact: true),
        ],
      ),
    );
  }

  Widget _buildTopControls({required bool showPlaylistButton}) {
    final playlistButton = FilledButton.tonalIcon(
      key: const ValueKey('open-playlist-drawer-button'),
      onPressed: () => _scaffoldKey.currentState?.openDrawer(),
      icon: const Icon(Icons.queue_music_rounded),
      label: const Text('Musikliste'),
    );

    if (showPlaylistButton && MediaQuery.sizeOf(context).width < 520) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(alignment: Alignment.centerLeft, child: playlistButton),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                if (_selectedTrack != null) _buildTempoReadout(),
                _buildSettingsMenu(),
              ],
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        if (showPlaylistButton) ...[playlistButton, const SizedBox(width: 8)],
        const Spacer(),
        if (_selectedTrack != null) ...[
          _buildTempoReadout(),
          const SizedBox(width: 8),
        ],
        _buildSettingsMenu(),
      ],
    );
  }

  Widget _buildTempoReadout() {
    final theme = Theme.of(context);
    final tempo = _selectedTrackTempo?.tempo;
    final effectiveBpm = tempo == null
        ? null
        : (tempo.bpm * _playbackRate).round();
    final bpmLabel = _isAnalyzingTempo
        ? '… BPM'
        : effectiveBpm == null
        ? '— BPM'
        : '$effectiveBpm BPM';
    final source = switch (tempo?.source) {
      TrackTempoSource.fileTags => 'Datei-Tag',
      TrackTempoSource.audioAnalysis => 'Audioanalyse',
      null => null,
    };
    final tooltip =
        _tempoAnalysisError ??
        (source == null
            ? 'Schläge pro Minute werden ermittelt.'
            : 'BPM aus $source');

    return Tooltip(
      message: tooltip,
      child: Semantics(
        key: const ValueKey('selected-track-tempo-readout'),
        label: bpmLabel,
        child: Text(
          bpmLabel,
          maxLines: 1,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }

  Widget _buildPlaylistDrawer({required bool showPinControl}) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    return Drawer(
      width: screenWidth < 380 ? screenWidth * 0.9 : 340,
      child: SafeArea(
        child: _buildPlaylistPanel(
          compact: false,
          showPinControl: showPinControl,
        ),
      ),
    );
  }

  Widget _buildSettingsMenu() {
    return MenuAnchor(
      menuChildren: [
        SubmenuButton(
          menuChildren: [
            for (final density in [
              DashboardDensity.compact,
              DashboardDensity.normal,
            ])
              MenuItemButton(
                leadingIcon: _dashboardDensity == density
                    ? const Icon(Icons.check_rounded)
                    : null,
                onPressed: () {
                  setState(() {
                    _dashboardDensity = density;
                  });
                },
                child: Text(
                  density == DashboardDensity.compact ? 'Kompakt' : 'Normal',
                ),
              ),
            const Divider(),
            for (final themeMode in [ThemeMode.light, ThemeMode.dark])
              MenuItemButton(
                leadingIcon: widget.themeMode == themeMode
                    ? const Icon(Icons.check_rounded)
                    : null,
                onPressed: () => unawaited(_selectThemeMode(themeMode)),
                child: Text(themeMode == ThemeMode.light ? 'Hell' : 'Dunkel'),
              ),
          ],
          child: const Text('Ansicht'),
        ),
        SubmenuButton(
          menuChildren: [
            CheckboxMenuButton(
              key: const ValueKey('volume-normalization-setting'),
              value: widget.volumeNormalizationEnabled,
              onChanged: (enabled) =>
                  unawaited(_selectVolumeNormalization(enabled ?? false)),
              child: const Text('Lautstärkeausgleich'),
            ),
            CheckboxMenuButton(
              key: const ValueKey('play-track-on-selection-setting'),
              value: widget.playTrackOnSelection,
              onChanged: (enabled) =>
                  unawaited(_selectPlayTrackOnSelection(enabled ?? false)),
              child: const Text('Titel beim Anklicken abspielen'),
            ),
          ],
          child: const Text('Wiedergabe'),
        ),
        SubmenuButton(
          menuChildren: [
            SubmenuButton(
              menuChildren: [
                for (final fontChoice in [
                  AppFontChoice.lobster,
                  AppFontChoice.serif,
                  AppFontChoice.sansSerif,
                  AppFontChoice.monospace,
                ])
                  MenuItemButton(
                    leadingIcon: widget.fontChoice == fontChoice
                        ? const Icon(Icons.check_rounded)
                        : null,
                    onPressed: () => unawaited(_selectFontChoice(fontChoice)),
                    child: Text(
                      fontChoice.label,
                      style: TextStyle(fontFamily: fontChoice.fontFamily),
                    ),
                  ),
              ],
              child: const Text('Schriftart'),
            ),
            SubmenuButton(
              menuChildren: [
                for (final fontScale in AppFontScale.values)
                  MenuItemButton(
                    leadingIcon: widget.fontScale == fontScale
                        ? const Icon(Icons.check_rounded)
                        : null,
                    onPressed: () => unawaited(_selectFontScale(fontScale)),
                    child: Text(fontScale.label),
                  ),
              ],
              child: const Text('Schriftgröße'),
            ),
          ],
          child: const Text('Schrift'),
        ),
        SubmenuButton(
          menuChildren: [
            MenuItemButton(
              onPressed: () => unawaited(_showDanceTempos()),
              child: const Text('Geschwindigkeit der einzelnen Tänze'),
            ),
          ],
          child: const Text('TSO-Informationen'),
        ),
      ],
      builder: (context, controller, child) => IconButton(
        key: const ValueKey('settings-menu'),
        tooltip: 'Einstellungen',
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        icon: const Icon(Icons.settings_rounded),
      ),
    );
  }

  Future<void> _showDanceTempos() async {
    await showDialog<void>(
      context: context,
      builder: (context) => const _DanceTempoDialog(),
    );
  }

  Future<void> _selectFontChoice(AppFontChoice fontChoice) async {
    final saved = await widget.onFontChoiceChanged(fontChoice);
    if (!saved && mounted) {
      _showPlayerMessage('Die Schriftart konnte nicht gespeichert werden.');
    }
  }

  Future<void> _selectFontScale(AppFontScale fontScale) async {
    final saved = await widget.onFontScaleChanged(fontScale);
    if (!saved && mounted) {
      _showPlayerMessage('Die Schriftgröße konnte nicht gespeichert werden.');
    }
  }

  Future<void> _selectThemeMode(ThemeMode themeMode) async {
    final saved = await widget.onThemeModeChanged(themeMode);
    if (!saved && mounted) {
      _showPlayerMessage('Die Ansicht konnte nicht gespeichert werden.');
    }
  }

  Future<void> _selectVolumeNormalization(bool enabled) async {
    final saved = await widget.onVolumeNormalizationChanged(enabled);
    if (!saved && mounted) {
      _showPlayerMessage(
        'Der Lautstärkeausgleich konnte nicht gespeichert werden.',
      );
    }

    if (!enabled) {
      ++_loudnessAnalysisRequestId;
      if (mounted) {
        setState(() {
          _loudnessGain = 1;
        });
      }
      await _applyPlaybackVolume(_currentPlaybackVolume);
      return;
    }

    final track = _playingTrack;
    final preparedTrack = _preparedAudioTrack;
    if (track != null && preparedTrack != null) {
      await _loadLoudnessGain(track, preparedTrack.path, enabled: enabled);
      await _applyPlaybackVolume(_currentPlaybackVolume);
    }
  }

  Future<void> _selectPlayTrackOnSelection(bool enabled) async {
    final saved = await widget.onPlayTrackOnSelectionChanged(enabled);
    if (!saved && mounted) {
      _showPlayerMessage(
        'Die Wiedergabeoption konnte nicht gespeichert werden.',
      );
    }
  }

  Widget _buildViewModeSelector() {
    final showIcons = MediaQuery.sizeOf(context).width >= 420;
    return SegmentedButton<DashboardViewMode>(
      segments: [
        ButtonSegment(
          value: DashboardViewMode.player,
          label: Text('Player'),
          icon: showIcons ? const Icon(Icons.music_note_rounded) : null,
        ),
        ButtonSegment(
          value: DashboardViewMode.competition,
          label: Text('Wettkampf'),
          icon: showIcons ? const Icon(Icons.emoji_events_outlined) : null,
        ),
        ButtonSegment(
          value: DashboardViewMode.training,
          label: Text('Training'),
          icon: showIcons ? const Icon(Icons.speed_rounded) : null,
        ),
      ],
      showSelectedIcon: false,
      selected: {_viewMode},
      onSelectionChanged: (selection) {
        setState(() {
          _viewMode = selection.first;
        });
      },
    );
  }

  Widget _buildViewModeContent({required bool compact}) {
    return switch (_viewMode) {
      DashboardViewMode.player => _buildPlayerPanel(compact: compact),
      DashboardViewMode.competition => _buildCompetitionModeContent(
        compact: compact,
      ),
      DashboardViewMode.training => _buildSpeedModeContent(compact: compact),
    };
  }

  Widget _buildCompetitionModeContent({required bool compact}) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [_buildPlayerPanel(compact: true), _buildCompetitionPanel()],
    );
    if (compact) {
      return content;
    }
    return SingleChildScrollView(child: content);
  }

  Widget _buildSpeedModeContent({required bool compact}) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildPlayerPanel(compact: true),
        _PlaybackSpeedPanel(
          playbackRate: _playbackRate,
          dense: _dashboardDensity == DashboardDensity.compact,
          onPlaybackRateChanged: _setPlaybackRate,
        ),
      ],
    );
    if (compact) {
      return content;
    }
    return SingleChildScrollView(child: content);
  }

  Widget _buildCompetitionPanel() {
    return _CompetitionPanel(
      durationChoice: _competitionDurationChoice,
      customDurationText: _customDurationText,
      isCustomDurationValid: _isCustomDurationValid,
      remaining: _competitionRemaining,
      timerStatus: _competitionTimerStatus,
      fadeOutSeconds: _fadeOutDuration.inSeconds,
      volumeBoostPercent: _volumeBoostPercent,
      playerVolumePercent: _playerVolumeDisplayPercent(_playerVolumePercent),
      timerVolumePercent: _competitionPlaybackVolumePercent,
      dense: _dashboardDensity == DashboardDensity.compact,
      isMusicPlaying: _isPlaying,
      onDurationChoiceChanged: _setCompetitionDurationChoice,
      onCustomDurationChanged: _setCustomDuration,
      onFadeOutChanged: _setFadeOutDuration,
      onVolumeBoostChanged: _setVolumeBoost,
      onStart: _startCompetitionTimer,
      onStop: _pauseCompetitionTimer,
      onReset: _resetCompetitionTimer,
    );
  }

  Widget _buildPlaylistPanel({
    required bool compact,
    bool showPinControl = false,
  }) {
    return PlaylistPanel(
      folder: _musicFolder,
      selectedTrack: _selectedTrack,
      isScanning: _isScanning,
      compact: compact,
      dense: _dashboardDensity == DashboardDensity.compact,
      isPinned: _isSidebarPinned,
      showPinControl: showPinControl,
      onSidebarPinChanged: _setSidebarPinned,
      searchController: _playlistSearchController,
      onSearchChanged: (_) => setState(() {}),
      onChooseFolder: _chooseMusicFolder,
      onTrackSelected: _selectTrackFromPlaylist,
      onTrackLongPressed: _showTrackDetails,
    );
  }

  Widget _buildPlayerPanel({required bool compact}) {
    return PlayerPanel(
      track: _selectedTrack,
      compact: compact,
      dense: _dashboardDensity == DashboardDensity.compact,
      position: _position,
      duration: _duration,
      isPlaying: _isPlaying,
      isPaused: _isPaused,
      isPreparing: _isPreparingTrack,
      playerVolumePercent: _playerVolumePercent,
      canAdjustVolume: !_isCompetitionTimerActive,
      playbackMode: _playbackMode,
      canStop: _playingTrack != null || _isPreparingTrack,
      canPlayPrevious: _canPlayPrevious,
      canPlayNext: _canPlayNext,
      onPlayPause: _togglePlayback,
      onStop: _stopPlayback,
      onPrevious: () => _playAdjacentTrack(-1),
      onNext: () => _playAdjacentTrack(1),
      onPlaybackModeChanged: (mode) {
        setState(() {
          _playbackMode = mode;
        });
      },
      onSeekPreview: _previewSeek,
      onSeek: _seekTo,
      onVolumeChanged: _setPlayerVolume,
    );
  }
}

class _DanceTempoDialog extends StatelessWidget {
  const _DanceTempoDialog();

  static const _standardTempos = [
    ('Langsamer Walzer', '28-30'),
    ('Tango', '31-33'),
    ('Wiener Walzer', '58-60'),
    ('Slowfox', '28-30'),
    ('Quickstep', '50-52'),
  ];

  static const _latinTempos = [
    ('Samba', '50-52'),
    ('Cha-Cha-Cha', '30-32'),
    ('Rumba', '25-27'),
    ('Paso Doble', '60-62'),
    ('Jive', '42-44'),
  ];

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Geschwindigkeit der einzelnen Tänze'),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Allgemeine Turnier-Richtwerte in Takten pro Minute '
                '(nicht klassenabhängig).',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              _buildTempoSection(context, 'Standard', _standardTempos),
              const SizedBox(height: 12),
              _buildTempoSection(context, 'Latein', _latinTempos),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Schließen'),
        ),
      ],
    );
  }

  Widget _buildTempoSection(
    BuildContext context,
    String title,
    List<(String, String)> tempos,
  ) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: theme.textTheme.titleSmall),
        const Divider(height: 12),
        for (final (dance, tempo) in tempos)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(child: Text(dance)),
                Text(
                  '$tempo Takte/Min.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _FolderScanOptionsDialog extends StatefulWidget {
  const _FolderScanOptionsDialog({required this.includeSubfolders});

  final bool includeSubfolders;

  @override
  State<_FolderScanOptionsDialog> createState() =>
      _FolderScanOptionsDialogState();
}

class _FolderScanOptionsDialogState extends State<_FolderScanOptionsDialog> {
  late bool _includeSubfolders;

  @override
  void initState() {
    super.initState();
    _includeSubfolders = widget.includeSubfolders;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Musikordner auswählen'),
      content: CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: _includeSubfolders,
        onChanged: (value) {
          setState(() {
            _includeSubfolders = value ?? false;
          });
        },
        title: const Text('Unterordner durchsuchen'),
        subtitle: const Text('Musiktitel aus allen Ebenen anzeigen'),
        controlAffinity: ListTileControlAffinity.leading,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, _includeSubfolders),
          icon: const Icon(Icons.folder_open_rounded),
          label: const Text('Ordner wählen'),
        ),
      ],
    );
  }
}

class PlaylistPanel extends StatelessWidget {
  const PlaylistPanel({
    required this.folder,
    required this.selectedTrack,
    required this.isScanning,
    required this.compact,
    required this.onChooseFolder,
    required this.onTrackSelected,
    required this.onTrackLongPressed,
    this.isPinned = false,
    this.showPinControl = false,
    this.onSidebarPinChanged,
    this.dense = false,
    required this.searchController,
    required this.onSearchChanged,
    super.key,
  });

  final MusicFolder? folder;
  final MusicTrack? selectedTrack;
  final bool isScanning;
  final bool compact;
  final bool dense;
  final VoidCallback onChooseFolder;
  final ValueChanged<MusicTrack> onTrackSelected;
  final ValueChanged<MusicTrack> onTrackLongPressed;
  final bool isPinned;
  final bool showPinControl;
  final ValueChanged<bool>? onSidebarPinChanged;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        dense ? 12 : 20,
        compact
            ? 4
            : dense
            ? 12
            : 28,
        dense ? 12 : 20,
        dense ? 12 : 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: dense ? 34 : 42,
                height: dense ? 34 : 42,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.graphic_eq_rounded,
                  color: Colors.white,
                ),
              ),
              SizedBox(width: dense ? 8 : 12),
              Expanded(
                child: Text(
                  'Dance Player',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (showPinControl)
                IconButton(
                  key: const ValueKey('playlist-sidebar-pin-button'),
                  onPressed: onSidebarPinChanged == null
                      ? null
                      : () => onSidebarPinChanged!(!isPinned),
                  tooltip: isPinned
                      ? 'Seitenleiste lösen'
                      : 'Seitenleiste anheften',
                  icon: Icon(
                    isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                  ),
                ),
            ],
          ),
          SizedBox(height: dense ? 14 : 28),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Wiedergabeliste',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                folder == null ? '—' : '${folder!.trackCount} Titel',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          SizedBox(height: dense ? 8 : 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              key: const ValueKey('choose-folder-button'),
              onPressed: isScanning ? null : onChooseFolder,
              icon: isScanning
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.folder_open_rounded),
              label: Text(
                isScanning ? 'Ordner wird durchsucht…' : 'Ordner auswählen',
              ),
            ),
          ),
          if (folder != null) ...[
            SizedBox(height: dense ? 8 : 12),
            TextField(
              key: const ValueKey('playlist-search-field'),
              controller: searchController,
              enabled: !isScanning,
              onChanged: onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Titel oder Ordner suchen',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: searchController.text.isEmpty
                    ? null
                    : IconButton(
                        key: const ValueKey('clear-playlist-search-button'),
                        tooltip: 'Suche löschen',
                        onPressed: () {
                          searchController.clear();
                          onSearchChanged('');
                        },
                        icon: const Icon(Icons.clear_rounded),
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                isDense: dense,
              ),
            ),
          ],
          SizedBox(height: dense ? 8 : 12),
          if (compact)
            SizedBox(
              height: dense ? 400 : 300,
              child: _buildFolderContent(theme),
            )
          else
            Expanded(child: _buildFolderContent(theme)),
        ],
      ),
    );
  }

  Widget _buildFolderContent(ThemeData theme) {
    if (isScanning) {
      return const Center(child: CircularProgressIndicator());
    }

    if (folder == null) {
      return Center(
        child: Text(
          'Wähle einen Ordner mit Musikdateien aus.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    if (folder!.trackCount == 0) {
      return Center(
        child: Text(
          'In diesem Ordner wurden keine unterstützten Musikdateien gefunden.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final searchQuery = searchController.text.trim().toLowerCase();
    if (searchQuery.isNotEmpty) {
      final matches = folder!.tracksInDisplayOrder.where((track) {
        return track.fileName.toLowerCase().contains(searchQuery) ||
            track.relativePath.toLowerCase().contains(searchQuery) ||
            folder!.name.toLowerCase().contains(searchQuery);
      }).toList();
      if (matches.isEmpty) {
        return Center(
          child: Text(
            'Keine passenden Titel gefunden.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        );
      }

      return ListView(
        padding: EdgeInsets.zero,
        children: [
          for (final track in matches)
            ListTile(
              key: ValueKey('playlist-search-result-${track.id}'),
              dense: dense,
              selected: track.id == selectedTrack?.id,
              selectedTileColor: theme.colorScheme.primaryContainer,
              selectedColor: theme.colorScheme.onPrimaryContainer,
              leading: Icon(
                track.id == selectedTrack?.id
                    ? Icons.equalizer_rounded
                    : Icons.music_note_rounded,
                color: track.id == selectedTrack?.id
                    ? theme.colorScheme.onPrimaryContainer
                    : theme.colorScheme.onSurfaceVariant,
              ),
              title: Text(
                track.fileName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: track.id == selectedTrack?.id
                      ? theme.colorScheme.onPrimaryContainer
                      : null,
                ),
              ),
              subtitle: Text(
                _folderPathForTrack(track),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: track.id == selectedTrack?.id
                      ? theme.colorScheme.onPrimaryContainer
                      : null,
                ),
              ),
              onTap: () => onTrackSelected(track),
              onLongPress: () => onTrackLongPressed(track),
            ),
        ],
      );
    }

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _FolderTreeNode(
          folder: folder!,
          selectedTrack: selectedTrack,
          onTrackSelected: onTrackSelected,
          onTrackLongPressed: onTrackLongPressed,
          dense: dense,
          isRoot: true,
        ),
      ],
    );
  }

  String _folderPathForTrack(MusicTrack track) {
    final separatorIndex = track.relativePath.lastIndexOf('/');
    return separatorIndex < 0
        ? folder!.name
        : track.relativePath.substring(0, separatorIndex);
  }
}

class _FolderTreeNode extends StatelessWidget {
  const _FolderTreeNode({
    required this.folder,
    required this.selectedTrack,
    required this.onTrackSelected,
    required this.onTrackLongPressed,
    this.dense = false,
    this.isRoot = false,
    this.depth = 0,
  });

  final MusicFolder folder;
  final MusicTrack? selectedTrack;
  final ValueChanged<MusicTrack> onTrackSelected;
  final ValueChanged<MusicTrack> onTrackLongPressed;
  final bool dense;
  final bool isRoot;
  final int depth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ExpansionTile(
      key: PageStorageKey<String>(
        folder.relativePath.isEmpty ? folder.name : folder.relativePath,
      ),
      initiallyExpanded: isRoot,
      dense: dense,
      tilePadding: EdgeInsets.only(left: 16 + depth * 24, right: 16),
      leading: const Icon(Icons.folder_outlined),
      title: Text(folder.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${folder.trackCount} Titel'),
      children: [
        for (final subfolder in folder.subfolders)
          _FolderTreeNode(
            folder: subfolder,
            selectedTrack: selectedTrack,
            onTrackSelected: onTrackSelected,
            onTrackLongPressed: onTrackLongPressed,
            dense: dense,
            depth: depth + 1,
          ),
        for (final track in folder.tracks)
          ListTile(
            dense: dense,
            selected: track.id == selectedTrack?.id,
            selectedTileColor: theme.colorScheme.primaryContainer,
            selectedColor: theme.colorScheme.onPrimaryContainer,
            contentPadding: EdgeInsets.only(left: 24 + depth * 24, right: 12),
            leading: Icon(
              track.id == selectedTrack?.id
                  ? Icons.equalizer_rounded
                  : Icons.music_note_rounded,
              color: track.id == selectedTrack?.id
                  ? theme.colorScheme.onPrimaryContainer
                  : theme.colorScheme.onSurfaceVariant,
            ),
            title: Text(
              track.fileName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: track.id == selectedTrack?.id
                    ? theme.colorScheme.onPrimaryContainer
                    : null,
              ),
            ),
            onTap: () => onTrackSelected(track),
            onLongPress: () => onTrackLongPressed(track),
          ),
      ],
    );
  }
}

class PlayerPanel extends StatelessWidget {
  const PlayerPanel({
    required this.track,
    required this.position,
    required this.duration,
    required this.isPlaying,
    required this.isPaused,
    required this.isPreparing,
    required this.playerVolumePercent,
    required this.canAdjustVolume,
    required this.playbackMode,
    required this.canStop,
    required this.canPlayPrevious,
    required this.canPlayNext,
    required this.onPlayPause,
    required this.onStop,
    required this.onPrevious,
    required this.onNext,
    required this.onPlaybackModeChanged,
    required this.onSeekPreview,
    required this.onSeek,
    required this.onVolumeChanged,
    this.dense = false,
    this.compact = false,
    super.key,
  });

  final MusicTrack? track;
  final Duration position;
  final Duration? duration;
  final bool isPlaying;
  final bool isPaused;
  final bool isPreparing;
  final int playerVolumePercent;
  final bool canAdjustVolume;
  final PlaybackMode playbackMode;
  final bool canStop;
  final bool canPlayPrevious;
  final bool canPlayNext;
  final VoidCallback onPlayPause;
  final VoidCallback onStop;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<PlaybackMode> onPlaybackModeChanged;
  final ValueChanged<Duration> onSeekPreview;
  final ValueChanged<Duration> onSeek;
  final bool dense;
  final ValueChanged<int> onVolumeChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final durationMilliseconds = duration?.inMilliseconds ?? 0;
    final sliderMax = durationMilliseconds > 0
        ? durationMilliseconds.toDouble()
        : 1.0;
    final sliderEnabled =
        track != null && durationMilliseconds > 0 && !isPreparing;
    final sliderValue = position.inMilliseconds
        .toDouble()
        .clamp(0, sliderMax)
        .toDouble();
    final children = <Widget>[
      ConstrainedBox(
        constraints: BoxConstraints(maxWidth: dense ? 440 : 520),
        child: Column(
          children: [
            Container(
              key: const ValueKey('player-artwork'),
              width: dense ? 128 : 180,
              height: dense ? 128 : 180,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    theme.colorScheme.primary,
                    theme.colorScheme.tertiary,
                  ],
                ),
                borderRadius: BorderRadius.circular(dense ? 22 : 32),
              ),
              child: Icon(
                Icons.music_note_rounded,
                color: Colors.white,
                size: dense ? 64 : 88,
              ),
            ),
            SizedBox(height: dense ? 16 : 32),
            Text(
              track?.fileName ?? 'Kein Titel ausgewählt',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style:
                  (dense
                          ? theme.textTheme.titleLarge
                          : theme.textTheme.headlineSmall)
                      ?.copyWith(fontWeight: FontWeight.w700),
            ),
            SizedBox(height: dense ? 8 : 16),
            Slider(
              key: const ValueKey('track-position-slider'),
              value: sliderValue,
              max: sliderMax,
              semanticFormatterCallback: (value) =>
                  _formatTime(Duration(milliseconds: value.round())),
              onChanged: sliderEnabled
                  ? (value) =>
                        onSeekPreview(Duration(milliseconds: value.round()))
                  : null,
              onChangeEnd: sliderEnabled
                  ? (value) => onSeek(Duration(milliseconds: value.round()))
                  : null,
            ),
            SizedBox(height: dense ? 4 : 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatTime(position),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  duration == null ? '--:--' : _formatTime(duration!),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            SizedBox(height: dense ? 6 : 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Playerpegel'),
                Text('${_playerVolumeDisplayPercent(playerVolumePercent)} %'),
              ],
            ),
            Slider(
              key: const ValueKey('player-volume-slider'),
              value: _playerVolumeDisplayPercent(playerVolumePercent)
                  .toDouble(),
              min: 0,
              max: _maximumPlayerVolumeDisplayPercent.toDouble(),
              divisions: _maximumPlayerVolumeDisplayPercent,
              label: '${_playerVolumeDisplayPercent(playerVolumePercent)} %',
              onChanged: canAdjustVolume && !isPreparing
                  ? (value) =>
                        onVolumeChanged(_playerVolumePercentFromDisplay(value))
                  : null,
            ),
            SizedBox(height: dense ? 12 : 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                PopupMenuButton<PlaybackMode>(
                  key: const ValueKey('playback-mode-button'),
                  enabled: !isPreparing,
                  tooltip: _playbackModeLabel,
                  icon: Icon(_playbackModeIcon),
                  onSelected: onPlaybackModeChanged,
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: PlaybackMode.playNext,
                      child: Row(
                        children: [
                          Icon(Icons.queue_music_rounded),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text('Immer nächstes Lied abspielen'),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: PlaybackMode.singleTrack,
                      child: Row(
                        children: [
                          Icon(Icons.looks_one_rounded),
                          SizedBox(width: 12),
                          Expanded(child: Text('Nur einzelnes Lied')),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: PlaybackMode.repeatCurrent,
                      child: Row(
                        children: [
                          Icon(Icons.repeat_one_rounded),
                          SizedBox(width: 12),
                          Expanded(child: Text('Aktuelles Lied wiederholen')),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(width: dense ? 4 : 8),
                IconButton(
                  onPressed: canPlayPrevious && !isPreparing
                      ? onPrevious
                      : null,
                  tooltip: 'Vorheriger Titel',
                  icon: const Icon(Icons.skip_previous_rounded),
                  iconSize: dense ? 28 : 32,
                ),
                SizedBox(width: dense ? 4 : 8),
                IconButton.filled(
                  onPressed: track == null || isPreparing ? null : onPlayPause,
                  tooltip: isPreparing
                      ? 'Titel wird vorbereitet'
                      : isPlaying
                      ? 'Pause'
                      : isPaused
                      ? 'Fortsetzen'
                      : 'Wiedergabe',
                  icon: isPreparing
                      ? const SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                  iconSize: dense ? 30 : 36,
                  style: IconButton.styleFrom(
                    fixedSize: dense ? const Size(60, 60) : const Size(72, 72),
                  ),
                ),
                SizedBox(width: dense ? 4 : 8),
                IconButton(
                  onPressed: canStop && !isPreparing ? onStop : null,
                  tooltip: 'Stopp',
                  icon: const Icon(Icons.stop_rounded),
                  iconSize: dense ? 28 : 32,
                ),
                SizedBox(width: dense ? 4 : 8),
                IconButton(
                  onPressed: canPlayNext && !isPreparing ? onNext : null,
                  tooltip: 'Nächster Titel',
                  icon: const Icon(Icons.skip_next_rounded),
                  iconSize: dense ? 28 : 32,
                ),
              ],
            ),
          ],
        ),
      ),
      if (isPreparing) ...[
        SizedBox(
          height: dense
              ? 16
              : compact
              ? 32
              : 24,
        ),
        Text(
          'Titel wird vorbereitet…',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ];

    if (compact) {
      return Padding(
        padding: EdgeInsets.all(dense ? 12 : 24),
        child: Column(children: children),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Padding(
            padding: EdgeInsets.all(dense ? 12 : 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: children,
            ),
          ),
        ),
      ),
    );
  }

  String _formatTime(Duration time) {
    final minutes = time.inMinutes;
    final seconds = time.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  IconData get _playbackModeIcon => switch (playbackMode) {
    PlaybackMode.playNext => Icons.queue_music_rounded,
    PlaybackMode.singleTrack => Icons.looks_one_rounded,
    PlaybackMode.repeatCurrent => Icons.repeat_one_rounded,
  };

  String get _playbackModeLabel => switch (playbackMode) {
    PlaybackMode.playNext => 'Immer nächstes Lied abspielen',
    PlaybackMode.singleTrack => 'Nur einzelnes Lied',
    PlaybackMode.repeatCurrent => 'Aktuelles Lied wiederholen',
  };
}

class _PlaybackSpeedPanel extends StatelessWidget {
  const _PlaybackSpeedPanel({
    required this.playbackRate,
    required this.dense,
    required this.onPlaybackRateChanged,
  });

  final double playbackRate;
  final bool dense;
  final ValueChanged<double> onPlaybackRateChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.fromLTRB(
        dense ? 12 : 24,
        0,
        dense ? 12 : 24,
        dense ? 12 : 24,
      ),
      child: Padding(
        padding: EdgeInsets.all(dense ? 12 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Liedtempo',
                    style:
                        (dense
                                ? theme.textTheme.titleMedium
                                : theme.textTheme.titleLarge)
                            ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  _formatPlaybackRate(playbackRate),
                  key: const ValueKey('playback-speed-value'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            SizedBox(height: dense ? 4 : 8),
            Slider(
              key: const ValueKey('playback-speed-slider'),
              value: playbackRate,
              min: _minimumPlaybackRate,
              max: _maximumPlaybackRate,
              divisions: 30,
              label: _formatPlaybackRate(playbackRate),
              semanticFormatterCallback: (value) =>
                  '${_formatPlaybackRate(value)} Geschwindigkeit',
              onChanged: onPlaybackRateChanged,
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                final resetButton = constraints.maxWidth < 360
                    ? IconButton(
                        key: const ValueKey('reset-playback-speed-button'),
                        tooltip: 'Normaltempo wiederherstellen',
                        onPressed: playbackRate == 1
                            ? null
                            : () => onPlaybackRateChanged(1),
                        icon: const Icon(Icons.restore_rounded),
                      )
                    : TextButton.icon(
                        key: const ValueKey('reset-playback-speed-button'),
                        onPressed: playbackRate == 1
                            ? null
                            : () => onPlaybackRateChanged(1),
                        icon: const Icon(Icons.restore_rounded),
                        label: const Text('Normaltempo'),
                      );
                return Row(
                  children: [
                    Text(_formatPlaybackRate(_minimumPlaybackRate)),
                    const Spacer(),
                    resetButton,
                    const Spacer(),
                    Text(_formatPlaybackRate(_maximumPlaybackRate)),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

String _formatPlaybackRate(double playbackRate) {
  return '${playbackRate.toStringAsFixed(2).replaceFirst('.', ',')}×';
}

class _CompetitionPanel extends StatelessWidget {
  const _CompetitionPanel({
    required this.durationChoice,
    required this.customDurationText,
    required this.isCustomDurationValid,
    required this.remaining,
    required this.timerStatus,
    required this.fadeOutSeconds,
    required this.volumeBoostPercent,
    required this.playerVolumePercent,
    required this.timerVolumePercent,
    required this.dense,
    required this.isMusicPlaying,
    required this.onDurationChoiceChanged,
    required this.onCustomDurationChanged,
    required this.onFadeOutChanged,
    required this.onVolumeBoostChanged,
    required this.onStart,
    required this.onStop,
    required this.onReset,
  });

  final _CompetitionDurationChoice durationChoice;
  final String customDurationText;
  final bool isCustomDurationValid;
  final Duration remaining;
  final CompetitionTimerStatus timerStatus;
  final int fadeOutSeconds;
  final int volumeBoostPercent;
  final int playerVolumePercent;
  final int timerVolumePercent;
  final bool dense;
  final bool isMusicPlaying;
  final ValueChanged<_CompetitionDurationChoice> onDurationChoiceChanged;
  final ValueChanged<String> onCustomDurationChanged;
  final ValueChanged<int> onFadeOutChanged;
  final ValueChanged<int> onVolumeBoostChanged;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canEditSettings =
        timerStatus != CompetitionTimerStatus.running &&
        timerStatus != CompetitionTimerStatus.boosting &&
        timerStatus != CompetitionTimerStatus.holdingPeak &&
        timerStatus != CompetitionTimerStatus.fadingOut;
    final canStart = isMusicPlaying && isCustomDurationValid && canEditSettings;
    final canStop =
        isMusicPlaying && timerStatus == CompetitionTimerStatus.running;
    final canReset =
        isMusicPlaying && timerStatus != CompetitionTimerStatus.ready;

    return Card(
      margin: EdgeInsets.fromLTRB(
        dense ? 12 : 24,
        0,
        dense ? 12 : 24,
        dense ? 12 : 24,
      ),
      child: Padding(
        padding: EdgeInsets.all(dense ? 12 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Wettkampf-Timer',
              style:
                  (dense
                          ? theme.textTheme.titleMedium
                          : theme.textTheme.titleLarge)
                      ?.copyWith(fontWeight: FontWeight.w700),
            ),
            SizedBox(height: dense ? 8 : 12),
            Center(
              child: Text(
                _formatTime(remaining),
                key: const ValueKey('competition-timer-display'),
                style: theme.textTheme.displaySmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: canStart ? onStart : null,
                  icon: Icon(
                    timerStatus == CompetitionTimerStatus.paused
                        ? Icons.play_arrow_rounded
                        : Icons.timer_outlined,
                  ),
                  label: Text(
                    timerStatus == CompetitionTimerStatus.paused
                        ? 'Fortsetzen'
                        : 'Start',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: canStop ? onStop : null,
                  icon: const Icon(Icons.pause_rounded),
                  label: const Text('Stopp'),
                ),
                TextButton.icon(
                  onPressed: canReset ? onReset : null,
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: const Text('Reset'),
                ),
              ],
            ),
            SizedBox(height: dense ? 14 : 20),
            Row(
              children: [
                Text('Dauer', style: theme.textTheme.titleMedium),
                const Spacer(),
                DropdownButton<_CompetitionDurationChoice>(
                  key: const ValueKey('competition-duration-dropdown'),
                  value: durationChoice,
                  onChanged: canEditSettings
                      ? (choice) {
                          if (choice != null) {
                            onDurationChoiceChanged(choice);
                          }
                        }
                      : null,
                  items: [
                    for (final choice in _CompetitionDurationChoice.values)
                      DropdownMenuItem(
                        value: choice,
                        child: Text(_durationChoiceLabel(choice)),
                      ),
                  ],
                ),
              ],
            ),
            if (durationChoice == _CompetitionDurationChoice.custom)
              TextFormField(
                key: const ValueKey('custom-competition-duration-field'),
                initialValue: customDurationText,
                enabled: canEditSettings,
                keyboardType: TextInputType.number,
                inputFormatters: [_CompetitionDurationInputFormatter()],
                onChanged: onCustomDurationChanged,
                decoration: InputDecoration(
                  labelText: 'Freie Zeit (MMSS)',
                  hintText: '0123 → 01:23',
                  errorText: isCustomDurationValid
                      ? null
                      : 'MMSS oder MM:SS eingeben',
                ),
              ),
            SizedBox(height: dense ? 10 : 16),
            Text('Fade-Out: $fadeOutSeconds Sekunden'),
            Slider(
              key: const ValueKey('fade-out-slider'),
              value: fadeOutSeconds.toDouble(),
              min: 0,
              max: 30,
              divisions: 30,
              label: '$fadeOutSeconds s',
              onChanged: canEditSettings
                  ? (value) => onFadeOutChanged(value.round())
                  : null,
            ),
            Text(
              'Anhebung: $volumeBoostPercent % · '
              'Normalpegel: $playerVolumePercent % · '
              'Timerpegel: $timerVolumePercent % '
              '(max. $_maximumTimerVolumePercent %)',
            ),
            Slider(
              key: const ValueKey('volume-boost-slider'),
              value: volumeBoostPercent.toDouble(),
              min: 0,
              max: _maximumVolumeBoostPercent.toDouble(),
              divisions: _maximumVolumeBoostPercent ~/ 5,
              label: '$volumeBoostPercent %',
              onChanged: canEditSettings
                  ? (value) => onVolumeBoostChanged(value.round())
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  String _durationChoiceLabel(_CompetitionDurationChoice choice) {
    return switch (choice) {
      _CompetitionDurationChoice.oneMinute => '1 Minute',
      _CompetitionDurationChoice.oneMinuteThirtySeconds =>
        '1 Minute 30 Sekunden',
      _CompetitionDurationChoice.twoMinutes => '2 Minuten',
      _CompetitionDurationChoice.twoMinutesThirtySeconds =>
        '2 Minuten 30 Sekunden',
      _CompetitionDurationChoice.threeMinutes => '3 Minuten',
      _CompetitionDurationChoice.custom => 'Freie Zeitwahl',
    };
  }

  String _formatTime(Duration time) {
    final minutes = time.inMinutes;
    final seconds = time.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

class _CompetitionDurationInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final limitedDigits = digits.length > 4 ? digits.substring(0, 4) : digits;
    final formattedText = limitedDigits.length > 2
        ? '${limitedDigits.substring(0, 2)}:${limitedDigits.substring(2)}'
        : limitedDigits;

    int formattedOffset(int offset) {
      final digitsBeforeOffset = newValue.text
          .substring(0, offset.clamp(0, newValue.text.length))
          .replaceAll(RegExp(r'\D'), '')
          .length
          .clamp(0, limitedDigits.length);
      if (digitsBeforeOffset > 2) {
        return digitsBeforeOffset + 1;
      }
      return digitsBeforeOffset;
    }

    final selection = newValue.selection;
    return TextEditingValue(
      text: formattedText,
      selection: TextSelection(
        baseOffset: formattedOffset(selection.baseOffset),
        extentOffset: formattedOffset(selection.extentOffset),
        affinity: selection.affinity,
        isDirectional: selection.isDirectional,
      ),
    );
  }
}

class _TrackDetailsSheet extends StatelessWidget {
  const _TrackDetailsSheet({required this.track, required this.details});

  final MusicTrack track;
  final Future<MusicTrackDetails> details;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: FutureBuilder<MusicTrackDetails>(
          future: details,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox(
                height: 240,
                child: Center(child: CircularProgressIndicator()),
              );
            }

            if (snapshot.hasError) {
              return SizedBox(
                height: 240,
                child: Center(
                  child: Text(
                    'Zusatzinformationen konnten nicht gelesen werden:\n'
                    '${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              );
            }

            final trackDetails = snapshot.data!;
            final metadata = trackDetails.metadata;
            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Zusatzinformationen',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _detailRow('Dateiname', track.fileName),
                  _detailRow('Relativer Pfad', track.relativePath),
                  _detailRow('Dateiformat', track.extension),
                  _detailRow(
                    'Dateigröße',
                    _formatFileSize(trackDetails.sizeBytes),
                  ),
                  const Divider(height: 28),
                  _detailRow('Titel', _metadataValue(metadata.title)),
                  _detailRow('Interpret', _metadataValue(metadata.artist)),
                  _detailRow('Album', _metadataValue(metadata.album)),
                  _detailRow('Dauer', _formatDuration(metadata.duration)),
                  _detailRow(
                    'Tracknummer',
                    metadata.trackNumber?.toString() ?? 'Nicht vorhanden',
                  ),
                  _detailRow(
                    'Erscheinungsjahr',
                    metadata.year?.year.toString() ?? 'Nicht vorhanden',
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  String _metadataValue(String? value) {
    return value == null || value.trim().isEmpty
        ? 'Nicht in den Datei-Tags vorhanden'
        : value;
  }

  String _formatDuration(Duration? duration) {
    if (duration == null) {
      return 'Nicht vorhanden';
    }
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '${duration.inMinutes}:$seconds';
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
