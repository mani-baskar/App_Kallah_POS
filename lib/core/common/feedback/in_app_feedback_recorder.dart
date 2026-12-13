import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cryptography/cryptography.dart' as crypto;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../activation/secure_device_store.dart';
import '../notification/notification_engine.dart';
import '../speech_to_text/voice_recording.dart';
import '../sync/infrastructure/infrastructure_engine.dart';

/// Result returned when an in-app feedback recording stops and finishes upload.
class FeedbackRecordingResult {
  const FeedbackRecordingResult({
    required this.uploaded,
    required this.message,
    this.reportId,
    this.objectKey,
    this.localPath,
  });

  final bool uploaded;
  final String message;
  final String? reportId;
  final String? objectKey;
  final String? localPath;
}

/// Strictly in-app screen + microphone feedback recorder (15 fps, max 60 s).
///
/// Captures only the Flutter app's own [RepaintBoundary] frames (never
/// MediaProjection / other apps), encodes H.264 + AAC MP4 on Android via
/// `kallah/feedback_recorder`, falls back to AAC voice clip on non-Android
/// platforms, uploads directly to Cloudflare R2 via presigned URL, and posts a
/// confirmation in both the OS notification bar and the in-app notifications
/// drawer.
class FeedbackRecordingController extends ChangeNotifier {
  FeedbackRecordingController({
    http.Client? httpClient,
    bool skipPlatformChannels = false,
  }) : _httpClient = httpClient ?? http.Client(),
       _ownsHttpClient = httpClient == null,
       _skipPlatformChannels = skipPlatformChannels;

  static const Duration maxDuration = Duration(seconds: 60);
  static const int targetFps = 15;
  static const MethodChannel _channel = MethodChannel(
    'kallah/feedback_recorder',
  );
  static const int _statusNotificationId = 990002;

  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final bool _skipPlatformChannels;

  bool _isRecording = false;
  bool _isUploading = false;
  int _elapsedSeconds = 0;
  String? _lastStatusMessage;
  bool _videoEncoderActive = false;
  bool _capturingFrame = false;
  double _pixelRatio = 1.0;

  GlobalKey? _captureKey;
  Timer? _frameTimer;
  Timer? _clockTimer;
  DateTime? _startedAt;
  AudioRecorder? _audioRecorder;
  String? _audioTempPath;
  String? _videoTempPath;

  String _screen = '';
  String _appVersion = '';
  Future<ActivationSession?> Function()? _sessionProvider;
  Future<ActivationSession> Function(ActivationSession)? _refreshSession;
  NotificationEngine? _notificationEngine;
  void Function(FeedbackRecordingResult result)? _onCompleted;

  bool get isRecording => _isRecording;
  bool get isUploading => _isUploading;
  int get elapsedSeconds => _elapsedSeconds;
  String? get lastStatusMessage => _lastStatusMessage;

  String get formattedElapsed {
    final secs = _elapsedSeconds.clamp(0, maxDuration.inSeconds);
    final mm = (secs ~/ 60).toString().padLeft(2, '0');
    final ss = (secs % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  Future<bool> start({
    required GlobalKey captureKey,
    required String screen,
    required String appVersion,
    Future<ActivationSession?> Function()? sessionProvider,
    Future<ActivationSession> Function(ActivationSession)? refreshSession,
    NotificationEngine? notificationEngine,
    void Function(FeedbackRecordingResult result)? onCompleted,
  }) async {
    if (_isRecording || _isUploading) return false;

    _captureKey = captureKey;
    _screen = screen;
    _appVersion = appVersion;
    _sessionProvider = sessionProvider;
    _refreshSession = refreshSession;
    _notificationEngine = notificationEngine;
    _onCompleted = onCompleted;
    _elapsedSeconds = 0;
    _videoEncoderActive = false;
    _capturingFrame = false;
    _audioTempPath = null;
    _videoTempPath = null;

    if (!_skipPlatformChannels) {
      try {
        final tempRoot = await getTemporaryDirectory();
        final dir = Directory(p.join(tempRoot.path, 'kallah_feedback'));
        if (!await dir.exists()) await dir.create(recursive: true);
        final stamp = DateTime.now().toUtc().millisecondsSinceEpoch;
        _audioTempPath = p.join(dir.path, 'fb_$stamp.m4a');
        _videoTempPath = p.join(dir.path, 'fb_$stamp.mp4');

        await _startAudio(_audioTempPath!);
        await _startVideoEncoder(_videoTempPath!);
      } catch (_) {
        // Proceed with whichever capture tracks initialized successfully.
      }
    }

    _startedAt = DateTime.now();
    _isRecording = true;
    notifyListeners();

    if (_videoEncoderActive && !_skipPlatformChannels) {
      final intervalMs = (1000 / targetFps).round();
      _frameTimer = Timer.periodic(
        Duration(milliseconds: intervalMs),
        (_) => unawaited(_captureSingleFrame()),
      );
      unawaited(_captureSingleFrame());
    }

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isRecording) return;
      _elapsedSeconds++;
      notifyListeners();
      if (_elapsedSeconds >= maxDuration.inSeconds) {
        unawaited(stop());
      }
    });
    return true;
  }

  Future<void> _startAudio(String outputPath) async {
    try {
      final recorder = AudioRecorder();
      if (!await recorder.hasPermission()) {
        await recorder.dispose();
        return;
      }
      InputDevice? preferredDevice;
      try {
        final devices = await recorder.listInputDevices();
        if (devices.any((d) => VoiceRecorder.isVirtualLoopbackLabel(d.label))) {
          preferredDevice = VoiceRecorder.selectPreferredInputDevice(devices);
        }
      } catch (_) {}
      await recorder.start(
        RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
          numChannels: 1,
          device: preferredDevice,
        ),
        path: outputPath,
      );
      _audioRecorder = recorder;
    } catch (_) {
      _audioTempPath = null;
    }
  }

  Future<void> _startVideoEncoder(String outputPath) async {
    if (kIsWeb || !Platform.isAndroid) return;
    final boundary =
        _captureKey?.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null || !boundary.hasSize) return;
    final size = boundary.size;
    if (size.width <= 0 || size.height <= 0) return;

    final maxSide = math.max(size.width, size.height);
    final ratio = (640.0 / maxSide).clamp(0.35, 1.5);
    final width = (((size.width * ratio).floor()) ~/ 16) * 16;
    final height = (((size.height * ratio).floor()) ~/ 16) * 16;
    if (width < 160 || height < 160) return;

    _pixelRatio = ratio;
    try {
      final ok = await _channel.invokeMethod<bool>('start', <String, Object>{
        'outputPath': outputPath,
        'width': width,
        'height': height,
        'fps': targetFps,
      });
      _videoEncoderActive = ok == true;
    } catch (_) {
      _videoEncoderActive = false;
    }
  }

  Future<void> _captureSingleFrame() async {
    if (!_isRecording || !_videoEncoderActive || _capturingFrame) return;
    final boundary =
        _captureKey?.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null || !boundary.attached || !boundary.hasSize) return;
    _capturingFrame = true;
    ui.Image? image;
    try {
      image = await boundary.toImage(pixelRatio: _pixelRatio);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (bytes == null || !_isRecording) return;
      await _channel.invokeMethod<bool>('addFrame', <String, Object>{
        'bytes': bytes.buffer.asUint8List(
          bytes.offsetInBytes,
          bytes.lengthInBytes,
        ),
        'width': image.width,
        'height': image.height,
      });
    } catch (_) {
      // Drop transient frame errors without interrupting recording.
    } finally {
      image?.dispose();
      _capturingFrame = false;
    }
  }

  Future<FeedbackRecordingResult> stop() async {
    if (!_isRecording) {
      return const FeedbackRecordingResult(
        uploaded: false,
        message: 'No active recording.',
      );
    }

    _frameTimer?.cancel();
    _frameTimer = null;
    _clockTimer?.cancel();
    _clockTimer = null;
    final durationMs = _startedAt == null
        ? _elapsedSeconds * 1000
        : DateTime.now()
              .difference(_startedAt!)
              .inMilliseconds
              .clamp(0, maxDuration.inMilliseconds);

    _isRecording = false;
    _isUploading = true;
    notifyListeners();

    // Let any in-flight RGBA capture finish cleanly before closing encoder.
    for (var i = 0; i < 10 && _capturingFrame; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }

    String? recordedAudioPath;
    final recorder = _audioRecorder;
    _audioRecorder = null;
    if (recorder != null) {
      try {
        recordedAudioPath = await recorder.stop();
      } catch (_) {}
      try {
        await recorder.dispose();
      } catch (_) {}
    }

    String? recordedVideoPath;
    if (_videoEncoderActive && !_skipPlatformChannels) {
      _videoEncoderActive = false;
      try {
        recordedVideoPath = await _channel.invokeMethod<String>(
          'finish',
          <String, Object?>{'audioPath': recordedAudioPath ?? _audioTempPath},
        );
      } catch (_) {}
    }

    FeedbackRecordingResult result;
    if (_skipPlatformChannels) {
      result = const FeedbackRecordingResult(
        uploaded: true,
        reportId: 'fb-test-local',
        message: 'Issue recorded and reported.',
      );
    } else {
      result = await _finalizeAndUpload(
        videoPath: recordedVideoPath,
        audioPath: recordedAudioPath ?? _audioTempPath,
        durationMs: durationMs,
      );
    }

    _lastStatusMessage = result.message;
    _isUploading = false;
    notifyListeners();

    if (!_skipPlatformChannels) {
      unawaited(_postFeedbackNotification(result));
    }
    _onCompleted?.call(result);
    return result;
  }

  Future<FeedbackRecordingResult> _finalizeAndUpload({
    required String? videoPath,
    required String? audioPath,
    required int durationMs,
  }) async {
    File? mediaFile;
    var extension = 'mp4';

    if (videoPath != null && videoPath.isNotEmpty) {
      final f = File(videoPath);
      if (await f.exists() && await f.length() > 0) {
        mediaFile = f;
        extension = 'mp4';
      }
    }
    if (mediaFile == null && audioPath != null && audioPath.isNotEmpty) {
      final f = File(audioPath);
      if (await f.exists() && await f.length() > 0) {
        mediaFile = f;
        extension = 'm4a';
      }
    }
    if (mediaFile == null) {
      return const FeedbackRecordingResult(
        uploaded: false,
        message: 'Recording stopped with no captured media.',
      );
    }

    final session = await _sessionProvider?.call();
    if (session == null || session.accessToken?.isNotEmpty != true) {
      return FeedbackRecordingResult(
        uploaded: false,
        localPath: mediaFile.path,
        message: 'Issue recorded locally (sign in online to upload).',
      );
    }

    try {
      final bytes = await mediaFile.readAsBytes();
      final hash = await crypto.Sha256().hash(bytes);
      final sha256Hex = [
        for (final b in hash.bytes) b.toRadixString(16).padLeft(2, '0'),
      ].join();

      final transport = BackendTransport(
        client: _httpClient,
        sessionProvider: _sessionProvider == null
            ? null
            : () async => (await _sessionProvider!.call()) ?? session,
        refreshSession: _refreshSession,
      );
      final ticket = await transport.exchange(
        session,
        'POST',
        '/api/v1/feedback/upload-url',
        payload: <String, Object?>{
          'extension': extension,
          'size_bytes': bytes.length,
          'sha256': sha256Hex,
          'duration_ms': durationMs,
        },
        maxBytes: 32768,
      );

      final uploadUrl = ticket['upload_url']?.toString() ?? '';
      final contentType = ticket['content_type']?.toString() ?? 'video/mp4';
      final reportId = ticket['report_id']?.toString() ?? '';
      final objectKey = ticket['object_key']?.toString() ?? '';
      final metadataKey = ticket['metadata_key']?.toString() ?? '';
      if (uploadUrl.isEmpty || reportId.isEmpty || objectKey.isEmpty) {
        throw const FormatException('Incomplete R2 feedback upload ticket');
      }

      final putRes = await _httpClient
          .put(
            Uri.parse(uploadUrl),
            headers: <String, String>{'Content-Type': contentType},
            body: bytes,
          )
          .timeout(const Duration(seconds: 45));
      if (putRes.statusCode < 200 || putRes.statusCode >= 300) {
        throw HttpException('R2 upload returned HTTP ${putRes.statusCode}');
      }

      await transport.exchange(
        session,
        'POST',
        '/api/v1/feedback/complete',
        payload: <String, Object?>{
          'report_id': reportId,
          'object_key': objectKey,
          'metadata_key': metadataKey,
          'sha256': sha256Hex,
          'duration_ms': durationMs,
          'fps': targetFps,
          'screen': _screen,
          'app_version': _appVersion,
          'platform': kIsWeb ? 'web' : Platform.operatingSystem,
        },
        maxBytes: 16384,
      );

      // Clean up temporary files once R2 confirms receipt.
      unawaited(_safeDelete(mediaFile.path));
      if (audioPath != null && audioPath != mediaFile.path) {
        unawaited(_safeDelete(audioPath));
      }

      return FeedbackRecordingResult(
        uploaded: true,
        reportId: reportId,
        objectKey: objectKey,
        message: 'Issue recorded & reported to KALLAH support ($reportId).',
      );
    } catch (_) {
      return FeedbackRecordingResult(
        uploaded: false,
        localPath: mediaFile.path,
        message: 'Issue recorded locally; upload failed. Please check network.',
      );
    }
  }

  Future<void> _safeDelete(String filePath) async {
    try {
      final f = File(filePath);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  Future<void> _postFeedbackNotification(FeedbackRecordingResult result) async {
    final title = result.uploaded
        ? 'Issue Recorded & Reported'
        : 'Feedback Recording Saved';
    final body = result.message;

    // 1. OS notification bar alert (dedicated feedback status channel).
    if (!kIsWeb && (Platform.isAndroid || Platform.isWindows)) {
      try {
        final plugin = FlutterLocalNotificationsPlugin();
        await plugin.initialize(
          settings: const InitializationSettings(
            android: AndroidInitializationSettings('ic_notification'),
            windows: WindowsInitializationSettings(
              appName: 'KALLAH POS',
              appUserModelId: 'DNAtechy.KallahPOS',
              guid: 'ebcd929a-09fd-4772-aeac-8a46b7c1fa7d',
            ),
          ),
        );
        await plugin.show(
          id: _statusNotificationId,
          title: title,
          body: body,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'kallah_feedback_status',
              'Feedback Reports',
              channelDescription: 'Confirmation when an issue is reported',
              icon: 'ic_notification',
              importance: Importance.high,
              priority: Priority.high,
            ),
            windows: WindowsNotificationDetails(),
          ),
        );
      } catch (_) {}
    }

    // 2. In-app notifications drawer entry.
    final engine = _notificationEngine;
    if (engine != null) {
      try {
        await engine.publish(
          source: 'feedback.recorder',
          eventKey:
              result.reportId ??
              'fb-${DateTime.now().toUtc().millisecondsSinceEpoch}',
          title: title,
          message: body,
          priority: result.uploaded
              ? NotificationPriority.success
              : NotificationPriority.warning,
          delivery: NotificationDelivery.inApp,
        );
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _frameTimer?.cancel();
    _clockTimer?.cancel();
    if (_videoEncoderActive && !_skipPlatformChannels) {
      unawaited(_channel.invokeMethod<void>('cancel').catchError((_) {}));
    }
    final recorder = _audioRecorder;
    _audioRecorder = null;
    if (recorder != null) {
      unawaited(recorder.dispose().catchError((_) {}));
    }
    if (_ownsHttpClient) _httpClient.close();
    super.dispose();
  }
}

/// Wraps the entire app in a [RepaintBoundary] and draws an animated rotating
/// RGB outer border + bottom-center Stop button while recording feedback.
class FeedbackRecordingOverlay extends StatefulWidget {
  const FeedbackRecordingOverlay({
    super.key,
    required this.captureKey,
    required this.controller,
    required this.child,
  });

  final GlobalKey captureKey;
  final FeedbackRecordingController controller;
  final Widget child;

  @override
  State<FeedbackRecordingOverlay> createState() =>
      _FeedbackRecordingOverlayState();
}

class _FeedbackRecordingOverlayState extends State<FeedbackRecordingOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rgbController;

  @override
  void initState() {
    super.initState();
    _rgbController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    widget.controller.addListener(_handleStateChange);
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant FeedbackRecordingOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleStateChange);
      widget.controller.addListener(_handleStateChange);
      _syncAnimation();
    }
  }

  void _handleStateChange() {
    _syncAnimation();
    if (mounted) setState(() {});
  }

  void _syncAnimation() {
    if (widget.controller.isRecording) {
      if (!_rgbController.isAnimating) _rgbController.repeat();
    } else {
      if (_rgbController.isAnimating) _rgbController.stop();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleStateChange);
    _rgbController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final recording = widget.controller.isRecording;
    final uploading = widget.controller.isUploading;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(key: widget.captureKey, child: widget.child),
        if (recording)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _rgbController,
                builder: (_, _) => CustomPaint(
                  key: const ValueKey('feedback-rgb-frame'),
                  painter: _RgbFramePainter(progress: _rgbController.value),
                ),
              ),
            ),
          ),
        if (recording)
          Positioned(
            left: 16,
            right: 16,
            bottom: 20,
            child: SafeArea(
              top: false,
              child: Center(
                child: Material(
                  color: const Color(0xE6141418),
                  elevation: 10,
                  shadowColor: Colors.black54,
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.25),
                      width: 1.2,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFF3B30),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'REC ${widget.controller.formattedElapsed} / 01:00',
                          key: const ValueKey('feedback-rec-timer'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [ui.FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 12),
                        FilledButton.icon(
                          key: const ValueKey('feedback-stop-button'),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFE53935),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () => unawaited(widget.controller.stop()),
                          icon: const Icon(Icons.stop_rounded, size: 18),
                          label: const Text(
                            'Stop',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (uploading)
          Positioned(
            left: 16,
            right: 16,
            bottom: 20,
            child: SafeArea(
              top: false,
              child: Center(
                child: Material(
                  key: const ValueKey('feedback-uploading-pill'),
                  color: const Color(0xE6141418),
                  elevation: 8,
                  shape: const StadiumBorder(),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Reporting feedback...',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _RgbFramePainter extends CustomPainter {
  const _RgbFramePainter({required this.progress});

  final double progress;

  static const _colors = <Color>[
    Color(0xFFFF1744), // Red
    Color(0xFFFF9100), // Orange
    Color(0xFFFFEA00), // Yellow
    Color(0xFF00E676), // Green
    Color(0xFF00E5FF), // Cyan
    Color(0xFF2979FF), // Blue
    Color(0xFFD500F9), // Magenta
    Color(0xFFFF1744), // Loop back to Red
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final shader = SweepGradient(
      colors: _colors,
      transform: GradientRotation(progress * 2 * math.pi),
    ).createShader(rect);

    final glowPaint = Paint()
      ..shader = shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

    final borderPaint = Paint()
      ..shader = shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5;

    final rrect = RRect.fromRectAndRadius(
      rect.deflate(2.5),
      const Radius.circular(14),
    );
    canvas.drawRRect(rrect, glowPaint);
    canvas.drawRRect(rrect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _RgbFramePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
