import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:record/record.dart';

import '../speech_to_text/voice_recording.dart' show VoiceRecorder;
import 'voice_dsp.dart';

/// Live microphone amplitude event emitted every 20 ms during capture.
final class VoiceAmplitudeFrame {
  const VoiceAmplitudeFrame({
    required this.normalized,
    required this.db,
    required this.speaking,
    required this.elapsedMs,
  });

  /// Clamped 0.0 (silence) to 1.0 (loud speech) for UI waveform/level meters.
  final double normalized;
  final double db;
  final bool speaking;
  final int elapsedMs;
}

/// Captured single-utterance audio ready for local WAV save & feature extraction.
final class CapturedVoiceClip {
  const CapturedVoiceClip({
    required this.rawPcm,
    required this.cleanedPcm,
    required this.wavBytes,
    required this.durationMs,
    required this.noiseCancelled,
    required this.peakDb,
  });

  final Uint8List rawPcm;
  final Uint8List cleanedPcm;
  final Uint8List wavBytes;
  final int durationMs;
  final bool noiseCancelled;
  final double peakDb;
}

/// Streams live audio with real-time amplitude updates and auto-stops once the
/// user finishes speaking and pauses for [silenceMs].
final class VoiceModelCapture {
  final AudioRecorder _recorder = AudioRecorder();
  final Completer<void> _done = Completer<void>();
  bool _cancelled = false;
  bool _started = false;
  bool _used = false;

  void stopNow() {
    if (!_done.isCompleted) _done.complete();
  }

  void cancel() {
    _cancelled = true;
    stopNow();
  }

  Future<CapturedVoiceClip> capture({
    required bool noiseCancel,
    int silenceMs = 1200,
    int maxDurationMs = 12000,
    int initialWaitMs = 8000,
    double speechThresholdDb = -40,
    InputDevice? device,
    void Function(VoiceAmplitudeFrame frame)? onAmplitude,
  }) async {
    if (_used) throw StateError('capture_already_used');
    _used = true;

    final bytes = BytesBuilder(copy: false);
    final frame = Uint8List(640); // 20 ms @ 16 kHz, 16-bit mono
    var offset = 0;
    var heardSpeech = false;
    var quietMs = 0;
    var elapsedMs = 0;
    var peakDb = -120.0;
    StreamSubscription<Uint8List>? sub;
    Timer? maxTimer;
    Timer? initialTimer;
    Object? streamError;

    try {
      if (_done.isCompleted) throw StateError('voice_cancelled');
      if (!await _recorder.hasPermission()) {
        throw StateError('microphone_permission_denied');
      }
      if (_done.isCompleted) throw StateError('voice_cancelled');

      var resolvedDevice = device;
      if (resolvedDevice == null) {
        try {
          final inputs = await _recorder.listInputDevices();
          if (inputs.any((d) => VoiceRecorder.isVirtualLoopbackLabel(d.label))) {
            resolvedDevice = VoiceRecorder.selectPreferredInputDevice(inputs);
          }
        } catch (_) {}
      }
      if (_done.isCompleted) throw StateError('voice_cancelled');

      final stream = await _recorder.startStream(
        RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: VoiceDsp.sampleRate,
          numChannels: 1,
          device: resolvedDevice,
          noiseSuppress: noiseCancel,
          echoCancel: noiseCancel,
          autoGain: true,
        ),
      );
      _started = true;

      sub = stream.listen(
        (chunk) {
          if (_done.isCompleted) return;
          for (final b in chunk) {
            frame[offset++] = b;
            if (offset == frame.length) {
              bytes.add(Uint8List.fromList(frame));
              offset = 0;
              elapsedMs += 20;

              final db = _frameDb(frame);
              if (db > peakDb) peakDb = db;
              final speaking = db >= speechThresholdDb;
              if (speaking) {
                heardSpeech = true;
                quietMs = 0;
              } else if (heardSpeech) {
                quietMs += 20;
              }

              // Map -65 dB..-8 dB -> 0.0..1.0 for responsive live bar
              final norm = ((db + 65.0) / 57.0).clamp(0.0, 1.0);
              onAmplitude?.call(
                VoiceAmplitudeFrame(
                  normalized: norm,
                  db: db,
                  speaking: speaking,
                  elapsedMs: elapsedMs,
                ),
              );

              if ((heardSpeech && quietMs >= silenceMs) ||
                  elapsedMs >= maxDurationMs) {
                stopNow();
                break;
              }
            }
          }
        },
        onError: (Object error) {
          streamError = error;
          stopNow();
        },
        onDone: stopNow,
      );

      maxTimer = Timer(Duration(milliseconds: maxDurationMs), stopNow);
      initialTimer = Timer(Duration(milliseconds: initialWaitMs), () {
        if (!heardSpeech) stopNow();
      });

      await _done.future;
      await _recorder.stop();
      _started = false;

      if (_cancelled) throw StateError('voice_cancelled');
      if (streamError != null) throw StateError('voice_capture_failed');
      if (!heardSpeech) throw StateError('no_speech_detected');

      final rawPcm = bytes.takeBytes();
      final rawFloat = VoiceDsp.pcm16ToFloat(rawPcm);
      final cleanedFloat = VoiceDsp.preprocess(
        rawFloat,
        noiseCancel: noiseCancel,
      );
      final cleanedPcm = VoiceDsp.floatToPcm16(cleanedFloat);
      final wavBytes = VoiceDsp.encodeWav(cleanedPcm);
      final durationMs = cleanedPcm.length ~/ 32;

      return CapturedVoiceClip(
        rawPcm: rawPcm,
        cleanedPcm: cleanedPcm,
        wavBytes: wavBytes,
        durationMs: durationMs,
        noiseCancelled: noiseCancel,
        peakDb: peakDb,
      );
    } finally {
      maxTimer?.cancel();
      initialTimer?.cancel();
      await sub?.cancel();
      try {
        if (_started) await _recorder.cancel();
      } finally {
        await _recorder.dispose();
      }
    }
  }

  static double _frameDb(Uint8List frame) {
    final data = ByteData.sublistView(frame);
    double sumSq = 0;
    for (var i = 0; i < frame.length; i += 2) {
      final x = data.getInt16(i, Endian.little) / 32768.0;
      sumSq += x * x;
    }
    final rms = math.sqrt(sumSq / 320);
    return rms <= 1e-9 ? -120.0 : 20.0 * math.log(rms) / math.ln10;
  }
}
