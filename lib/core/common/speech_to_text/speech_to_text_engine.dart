import 'dart:io';

import 'package:speech_to_text/speech_to_text.dart';

/// Shared short-phrase speech recognition, independent of all business modules.
/// The caller owns its UI and decides what to do with recognized text.
final class SpeechToTextEngine {
  SpeechToTextEngine._();

  static final SpeechToTextEngine instance = SpeechToTextEngine._();

  final SpeechToText _speech = SpeechToText();
  Future<bool>? _initializing;
  bool _starting = false;
  bool _ending = false;
  bool _active = false;
  int _session = 0;
  void Function(String)? _onError;

  bool get isListening => _speech.isListening;

  /// Initialize only on explicit use, not on app startup.
  Future<bool> initialize() async {
    if (!Platform.isAndroid && !Platform.isWindows) return false;
    if (_speech.isAvailable) return true;
    final pending = _initializing;
    if (pending != null) return pending;

    final future = _speech.initialize(
      options: [SpeechToText.androidNoBluetooth],
      onError: (error) {
        if (!_active) return;
        final callback = _onError;
        _clearSession();
        callback?.call(error.errorMsg);
      },
      onStatus: (status) {
        if (status == SpeechToText.doneStatus && _active) {
          _clearSession();
        }
      },
    );
    _initializing = future;
    try {
      return await future;
    } finally {
      _initializing = null;
    }
  }

  /// Returns the recognizer's language list, not a guarantee of offline packs.
  Future<List<LocaleName>> getAvailableLanguages() async {
    if (!await initialize()) return const [];
    return _speech.locales();
  }

  /// Request on-device recognition only. No application-level cloud fallback.
  /// Windows dictation remains disabled until its offline behavior is verified.
  Future<bool> startListening({
    required String localeId,
    required void Function(String) onFinalResult,
    required void Function(String) onError,
    void Function(String)? onPartialResult,
  }) async {
    if (_starting || _ending || _active || _speech.isListening) {
      onError('speech_session_busy');
      return false;
    }
    if (!Platform.isAndroid) {
      onError('offline_speech_not_verified_on_this_platform');
      return false;
    }

    _starting = true;
    _active = true;
    final session = ++_session;
    _onError = onError;
    bool isCurrent() => _active && _session == session;

    try {
      if (!await initialize()) {
        if (isCurrent()) {
          _clearSession();
          onError('speech_unavailable_or_microphone_permission_denied');
        }
        return false;
      }
      if (!isCurrent()) return false;

      final locales = await _speech.locales();
      if (!isCurrent()) return false;
      final normalized = localeId.replaceAll('-', '_').toLowerCase();
      final matches = locales.where(
        (locale) =>
            locale.localeId.replaceAll('-', '_').toLowerCase() == normalized,
      );
      if (matches.isEmpty) {
        _clearSession();
        onError('speech_language_not_supported');
        return false;
      }

      await _speech.listen(
        onResult: (result) {
          if (!isCurrent()) return;
          final words = result.recognizedWords.trim();
          if (result.finalResult) {
            if (words.isNotEmpty) onFinalResult(words);
          } else if (words.isNotEmpty) {
            onPartialResult?.call(words);
          }
        },
        listenOptions: SpeechListenOptions(
          localeId: matches.first.localeId,
          onDevice: true,
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 3),
        ),
      );
      if (_session != session) {
        await _speech.cancel();
        return false;
      }
      return _active;
    } catch (_) {
      if (isCurrent()) {
        _clearSession();
        onError('speech_recognition_failed');
      }
      return false;
    } finally {
      _starting = false;
    }
  }

  /// Stop listening and allow the recognizer to deliver its final result.
  Future<void> stopListening() async {
    if (_starting || _ending || !_active) return;
    _ending = true;
    try {
      await _speech.stop();
    } catch (_) {
      final callback = _onError;
      _clearSession();
      callback?.call('speech_stop_failed');
    } finally {
      _ending = false;
    }
  }

  /// Discard this session and suppress any subsequent result callbacks.
  Future<void> cancelListening() async {
    if (_ending) return;
    final callback = _onError;
    _clearSession();
    _ending = true;
    try {
      await _speech.cancel();
    } catch (_) {
      callback?.call('speech_cancel_failed');
    } finally {
      _ending = false;
    }
  }

  void _clearSession() {
    _active = false;
    _onError = null;
    _session++;
  }
}
