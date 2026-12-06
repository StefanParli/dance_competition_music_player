import 'dart:io';
import 'dart:math' as math;

import 'package:audio_decoder/audio_decoder.dart';

class MusicLoudnessAnalyzer {
  static const _analysisWindow = Duration(seconds: 20);
  static const _sampleCount = 200;
  static const _targetRms = 0.18;

  Future<double> analyze(String path) async {
    final audioInfo = await AudioDecoder.getAudioInfo(path);
    var analysisPath = path;
    Directory? sampleDirectory;
    try {
      if (audioInfo.duration > _analysisWindow) {
        sampleDirectory = await Directory.systemTemp.createTemp(
          'dance-loudness-',
        );
        analysisPath = '${sampleDirectory.path}/loudness-sample.m4a';
        final start = Duration(
          microseconds:
              (audioInfo.duration.inMicroseconds -
                  _analysisWindow.inMicroseconds) ~/
              2,
        );
        await AudioDecoder.trimAudio(
          path,
          analysisPath,
          start,
          start + _analysisWindow,
        );
      }

      final waveform = await AudioDecoder.getWaveform(
        analysisPath,
        numberOfSamples: _sampleCount,
        normalization: WaveformNormalization.absolute,
      );
      return gainForWaveform(waveform);
    } finally {
      await sampleDirectory?.delete(recursive: true);
    }
  }

  static double gainForWaveform(List<double> waveform) {
    var sumSquares = 0.0;
    var sampleCount = 0;
    for (final sample in waveform) {
      if (!sample.isFinite || sample < 0) {
        continue;
      }
      sumSquares += sample * sample;
      sampleCount++;
    }
    if (sampleCount == 0) {
      return 1;
    }

    final rms = math.sqrt(sumSquares / sampleCount);
    if (rms <= 0) {
      return 1;
    }
    return (_targetRms / rms).clamp(0.25, 3.0).toDouble();
  }
}
