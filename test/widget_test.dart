import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dance_competition_music_player/main.dart';
import 'package:dance_competition_music_player/music_library.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows the empty playlist and folder scan options', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DanceMusicApp());

    expect(find.text('Wiedergabeliste'), findsOneWidget);
    expect(
      find.text('Wähle einen Ordner mit Musikdateien aus.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('choose-folder-button')));
    await tester.pumpAndSettle();

    final recursiveOption = tester.widget<CheckboxListTile>(
      find.byType(CheckboxListTile),
    );
    expect(recursiveOption.value, isTrue);

    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows the dashboard on a narrow screen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DanceMusicApp());

    expect(
      find.byKey(const ValueKey('open-playlist-drawer-button')),
      findsOneWidget,
    );
    expect(find.text('Wiedergabeliste'), findsNothing);
    expect(find.text('MUSIKPLAYER'), findsNothing);
    expect(find.text('MVP-03: Musik abspielen'), findsNothing);
    final playButton = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.play_arrow_rounded),
    );
    expect(playButton.onPressed, isNull);
    final positionSlider = tester.widget<Slider>(
      find.byKey(const ValueKey('track-position-slider')),
    );
    expect(positionSlider.onChanged, isNull);

    await tester.tap(find.byKey(const ValueKey('open-playlist-drawer-button')));
    await tester.pumpAndSettle();
    expect(find.text('Wiedergabeliste'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('playlist sidebar can be unpinned and pinned again', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DanceMusicApp());
    expect(find.text('Wiedergabeliste'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('playlist-sidebar-pin-button')));
    await tester.pumpAndSettle();
    expect(find.text('Wiedergabeliste'), findsNothing);
    expect(
      find.byKey(const ValueKey('open-playlist-drawer-button')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('open-playlist-drawer-button')));
    await tester.pumpAndSettle();
    expect(find.text('Wiedergabeliste'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('playlist-sidebar-pin-button')));
    await tester.pumpAndSettle();
    expect(find.text('Wiedergabeliste'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('open-playlist-drawer-button')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('switches between normal and compact density', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DanceMusicApp());
    expect(
      tester.getSize(find.byKey(const ValueKey('player-artwork'))).width,
      180,
    );

    await tester.tap(find.byKey(const ValueKey('settings-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ansicht'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kompakt'));
    await tester.pumpAndSettle();

    expect(
      tester.getSize(find.byKey(const ValueKey('player-artwork'))).width,
      128,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('switches between and restores light and dark themes', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DanceMusicApp());
    await tester.tap(find.byKey(const ValueKey('settings-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ansicht'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dunkel'));
    await tester.pumpAndSettle();

    var preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('appThemeMode'), 'dark');
    expect(
      Theme.of(tester.element(find.byType(MusicDashboard))).brightness,
      Brightness.dark,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(const DanceMusicApp());
    await tester.pumpAndSettle();

    preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('appThemeMode'), 'dark');
    expect(
      Theme.of(tester.element(find.byType(MusicDashboard))).brightness,
      Brightness.dark,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings show the dance tempo information dialog', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DanceMusicApp());
    await tester.tap(find.byKey(const ValueKey('settings-menu')));
    await tester.pumpAndSettle();

    expect(find.text('Ansicht'), findsOneWidget);
    expect(find.text('Schrift'), findsOneWidget);
    expect(find.text('TSO-Informationen'), findsOneWidget);
    expect(find.text('Kompakt'), findsNothing);
    await tester.tap(find.text('TSO-Informationen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Geschwindigkeit der einzelnen Tänze'));
    await tester.pumpAndSettle();

    expect(find.text('Geschwindigkeit der einzelnen Tänze'), findsOneWidget);
    expect(find.text('Standard'), findsOneWidget);
    expect(find.text('Latein'), findsOneWidget);
    expect(find.text('Langsamer Walzer'), findsOneWidget);
    expect(find.text('Jive'), findsOneWidget);
    expect(find.text('28-30 Takte/Min.'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('enables and restores volume normalization', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DanceMusicApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wiedergabe'));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<CheckboxMenuButton>(find.byType(CheckboxMenuButton).first)
          .value,
      isFalse,
    );
    await tester.tap(find.text('Lautstärkeausgleich'));
    await tester.pumpAndSettle();

    var preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('volumeNormalizationEnabled'), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(const DanceMusicApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wiedergabe'));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<CheckboxMenuButton>(find.byType(CheckboxMenuButton).first)
          .value,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('enables and restores play-on-selection', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DanceMusicApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wiedergabe'));
    await tester.pumpAndSettle();

    var playOnSelection = tester.widget<CheckboxMenuButton>(
      find.byType(CheckboxMenuButton).last,
    );
    expect(playOnSelection.value, isFalse);

    await tester.tap(find.text('Titel beim Anklicken abspielen'));
    await tester.pumpAndSettle();

    var preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('playTrackOnSelection'), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(const DanceMusicApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wiedergabe'));
    await tester.pumpAndSettle();

    playOnSelection = tester.widget<CheckboxMenuButton>(
      find.byType(CheckboxMenuButton).last,
    );
    expect(playOnSelection.value, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('selects and restores the system font', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DanceMusicApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('settings-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Schrift'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Schriftart'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Monospace'));
    await tester.pumpAndSettle();

    var preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('appFontChoice'), 'monospace');
    expect(
      Theme.of(tester.element(find.byType(MusicDashboard)))
          .textTheme
          .bodyMedium!
          .fontFamily,
      'monospace',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(const DanceMusicApp());
    await tester.pumpAndSettle();

    preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('appFontChoice'), 'monospace');
    expect(
      Theme.of(tester.element(find.byType(MusicDashboard)))
          .textTheme
          .bodyMedium!
          .fontFamily,
      'monospace',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('selects and restores the application font scale', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DanceMusicApp());
    await tester.pumpAndSettle();

    final normalSize = Theme.of(tester.element(find.byType(MusicDashboard)))
        .textTheme
        .bodyMedium!
        .fontSize;

    await tester.tap(find.byKey(const ValueKey('settings-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Schrift'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Schriftgröße'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groß'));
    await tester.pumpAndSettle();

    var preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('appFontScale'), 'large');
    final largeElement = tester.element(find.byType(MusicDashboard));
    expect(
      MediaQuery.textScalerOf(largeElement).scale(normalSize!),
      greaterThan(normalSize),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(const DanceMusicApp());
    await tester.pumpAndSettle();

    preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('appFontScale'), 'large');
    final restoredElement = tester.element(find.byType(MusicDashboard));
    expect(
      MediaQuery.textScalerOf(restoredElement).scale(normalSize),
      greaterThan(normalSize),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('selects Lobster as the application font', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DanceMusicApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('settings-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Schrift'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Schriftart'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lobster'));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('appFontChoice'), 'lobster');
    expect(
      Theme.of(tester.element(find.byType(MusicDashboard)))
          .textTheme
          .bodyMedium!
          .fontFamily,
      'Lobster',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('tempo mode changes the playback rate and resets to normal', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DanceMusicApp());
    await tester.tap(find.text('Training'));
    await tester.pumpAndSettle();

    expect(find.text('Liedtempo'), findsOneWidget);
    var speedSlider = tester.widget<Slider>(
      find.byKey(const ValueKey('playback-speed-slider')),
    );
    expect(speedSlider.min, 0.5);
    expect(speedSlider.max, 2);
    expect(speedSlider.divisions, 30);
    speedSlider.onChanged!(1.5);
    await tester.pump();

    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('playback-speed-value')))
          .data,
      '1,50×',
    );

    final resetButton = find.byKey(
      const ValueKey('reset-playback-speed-button'),
    );
    await tester.ensureVisible(resetButton);
    await tester.pumpAndSettle();
    await tester.tap(resetButton);
    await tester.pumpAndSettle();

    speedSlider = tester.widget<Slider>(
      find.byKey(const ValueKey('playback-speed-slider')),
    );
    expect(speedSlider.value, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tempo mode fits a narrow screen', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DanceMusicApp());
    await tester.tap(find.text('Training'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('playback-speed-slider')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'competition view shows its timer and gates actions without music',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const DanceMusicApp());
      await tester.tap(find.text('Wettkampf'));
      await tester.pumpAndSettle();

      expect(find.text('Wettkampf-Timer'), findsOneWidget);
      expect(find.text('Bereit'), findsNothing);
      expect(
        find.byKey(const ValueKey('competition-timer-display')),
        findsOneWidget,
      );
      expect(find.text('2 Minuten'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Start')).dy,
        lessThan(tester.getTopLeft(find.text('Dauer')).dy),
      );
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Start'))
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Stopp'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Reset'))
            .onPressed,
        isNull,
      );
      final playerVolumeSlider = tester.widget<Slider>(
        find.byKey(const ValueKey('player-volume-slider')),
      );
      expect(playerVolumeSlider.value, 100);
      expect(playerVolumeSlider.max, 100);

      final volumeBoostSlider = tester.widget<Slider>(
        find.byKey(const ValueKey('volume-boost-slider')),
      );
      expect(volumeBoostSlider.max, 30);
      expect(volumeBoostSlider.divisions, 6);
      expect(
        find.text(
          'Anhebung: 30 % · Normalpegel: 100 % · '
          'Timerpegel: 100 % (max. 100 %)',
        ),
        findsOneWidget,
      );

      volumeBoostSlider.onChanged!(0);
      await tester.pump();
      expect(
        find.text(
          'Anhebung: 0 % · Normalpegel: 100 % · '
          'Timerpegel: 70 % (max. 100 %)',
        ),
        findsOneWidget,
      );

      playerVolumeSlider.onChanged!(50);
      await tester.pump();
      expect(
        find.text(
          'Anhebung: 0 % · Normalpegel: 50 % · '
          'Timerpegel: 35 % (max. 100 %)',
        ),
        findsOneWidget,
      );

      tester
          .widget<Slider>(find.byKey(const ValueKey('volume-boost-slider')))
          .onChanged!(50);
      await tester.pump();
      expect(
        find.text(
          'Anhebung: 30 % · Normalpegel: 50 % · '
          'Timerpegel: 65 % (max. 100 %)',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('offers custom competition duration in minutes and seconds', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const DanceMusicApp());
    await tester.tap(find.text('Wettkampf'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('competition-duration-dropdown')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('competition-duration-dropdown')),
    );
    await tester.pumpAndSettle();

    for (final option in [
      '1 Minute',
      '1 Minute 30 Sekunden',
      '2 Minuten',
      '2 Minuten 30 Sekunden',
      '3 Minuten',
      'Freie Zeitwahl',
    ]) {
      expect(find.text(option), findsWidgets);
    }

    await tester.tap(find.text('Freie Zeitwahl'));
    await tester.pumpAndSettle();

    final durationField = find.byKey(
      const ValueKey('custom-competition-duration-field'),
    );
    expect(tester.widget<TextFormField>(durationField).initialValue, '1:30');
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('competition-timer-display')))
          .data,
      '1:30',
    );

    await tester.enterText(durationField, '0123');
    await tester.pumpAndSettle();
    final editableDuration = find.descendant(
      of: durationField,
      matching: find.byType(EditableText),
    );
    expect(
      tester.widget<EditableText>(editableDuration).controller.text,
      '01:23',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('competition-timer-display')))
          .data,
      '1:23',
    );

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('customCompetitionDuration'), '01:23');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const DanceMusicApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wettkampf'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('competition-duration-dropdown')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('competition-duration-dropdown')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Freie Zeitwahl'));
    await tester.pumpAndSettle();

    final restoredDurationField = find.byKey(
      const ValueKey('custom-competition-duration-field'),
    );
    expect(
      tester.widget<TextFormField>(restoredDurationField).initialValue,
      '01:23',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('competition-timer-display')))
          .data,
      '1:23',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('player controls update progress and invoke their callbacks', (
    WidgetTester tester,
  ) async {
    var playPauseCount = 0;
    var stopCount = 0;
    var previousCount = 0;
    var nextCount = 0;
    PlaybackMode? selectedMode;
    Duration? previewPosition;
    Duration? seekPosition;
    int? changedVolume;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayerPanel(
            track: MusicTrack.local(File('/tmp/song.mp3'), 'song.mp3'),
            position: const Duration(seconds: 30),
            duration: const Duration(seconds: 90),
            isPlaying: false,
            isPaused: false,
            isPreparing: false,
            playerVolumePercent: 43,
            canAdjustVolume: true,
            playbackMode: PlaybackMode.playNext,
            canStop: true,
            canPlayPrevious: true,
            canPlayNext: true,
            onPlayPause: () => playPauseCount++,
            onStop: () => stopCount++,
            onPrevious: () => previousCount++,
            onNext: () => nextCount++,
            onPlaybackModeChanged: (mode) => selectedMode = mode,
            onSeekPreview: (position) => previewPosition = position,
            onSeek: (position) => seekPosition = position,
            onVolumeChanged: (volume) => changedVolume = volume,
          ),
        ),
      ),
    );

    final positionSlider = tester.widget<Slider>(
      find.byKey(const ValueKey('track-position-slider')),
    );
    expect(positionSlider.value, 30000);
    expect(positionSlider.max, 90000);
    expect(find.text('0:30'), findsOneWidget);
    expect(find.text('1:30'), findsOneWidget);
    final volumeSlider = tester.widget<Slider>(
      find.byKey(const ValueKey('player-volume-slider')),
    );
    expect(volumeSlider.value, 61);
    expect(volumeSlider.max, 100);
    volumeSlider.onChanged!(32);
    expect(changedVolume, 22);

    positionSlider.onChanged!(60000);
    positionSlider.onChangeEnd!(60000);
    expect(previewPosition, const Duration(minutes: 1));
    expect(seekPosition, const Duration(minutes: 1));

    await tester.ensureVisible(find.byTooltip('Wiedergabe'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Wiedergabe'));
    await tester.tap(find.byTooltip('Stopp'));
    await tester.tap(find.byTooltip('Vorheriger Titel'));
    await tester.tap(find.byTooltip('Nächster Titel'));
    await tester.ensureVisible(
      find.byKey(const ValueKey('playback-mode-button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('playback-mode-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktuelles Lied wiederholen').last);

    expect(playPauseCount, 1);
    expect(stopCount, 1);
    expect(previousCount, 1);
    expect(nextCount, 1);
    expect(selectedMode, PlaybackMode.repeatCurrent);
  });

  testWidgets('indents folders and tracks by their hierarchy', (
    WidgetTester tester,
  ) async {
    final searchController = TextEditingController();
    addTearDown(searchController.dispose);
    final folder = MusicFolder(
      name: 'Musik',
      relativePath: '',
      tracks: [MusicTrack.local(File('/tmp/root-song.mp3'), 'root-song.mp3')],
      subfolders: [
        MusicFolder(
          name: 'Unterordner',
          relativePath: 'Unterordner',
          tracks: [
            MusicTrack.local(
              File('/tmp/Unterordner/child-song.mp3'),
              'Unterordner/child-song.mp3',
            ),
          ],
          subfolders: [],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlaylistPanel(
            folder: folder,
            selectedTrack: null,
            isScanning: false,
            compact: true,
            searchController: searchController,
            onSearchChanged: (_) {},
            onChooseFolder: () {},
            onTrackSelected: (_) {},
            onTrackLongPressed: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final rootFolderX = tester.getTopLeft(find.text('Musik')).dx;
    final subfolderX = tester.getTopLeft(find.text('Unterordner')).dx;
    expect(subfolderX, greaterThan(rootFolderX));

    await tester.tap(find.text('Unterordner'));
    await tester.pumpAndSettle();

    final rootTrack = tester.getTopLeft(find.text('root-song.mp3'));
    final nestedTrack = tester.getTopLeft(find.text('child-song.mp3'));
    expect(nestedTrack.dx, greaterThan(rootTrack.dx));
    expect(nestedTrack.dy, lessThan(rootTrack.dy));
  });

  testWidgets('searches track names and folder paths', (
    WidgetTester tester,
  ) async {
    final searchController = TextEditingController();
    addTearDown(searchController.dispose);
    final folder = MusicFolder(
      name: 'Musik',
      relativePath: '',
      tracks: [MusicTrack.local(File('/tmp/root-song.mp3'), 'root-song.mp3')],
      subfolders: [
        MusicFolder(
          name: 'Unterordner',
          relativePath: 'Unterordner',
          tracks: [
            MusicTrack.local(
              File('/tmp/Unterordner/dance-song.mp3'),
              'Unterordner/dance-song.mp3',
            ),
          ],
          subfolders: [],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => PlaylistPanel(
              folder: folder,
              selectedTrack: null,
              isScanning: false,
              compact: true,
              searchController: searchController,
              onSearchChanged: (_) => setState(() {}),
              onChooseFolder: () {},
              onTrackSelected: (_) {},
              onTrackLongPressed: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('playlist-search-field')),
      'dance-song',
    );
    await tester.pumpAndSettle();

    expect(find.text('dance-song.mp3'), findsOneWidget);
    expect(find.text('root-song.mp3'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('playlist-search-field')),
      'unterordner',
    );
    await tester.pumpAndSettle();

    expect(find.text('dance-song.mp3'), findsOneWidget);
    expect(find.text('Unterordner'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('clear-playlist-search-button')),
    );
    await tester.pumpAndSettle();
    expect(find.text('root-song.mp3'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('playlist-search-field')),
      'no matching track',
    );
    await tester.pumpAndSettle();

    expect(find.text('Keine passenden Titel gefunden.'), findsOneWidget);
  });
}
