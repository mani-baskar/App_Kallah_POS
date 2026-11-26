import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:record/record.dart';

/// One PCM stream feeds both recognition and the training WAV. No second mic.
final class VoiceRecording {
  const VoiceRecording(this.pcm);
  final Uint8List pcm;
  static const sampleRate = 16000;

  int get durationMs => pcm.length ~/ 32;

  Float32List get samples {
    final data = ByteData.sublistView(pcm);
    return Float32List.fromList([
      for (var i = 0; i + 1 < pcm.length; i += 2)
        data.getInt16(i, Endian.little) / 32768.0,
    ]);
  }

  Uint8List toWav() {
    final out = Uint8List(44 + pcm.length);
    final h = ByteData.sublistView(out);
    out.setRange(0, 4, 'RIFF'.codeUnits);
    h.setUint32(4, 36 + pcm.length, Endian.little);
    out.setRange(8, 16, 'WAVEfmt '.codeUnits);
    h.setUint32(16, 16, Endian.little);
    h.setUint16(20, 1, Endian.little);
    h.setUint16(22, 1, Endian.little);
    h.setUint32(24, sampleRate, Endian.little);
    h.setUint32(28, sampleRate * 2, Endian.little);
    h.setUint16(32, 2, Endian.little);
    h.setUint16(34, 16, Endian.little);
    out.setRange(36, 40, 'data'.codeUnits);
    h.setUint32(40, pcm.length, Endian.little);
    out.setRange(44, out.length, pcm);
    return out;
  }
}

/// Energy-based endpointing, not a trained speech/non-speech classifier.
final class VoiceSilenceDetector {
  VoiceSilenceDetector({this.silenceMs = 1000, this.thresholdDb = -42});
  final int silenceMs;
  final double thresholdDb;
  bool heardSpeech = false;
  int _quietMs = 0;

  bool addFrame(Uint8List frame) {
    if (frame.length != 640) throw ArgumentError('Expected 20ms PCM frame');
    final data = ByteData.sublistView(frame);
    double energy = 0;
    for (var i = 0; i < frame.length; i += 2) {
      final x = data.getInt16(i, Endian.little) / 32768.0;
      energy += x * x;
    }
    final rms = math.sqrt(energy / 320);
    final db = rms == 0 ? -120.0 : 20 * math.log(rms) / math.ln10;
    if (db >= thresholdDb) {
      heardSpeech = true;
      _quietMs = 0;
    } else if (heardSpeech) {
      _quietMs += 20;
    }
    return heardSpeech && _quietMs >= silenceMs;
  }
}

/// Explicitly started by a foreground caller. Samples stay in memory.
final class VoiceRecorder {
  final AudioRecorder _recorder = AudioRecorder();
  final Completer<void> _end = Completer<void>();
  bool _cancelled = false;
  bool _started = false;
  bool _used = false;

  void stop() {
    if (!_end.isCompleted) _end.complete();
  }

  void cancel() {
    _cancelled = true;
    stop();
  }

  Future<VoiceRecording> capture({
    int silenceMs = 1000,
    int maxDurationMs = 15000,
    double thresholdDb = -42,
  }) async {
    if (_used) throw StateError('voice_recorder_already_used');
    _used = true;
    if (silenceMs < 200 || silenceMs > 5000 ||
        maxDurationMs < silenceMs || maxDurationMs > 30000 ||
        !thresholdDb.isFinite || thresholdDb >= 0 || thresholdDb < -100) {
      await _recorder.dispose();
      throw ArgumentError('Invalid voice capture settings');
    }
    final detector = VoiceSilenceDetector(
      silenceMs: silenceMs, thresholdDb: thresholdDb,
    );
    final bytes = BytesBuilder(copy: false);
    final frame = Uint8List(640);
    var offset = 0;
    StreamSubscription<Uint8List>? subscription;
    Timer? timer;
    Timer? initialSilence;
    Object? failure;
    try {
      if (_end.isCompleted) throw StateError('voice_cancelled');
      if (!await _recorder.hasPermission()) {
        throw StateError('microphone_permission_denied');
      }
      if (_end.isCompleted) throw StateError('voice_cancelled');
      final stream = await _recorder.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: VoiceRecording.sampleRate,
        numChannels: 1,
      ));
      _started = true;
      subscription = stream.listen((chunk) {
        if (_end.isCompleted) return;
        for (final b in chunk) {
          frame[offset++] = b;
          if (offset == frame.length) {
            bytes.add(Uint8List.fromList(frame));
            offset = 0;
            if (detector.addFrame(frame) ||
                bytes.length >= maxDurationMs * 32) {
              stop();
              break;
            }
          }
        }
      }, onError: (Object error) {
        failure = error;
        stop();
      }, onDone: stop);
      timer = Timer(Duration(milliseconds: maxDurationMs), stop);
      initialSilence = Timer(const Duration(seconds: 5), () {
        if (!detector.heardSpeech) stop();
      });
      await _end.future;
      await _recorder.stop();
      _started = false;
      if (_cancelled) throw StateError('voice_cancelled');
      if (failure != null) throw StateError('voice_capture_failed');
      if (!detector.heardSpeech) throw StateError('no_speech_detected');
      return VoiceRecording(bytes.takeBytes());
    } finally {
      timer?.cancel();
      initialSilence?.cancel();
      await subscription?.cancel();
      try {
        if (_started) await _recorder.cancel();
      } finally {
        await _recorder.dispose();
      }
    }
  }
}
