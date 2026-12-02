import 'package:flutter_test/flutter_test.dart';

import 'package:dance_competition_music_player/music_tempo_analyzer.dart';

void main() {
  test('estimates common BPM values from regular beat patterns', () {
    const samplesPerSecond = 40.0;
    for (final expectedBpm in [90, 120, 150]) {
      final samplesPerBeat = samplesPerSecond * 60 / expectedBpm;
      final waveform = List<double>.generate(samplesPerSecond.toInt() * 40, (
        index,
      ) {
        final beatPosition = index % samplesPerBeat;
        return beatPosition < samplesPerBeat * 0.05 ? 1 : 0.05;
      });

      final bpm = estimateBpmFromWaveform(
        waveform,
        samplesPerSecond: samplesPerSecond,
      );

      expect(bpm, closeTo(expectedBpm, 3));
    }
  });

  test('does not report a BPM for silence', () {
    final bpm = estimateBpmFromWaveform(
      List<double>.filled(40 * 30, 0),
      samplesPerSecond: 40,
    );

    expect(bpm, isNull);
  });
}
