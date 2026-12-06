import 'package:flutter_test/flutter_test.dart';

import 'package:dance_competition_music_player/music_loudness_analyzer.dart';

void main() {
  test('returns a larger gain for quieter audio', () {
    final quietGain = MusicLoudnessAnalyzer.gainForWaveform(
      List<double>.filled(100, 0.09),
    );
    final loudGain = MusicLoudnessAnalyzer.gainForWaveform(
      List<double>.filled(100, 0.36),
    );

    expect(quietGain, closeTo(2, 0.001));
    expect(loudGain, closeTo(0.5, 0.001));
  });

  test('uses neutral gain for silent or unusable waveform data', () {
    expect(MusicLoudnessAnalyzer.gainForWaveform([0, 0, 0]), 1);
    expect(MusicLoudnessAnalyzer.gainForWaveform([double.nan]), 1);
  });
}
