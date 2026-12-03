import 'dart:io';
import 'dart:math' as math;

import 'package:audio_decoder/audio_decoder.dart';
import 'package:audio_metadata_reader/audio_metadata_reader.dart';

enum TrackTempoSource { fileTags, audioAnalysis }

class TrackTempo {
  const TrackTempo({required this.bpm, required this.source});

  final double bpm;
  final TrackTempoSource source;
}

class TrackTempoAnalysis {
  const TrackTempoAnalysis({this.tempo, this.message});

  final TrackTempo? tempo;
  final String? message;
}

class MusicTempoAnalyzer {
  static const _targetSamplesPerSecond = 40;
  static const _maximumWaveformSamples = 36000;
  static const _minimumAnalyzableDurationSeconds = 8;
  static const _androidAnalysisWindow = Duration(seconds: 12);

  Future<TrackTempoAnalysis> analyze(String path) async {
    final file = File(path);
    String? metadataError;
    try {
      final taggedBpm = _readTaggedBpm(file);
      if (taggedBpm != null) {
        return TrackTempoAnalysis(
          tempo: TrackTempo(bpm: taggedBpm, source: TrackTempoSource.fileTags),
        );
      }
    } on MetadataParserException catch (error) {
      metadataError = error.message;
    } on NoMetadataParserException catch (error) {
      metadataError = error.toString();
    }

    final audioInfo = await AudioDecoder.getAudioInfo(path);
    final durationSeconds = audioInfo.duration.inMilliseconds / 1000;
    if (durationSeconds < _minimumAnalyzableDurationSeconds) {
      return TrackTempoAnalysis(
        message: _analysisUnavailableMessage(
          metadataError,
          'Das Lied ist zu kurz für eine verlässliche Tempoanalyse.',
        ),
      );
    }

    var waveformPath = path;
    var waveformDurationSeconds = durationSeconds;
    Directory? sampleDirectory;
    try {
      if (Platform.isAndroid && audioInfo.duration > _androidAnalysisWindow) {
        sampleDirectory = await Directory.systemTemp.createTemp('dance-tempo-');
        waveformPath = '${sampleDirectory.path}/tempo-sample.m4a';
        final start = Duration(
          microseconds:
              (audioInfo.duration.inMicroseconds -
                  _androidAnalysisWindow.inMicroseconds) ~/
              2,
        );
        await AudioDecoder.trimAudio(
          path,
          waveformPath,
          start,
          start + _androidAnalysisWindow,
        );
        waveformDurationSeconds =
            _androidAnalysisWindow.inMicroseconds /
            Duration.microsecondsPerSecond;
      }

      final sampleCount = (waveformDurationSeconds * _targetSamplesPerSecond)
          .ceil()
          .clamp(1, _maximumWaveformSamples)
          .toInt();
      final waveform = await AudioDecoder.getWaveform(
        waveformPath,
        numberOfSamples: sampleCount,
      );
      final bpm = estimateBpmFromWaveform(
        waveform,
        samplesPerSecond: waveform.length / waveformDurationSeconds,
      );
      if (bpm == null) {
        return TrackTempoAnalysis(
          message: _analysisUnavailableMessage(
            metadataError,
            'Kein eindeutiger Beat im Audiosignal gefunden.',
          ),
        );
      }

      return TrackTempoAnalysis(
        tempo: TrackTempo(bpm: bpm, source: TrackTempoSource.audioAnalysis),
      );
    } finally {
      await sampleDirectory?.delete(recursive: true);
    }
  }

  double? _readTaggedBpm(File file) {
    final metadata = readAllMetadata(file, getImage: false);
    final taggedBpm = switch (metadata) {
      Mp3Metadata metadata =>
        metadata.bpm ?? _findTempoTag(metadata.customMetadata),
      VorbisMetadata metadata => _findTempoTag(metadata.unknowns),
      ApeMetadata metadata => _findTempoTag(metadata.unknowns),
      RiffMetadata metadata => _findTempoTag(metadata.unknowns),
      _ => null,
    };
    return _parseBpm(taggedBpm);
  }

  String? _findTempoTag(Map<String, String> tags) {
    for (final entry in tags.entries) {
      final key = entry.key.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
      if (key == 'BPM' || key == 'TEMPO') {
        return entry.value;
      }
    }
    return null;
  }

  double? _parseBpm(String? value) {
    if (value == null) {
      return null;
    }
    final match = RegExp(r'\d+(?:[.,]\d+)?').firstMatch(value);
    final bpm = double.tryParse(match?.group(0)?.replaceFirst(',', '.') ?? '');
    return bpm != null && bpm >= 30 && bpm <= 300 ? bpm : null;
  }

  String _analysisUnavailableMessage(String? metadataError, String reason) {
    if (metadataError == null) {
      return 'Keine BPM in den Datei-Tags. $reason';
    }
    return 'Datei-Tags konnten nicht gelesen werden; $reason';
  }
}

double? estimateBpmFromWaveform(
  List<double> waveform, {
  required double samplesPerSecond,
}) {
  if (waveform.length < 4 ||
      !samplesPerSecond.isFinite ||
      samplesPerSecond <= 0) {
    return null;
  }

  final energies = List<double>.filled(waveform.length, 0);
  final cumulativeEnergy = List<double>.filled(waveform.length + 1, 0);
  for (var index = 0; index < waveform.length; index++) {
    final amplitude = waveform[index];
    final normalizedAmplitude = amplitude.isFinite
        ? amplitude.clamp(0, 1).toDouble()
        : 0.0;
    final energy = normalizedAmplitude * normalizedAmplitude;
    energies[index] = energy;
    cumulativeEnergy[index + 1] = cumulativeEnergy[index] + energy;
  }

  final baselineWindow = math.max(1, (samplesPerSecond * 1.5).round());
  final onset = List<double>.filled(waveform.length, 0);
  var totalOnsetEnergy = 0.0;
  for (var index = 1; index < waveform.length; index++) {
    final baselineStart = math.max(0, index - baselineWindow);
    final baselineCount = index - baselineStart;
    final baseline =
        (cumulativeEnergy[index] - cumulativeEnergy[baselineStart]) /
        baselineCount;
    final onsetEnergy = math.max(0, energies[index] - baseline).toDouble();
    onset[index] = onsetEnergy;
    totalOnsetEnergy += onsetEnergy * onsetEnergy;
  }

  if (totalOnsetEnergy <= 0.0001) {
    return null;
  }

  final minimumLag = math.max(1, (samplesPerSecond * 60 / 240).floor());
  final maximumLag = math.min(
    waveform.length ~/ 2,
    (samplesPerSecond * 60 / 60).ceil(),
  );
  if (maximumLag <= minimumLag) {
    return null;
  }

  double correlationAt(int lag) {
    var correlation = 0.0;
    for (var index = lag; index < onset.length; index++) {
      correlation += onset[index] * onset[index - lag];
    }
    return correlation / totalOnsetEnergy;
  }

  var bestLag = minimumLag;
  var bestScore = 0.0;
  for (var lag = minimumLag; lag <= maximumLag; lag++) {
    final score = correlationAt(lag);
    if (score > bestScore) {
      bestLag = lag;
      bestScore = score;
    }
  }
  if (bestScore < 0.06) {
    return null;
  }

  var refinedLag = bestLag.toDouble();
  if (bestLag > minimumLag && bestLag < maximumLag) {
    final previous = correlationAt(bestLag - 1);
    final next = correlationAt(bestLag + 1);
    final curvature = previous - 2 * bestScore + next;
    if (curvature != 0) {
      refinedLag += (0.5 * (previous - next) / curvature).clamp(-0.5, 0.5);
    }
  }

  return 60 * samplesPerSecond / refinedLag;
}
