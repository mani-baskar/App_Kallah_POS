import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../activation/secure_device_store.dart';
import '../../config/app_environment.dart';
import 'voice_dsp.dart';

/// Product item shown in the guided 1-by-1 voice trainer.
final class VoiceModelProduct {
  const VoiceModelProduct({
    required this.id,
    required this.name,
    required this.subtitle,
  });

  final String id;
  final String name;
  final String subtitle;
}

/// Default isolated sample catalogue for the Test Page Voice Model trainer.
const List<VoiceModelProduct> defaultVoiceModelProducts = [
  VoiceModelProduct(
    id: 'prod_aavin_milk',
    name: 'Aavin Milk 500ml',
    subtitle: 'ஆவின் பால் · aavin milk',
  ),
  VoiceModelProduct(
    id: 'prod_britannia_bread',
    name: 'Britannia Bread 400g',
    subtitle: 'பிரிட்டானியா பிரெட் · bread',
  ),
  VoiceModelProduct(
    id: 'prod_tata_salt',
    name: 'Tata Salt 1kg',
    subtitle: 'டாடா உப்பு · tata salt',
  ),
  VoiceModelProduct(
    id: 'prod_colgate_paste',
    name: 'Colgate Toothpaste 100g',
    subtitle: 'கோல்கேட் பேஸ்ட் · colgate',
  ),
  VoiceModelProduct(
    id: 'prod_arun_icecream',
    name: 'Arun Ice Cream 1L',
    subtitle: 'அருண் ஐஸ்கிரீம் · ice cream',
  ),
];

/// Metadata for a single locally saved product voice clip (.wav).
final class VoiceSampleRecord {
  const VoiceSampleRecord({
    required this.sampleId,
    required this.productId,
    required this.productName,
    required this.wavRelativePath,
    required this.durationMs,
    required this.noiseCancelled,
    required this.createdAtUtc,
    required this.r2SyncStatus,
    this.r2ObjectKey,
  });

  final String sampleId;
  final String productId;
  final String productName;
  final String wavRelativePath;
  final int durationMs;
  final bool noiseCancelled;
  final String createdAtUtc;
  final String r2SyncStatus; // 'pending' | 'synced' | 'error'
  final String? r2ObjectKey;

  VoiceSampleRecord copyWith({
    String? r2SyncStatus,
    String? r2ObjectKey,
  }) => VoiceSampleRecord(
    sampleId: sampleId,
    productId: productId,
    productName: productName,
    wavRelativePath: wavRelativePath,
    durationMs: durationMs,
    noiseCancelled: noiseCancelled,
    createdAtUtc: createdAtUtc,
    r2SyncStatus: r2SyncStatus ?? this.r2SyncStatus,
    r2ObjectKey: r2ObjectKey ?? this.r2ObjectKey,
  );

  Map<String, Object?> toJson() => {
    'sample_id': sampleId,
    'product_id': productId,
    'product_name': productName,
    'wav_relative_path': wavRelativePath,
    'duration_ms': durationMs,
    'noise_cancelled': noiseCancelled,
    'created_at_utc': createdAtUtc,
    'r2_sync_status': r2SyncStatus,
    'r2_object_key': r2ObjectKey,
  };

  factory VoiceSampleRecord.fromJson(Map<String, dynamic> json) =>
      VoiceSampleRecord(
        sampleId: json['sample_id']?.toString() ?? '',
        productId: json['product_id']?.toString() ?? '',
        productName: json['product_name']?.toString() ?? '',
        wavRelativePath: json['wav_relative_path']?.toString() ?? '',
        durationMs: (json['duration_ms'] as num?)?.toInt() ?? 0,
        noiseCancelled: json['noise_cancelled'] != false,
        createdAtUtc: json['created_at_utc']?.toString() ?? '',
        r2SyncStatus: json['r2_sync_status']?.toString() ?? 'pending',
        r2ObjectKey: json['r2_object_key']?.toString(),
      );
}

/// One trained acoustic template (MFCC+Delta sequence) linked to a product.
final class VoiceProductTemplate {
  const VoiceProductTemplate({
    required this.sampleId,
    required this.productId,
    required this.productName,
    required this.features,
  });

  final String sampleId;
  final String productId;
  final String productName;
  final List<List<double>> features;

  Map<String, Object?> toJson() => {
    'sample_id': sampleId,
    'product_id': productId,
    'product_name': productName,
    'features': features,
  };

  factory VoiceProductTemplate.fromJson(Map<String, dynamic> json) {
    final rawFrames = (json['features'] as List?) ?? const [];
    final frames = rawFrames
        .whereType<List>()
        .map(
          (row) => row
              .map((v) => (v as num).toDouble())
              .toList(growable: false),
        )
        .toList(growable: false);
    return VoiceProductTemplate(
      sampleId: json['sample_id']?.toString() ?? '',
      productId: json['product_id']?.toString() ?? '',
      productName: json['product_name']?.toString() ?? '',
      features: frames,
    );
  }
}

/// Trained local acoustic model merging all existing + newly added clips.
final class TrainedVoiceModel {
  const TrainedVoiceModel({
    required this.modelVersion,
    required this.trainedAtUtc,
    required this.productCount,
    required this.sampleCount,
    required this.templates,
    this.r2SyncStatus = 'pending',
    this.r2ObjectKey,
  });

  final int modelVersion;
  final String trainedAtUtc;
  final int productCount;
  final int sampleCount;
  final List<VoiceProductTemplate> templates;
  final String r2SyncStatus;
  final String? r2ObjectKey;

  TrainedVoiceModel copyWith({
    String? r2SyncStatus,
    String? r2ObjectKey,
  }) => TrainedVoiceModel(
    modelVersion: modelVersion,
    trainedAtUtc: trainedAtUtc,
    productCount: productCount,
    sampleCount: sampleCount,
    templates: templates,
    r2SyncStatus: r2SyncStatus ?? this.r2SyncStatus,
    r2ObjectKey: r2ObjectKey ?? this.r2ObjectKey,
  );

  Map<String, Object?> toJson() => {
    'model_version': modelVersion,
    'trained_at_utc': trainedAtUtc,
    'product_count': productCount,
    'sample_count': sampleCount,
    'r2_sync_status': r2SyncStatus,
    'r2_object_key': r2ObjectKey,
    'templates': [for (final t in templates) t.toJson()],
  };

  factory TrainedVoiceModel.fromJson(Map<String, dynamic> json) {
    final rawTemplates = (json['templates'] as List?) ?? const [];
    return TrainedVoiceModel(
      modelVersion: (json['model_version'] as num?)?.toInt() ?? 1,
      trainedAtUtc: json['trained_at_utc']?.toString() ?? '',
      productCount: (json['product_count'] as num?)?.toInt() ?? 0,
      sampleCount: (json['sample_count'] as num?)?.toInt() ?? 0,
      r2SyncStatus: json['r2_sync_status']?.toString() ?? 'pending',
      r2ObjectKey: json['r2_object_key']?.toString(),
      templates: rawTemplates
          .whereType<Map>()
          .map(
            (m) => VoiceProductTemplate.fromJson(
              Map<String, dynamic>.from(m),
            ),
          )
          .toList(growable: false),
    );
  }
}

/// Ranked match candidate returned by [VoiceModelStore.matchClip].
final class VoiceMatchResult {
  const VoiceMatchResult({
    required this.productId,
    required this.productName,
    required this.confidence,
    required this.distance,
    required this.matchedSampleId,
  });

  final String productId;
  final String productName;
  final double confidence; // 0.0 .. 1.0
  final double distance;
  final String matchedSampleId;
}

/// Result of syncing pending local WAV samples + trained model to Cloudflare R2.
final class VoiceR2SyncSummary {
  const VoiceR2SyncSummary({
    required this.uploadedSamples,
    required this.uploadedModel,
    required this.pendingSamples,
    this.message,
  });

  final int uploadedSamples;
  final bool uploadedModel;
  final int pendingSamples;
  final String? message;
}

/// Local-first WAV sample storage, incremental MFCC+DTW model trainer,
/// and Cloudflare R2 sync client (via api.kallah.in presigned PUT URLs).
final class VoiceModelStore {
  VoiceModelStore({
    this.scopeKey = 'voice_model_test',
    Future<Directory> Function()? rootDirectoryProvider,
    this.httpClient,
    this.sessionLoader,
  }) : _rootDirProvider = rootDirectoryProvider ?? getApplicationSupportDirectory;

  final String scopeKey;
  final Future<Directory> Function() _rootDirProvider;
  final http.Client? httpClient;
  final Future<ActivationSession?> Function()? sessionLoader;

  static const _uploadUrlPath = '/api/v1/voice-models/upload-url';

  Future<Directory> _baseDir() async {
    final root = await _rootDirProvider();
    final dir = Directory(p.join(root.path, 'voice_model', scopeKey));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _indexFile() async =>
      File(p.join((await _baseDir()).path, 'samples_index.json'));

  Future<File> _modelFile() async =>
      File(p.join((await _baseDir()).path, 'voice_model.json'));

  Future<List<VoiceSampleRecord>> listSamples() async {
    final file = await _indexFile();
    if (!await file.exists()) return const [];
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map(
            (m) => VoiceSampleRecord.fromJson(Map<String, dynamic>.from(m)),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _writeSamplesIndex(List<VoiceSampleRecord> samples) async {
    final file = await _indexFile();
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert([
        for (final s in samples) s.toJson(),
      ]),
      flush: true,
    );
  }

  Future<TrainedVoiceModel?> loadModel() async {
    final file = await _modelFile();
    if (!await file.exists()) return null;
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      return TrainedVoiceModel.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return null;
    }
  }

  /// Saves a cleaned 16 kHz mono WAV clip locally and marks it `pending` for R2.
  Future<VoiceSampleRecord> saveSample({
    required VoiceModelProduct product,
    required Uint8List wavBytes,
    required int durationMs,
    required bool noiseCancelled,
  }) async {
    final base = await _baseDir();
    final productDir = Directory(p.join(base.path, 'samples', product.id));
    if (!await productDir.exists()) {
      await productDir.create(recursive: true);
    }
    final now = DateTime.now().toUtc();
    final rand = math.Random().nextInt(9999).toString().padLeft(4, '0');
    final sampleId = 'smp_${now.millisecondsSinceEpoch}_$rand';
    final relPath = p.join('samples', product.id, '$sampleId.wav');
    final wavFile = File(p.join(base.path, relPath));
    await wavFile.writeAsBytes(wavBytes, flush: true);

    final record = VoiceSampleRecord(
      sampleId: sampleId,
      productId: product.id,
      productName: product.name,
      wavRelativePath: relPath,
      durationMs: durationMs,
      noiseCancelled: noiseCancelled,
      createdAtUtc: now.toIso8601String(),
      r2SyncStatus: 'pending',
    );
    final existing = List<VoiceSampleRecord>.from(await listSamples())
      ..add(record);
    await _writeSamplesIndex(existing);
    return record;
  }

  Future<Uint8List?> readSampleWav(VoiceSampleRecord record) async {
    final base = await _baseDir();
    final file = File(p.join(base.path, record.wavRelativePath));
    if (!await file.exists()) return null;
    return file.readAsBytes();
  }

  Future<void> deleteSample(String sampleId) async {
    final base = await _baseDir();
    final existing = await listSamples();
    final kept = <VoiceSampleRecord>[];
    for (final s in existing) {
      if (s.sampleId == sampleId) {
        final file = File(p.join(base.path, s.wavRelativePath));
        if (await file.exists()) {
          await file.delete();
        }
      } else {
        kept.add(s);
      }
    }
    await _writeSamplesIndex(kept);
  }

  /// Deletes all saved local voice clips and the trained model for a fresh start.
  Future<void> clearAllSamples() async {
    final base = await _baseDir();
    final samplesDir = Directory(p.join(base.path, 'samples'));
    if (await samplesDir.exists()) {
      await samplesDir.delete(recursive: true);
    }
    final idx = await _indexFile();
    if (await idx.exists()) await idx.delete();
    final mdl = await _modelFile();
    if (await mdl.exists()) await mdl.delete();
  }

  /// Trains (or re-trains) the unified model by combining ALL existing + newly
  /// recorded local WAV clips across every product.
  Future<TrainedVoiceModel> trainModel() async {
    final base = await _baseDir();
    final samples = await listSamples();
    final prevModel = await loadModel();
    final templates = <VoiceProductTemplate>[];
    final productIds = <String>{};

    for (final sample in samples) {
      final file = File(p.join(base.path, sample.wavRelativePath));
      if (!await file.exists()) continue;
      final wavBytes = await file.readAsBytes();
      final pcm = VoiceDsp.decodeWavPcm(wavBytes);
      if (pcm.isEmpty) continue;
      final floats = VoiceDsp.pcm16ToFloat(pcm);
      final features = VoiceDsp.extractFeatures(
        floats,
        noiseCancel: sample.noiseCancelled,
      );
      if (features.isEmpty) continue;
      templates.add(
        VoiceProductTemplate(
          sampleId: sample.sampleId,
          productId: sample.productId,
          productName: sample.productName,
          features: features,
        ),
      );
      productIds.add(sample.productId);
    }

    final model = TrainedVoiceModel(
      modelVersion: (prevModel?.modelVersion ?? 0) + 1,
      trainedAtUtc: DateTime.now().toUtc().toIso8601String(),
      productCount: productIds.length,
      sampleCount: templates.length,
      templates: templates,
      r2SyncStatus: 'pending',
    );
    final file = await _modelFile();
    await file.writeAsString(jsonEncode(model.toJson()), flush: true);
    return model;
  }

  /// Matches a freshly spoken clip against the trained local model using DTW.
  Future<List<VoiceMatchResult>> matchAudio({
    required Uint8List pcm16,
    required bool noiseCancel,
    TrainedVoiceModel? modelOverride,
    int limit = 3,
  }) async {
    final model = modelOverride ?? await loadModel();
    if (model == null || model.templates.isEmpty) return const [];
    final queryFeatures = VoiceDsp.extractFeatures(
      VoiceDsp.pcm16ToFloat(pcm16),
      noiseCancel: noiseCancel,
    );
    if (queryFeatures.isEmpty) return const [];

    // Best template distance per product (handles multiple voices per product!)
    final bestByProduct = <String, VoiceMatchResult>{};
    for (final tpl in model.templates) {
      final dist = VoiceDsp.dtwDistance(queryFeatures, tpl.features);
      final conf = VoiceDsp.distanceToConfidence(dist);
      final prev = bestByProduct[tpl.productId];
      if (prev == null || dist < prev.distance) {
        bestByProduct[tpl.productId] = VoiceMatchResult(
          productId: tpl.productId,
          productName: tpl.productName,
          confidence: conf,
          distance: dist,
          matchedSampleId: tpl.sampleId,
        );
      }
    }

    final ranked = bestByProduct.values.toList()
      ..sort((a, b) => a.distance.compareTo(b.distance));
    return ranked.take(limit).toList(growable: false);
  }

  /// Uploads pending local WAV clips and latest `voice_model.json` to Cloudflare
  /// R2 via `POST /api/v1/voice-models/upload-url` presigned PUT URLs.
  Future<VoiceR2SyncSummary> syncPendingToR2() async {
    final samples = await listSamples();
    final pendingBefore = samples
        .where((s) => s.r2SyncStatus != 'synced')
        .length;
    final model = await loadModel();
    final modelNeedsSync = model != null && model.r2SyncStatus != 'synced';

    if (pendingBefore == 0 && !modelNeedsSync) {
      return const VoiceR2SyncSummary(
        uploadedSamples: 0,
        uploadedModel: false,
        pendingSamples: 0,
        message: 'All voice clips and model are synced to R2.',
      );
    }

    final session = sessionLoader != null
        ? await sessionLoader!()
        : await SecureDeviceStore().readActivation();
    final token = session?.accessToken;
    if (token == null || token.isEmpty) {
      return VoiceR2SyncSummary(
        uploadedSamples: 0,
        uploadedModel: false,
        pendingSamples: pendingBefore,
        message: 'Saved locally. Activate device to sync clips to R2.',
      );
    }

    final client = httpClient ?? http.Client();
    final ownsClient = httpClient == null;
    var uploadedSamples = 0;
    var uploadedModel = false;
    String? lastError;

    try {
      final base = await _baseDir();
      final updated = <VoiceSampleRecord>[];

      for (final sample in samples) {
        if (sample.r2SyncStatus == 'synced') {
          updated.add(sample);
          continue;
        }
        final wavFile = File(p.join(base.path, sample.wavRelativePath));
        if (!await wavFile.exists()) {
          updated.add(sample);
          continue;
        }
        try {
          final wavBytes = await wavFile.readAsBytes();
          final objectKey = await _uploadViaPresignedUrl(
            client: client,
            token: token,
            kind: 'sample',
            productId: sample.productId,
            filename: '${sample.sampleId}.wav',
            contentType: 'audio/wav',
            bytes: wavBytes,
          );
          uploadedSamples++;
          updated.add(
            sample.copyWith(r2SyncStatus: 'synced', r2ObjectKey: objectKey),
          );
        } catch (e) {
          lastError = e.toString();
          updated.add(sample.copyWith(r2SyncStatus: 'pending'));
        }
      }
      await _writeSamplesIndex(updated);

      if (modelNeedsSync) {
        try {
          final modelBytes = Uint8List.fromList(
            utf8.encode(jsonEncode(model.toJson())),
          );
          final objectKey = await _uploadViaPresignedUrl(
            client: client,
            token: token,
            kind: 'model',
            productId: null,
            filename: 'latest.json',
            contentType: 'application/json',
            bytes: modelBytes,
          );
          uploadedModel = true;
          final syncedModel = model.copyWith(
            r2SyncStatus: 'synced',
            r2ObjectKey: objectKey,
          );
          await (await _modelFile()).writeAsString(
            jsonEncode(syncedModel.toJson()),
            flush: true,
          );
        } catch (e) {
          lastError = e.toString();
        }
      }

      final pendingAfter = updated
          .where((s) => s.r2SyncStatus != 'synced')
          .length;
      return VoiceR2SyncSummary(
        uploadedSamples: uploadedSamples,
        uploadedModel: uploadedModel,
        pendingSamples: pendingAfter,
        message: lastError == null
            ? 'Synced $uploadedSamples clip(s)${uploadedModel ? ' + trained model' : ''} to R2.'
            : 'Saved locally ($pendingAfter pending R2 sync: $lastError)',
      );
    } finally {
      if (ownsClient) client.close();
    }
  }

  Future<String> _uploadViaPresignedUrl({
    required http.Client client,
    required String token,
    required String kind,
    required String? productId,
    required String filename,
    required String contentType,
    required Uint8List bytes,
  }) async {
    final signUri = AppEnvironment.apiBaseUri.resolve(_uploadUrlPath);
    final signReply = await client
        .post(
          signUri,
          headers: {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
            ...AppEnvironment.envHeader,
          },
          body: jsonEncode({
            'kind': kind,
            'product_id': ?productId,
            'filename': filename,
            'content_type': contentType,
            'size_bytes': bytes.length,
          }),
        )
        .timeout(const Duration(seconds: 12));

    if (signReply.statusCode < 200 || signReply.statusCode >= 300) {
      throw StateError('R2 sign HTTP ${signReply.statusCode}');
    }
    final decoded = jsonDecode(signReply.body);
    if (decoded is! Map || decoded['success'] != true || decoded['data'] is! Map) {
      throw const FormatException('Invalid R2 upload-url response');
    }
    final data = Map<String, dynamic>.from(decoded['data'] as Map);
    final uploadUrl = data['upload_url']?.toString() ?? '';
    final objectKey = data['object_key']?.toString() ?? '';
    if (!uploadUrl.startsWith('https://') || objectKey.isEmpty) {
      throw const FormatException('Missing R2 presigned upload_url');
    }

    final putReply = await client
        .put(
          Uri.parse(uploadUrl),
          headers: {'Content-Type': contentType},
          body: bytes,
        )
        .timeout(const Duration(seconds: 30));
    if (putReply.statusCode < 200 || putReply.statusCode >= 300) {
      throw StateError('R2 upload HTTP ${putReply.statusCode}');
    }
    return objectKey;
  }
}
