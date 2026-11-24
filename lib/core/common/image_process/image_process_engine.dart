import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Result of processing an uploaded/selected image through [ImageProcessEngine].
class ProcessedEntityImage {
  const ProcessedEntityImage({
    required this.entityKind,
    required this.entityUid,
    required this.originalPath,
    required this.windowsThumbPath,
    required this.mobileThumbPath,
  });

  final String entityKind;
  final String entityUid;
  final String originalPath;
  final String windowsThumbPath;
  final String mobileThumbPath;

  /// Returns the platform-appropriate thumbnail path (Windows 256px vs Mobile 160px),
  /// falling back to the original if a thumbnail file is missing.
  String get preferredThumbPath {
    if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      if (File(windowsThumbPath).existsSync()) return windowsThumbPath;
    } else {
      if (File(mobileThumbPath).existsSync()) return mobileThumbPath;
    }
    return originalPath;
  }

  Map<String, Object?> toJson() => {
    'entity_kind': entityKind,
    'entity_uid': entityUid,
    'original_path': originalPath,
    'windows_thumb_path': windowsThumbPath,
    'mobile_thumb_path': mobileThumbPath,
  };
}

/// Centralized cross-module image processing engine (`lib/core/common/image_process/`).
///
/// Handles every entity image across KALLAH POS (categories, products, customers,
/// suppliers, staff/employees, assets, expenses, branches):
/// 1. Saves the original image under `<app_docs>/kallah_media/<entityKind>/<uid>/original.<ext>`.
/// 2. Center-crops and compresses a **Windows desktop thumbnail** (`thumb_win.png`, 256×256).
/// 3. Center-crops and compresses a **Mobile thumbnail** (`thumb_mob.png`, 160×160).
/// 4. Provides smart default [IconData] & accent color fallback when no image is set.
class ImageProcessEngine {
  ImageProcessEngine({Future<Directory> Function()? documentsDirectory})
    : _documentsDirectory =
          documentsDirectory ?? getApplicationDocumentsDirectory;
  ImageProcessEngine._() : this();
  final Future<Directory> Function() _documentsDirectory;
  static final ImageProcessEngine instance = ImageProcessEngine._();

  static const int windowsThumbSize = 256;
  static const int mobileThumbSize = 160;

  /// Incremented whenever any entity image is saved, promoted, or cleared so
  /// all visible [EntityImageAvatar] widgets refresh immediately.
  final ValueNotifier<int> version = ValueNotifier<int>(0);
  final Map<String, String?> _resolvedCache = <String, String?>{};

  String _cacheKey(String entityKind, String entityUid) =>
      '${entityKind.toLowerCase()}::$entityUid';

  void _evictFile(String path) {
    try {
      FileImage(File(path)).evict();
    } catch (_) {}
  }

  void _notifyChanged(
    String entityKind,
    String entityUid, [
    String? thumbPath,
  ]) {
    _resolvedCache[_cacheKey(entityKind, entityUid)] = thumbPath;
    version.value = version.value + 1;
  }

  /// Synchronous cache lookup for already-resolved entity thumbnails.
  String? cachedPathSync(String entityKind, String entityUid) =>
      _resolvedCache[_cacheKey(entityKind, entityUid)];

  /// Whether this entity has already been resolved into the in-memory cache.
  bool hasCached(String entityKind, String entityUid) =>
      _resolvedCache.containsKey(_cacheKey(entityKind, entityUid));

  final _writes = <String, Future<void>>{};
  Future<T> _mutate<T>(
    String kind,
    String uid,
    Future<T> Function() action,
  ) async {
    final key = _cacheKey(kind, uid);
    final previous = _writes[key];
    final complete = Completer<void>();
    _writes[key] = complete.future;
    await previous;
    try {
      return await action();
    } finally {
      complete.complete();
      if (identical(_writes[key], complete.future)) _writes.remove(key);
    }
  }

  static const maxBytes = 20 * 1024 * 1024;
  static const maxPixels = 24000000;

  void _validateIdentity(String kind, String uid) {
    if (!RegExp(r'^[a-z][a-z0-9_]{0,40}$').hasMatch(kind) ||
        uid.trim().isEmpty ||
        utf8.encode(uid).length > 512) {
      throw ArgumentError('Invalid media entity identity');
    }
  }

  Future<Directory> _mediaDir(String entityKind, String entityUid) async {
    _validateIdentity(entityKind, entityUid);
    final docs = await _documentsDirectory();
    final encoded = utf8
        .encode(entityUid)
        .map((v) => v.toRadixString(16).padLeft(2, '0'))
        .join();
    // Encoding prevents sanitized UID collisions and Windows reserved names.
    return Directory(
      p.join(docs.path, 'kallah_media', entityKind, 'uid_$encoded'),
    );
  }

  Future<Directory> _legacyDir(String kind, String uid) async {
    final docs = await _documentsDirectory();
    final safeUid = uid.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return Directory(p.join(docs.path, 'kallah_media', kind, safeUid));
  }

  /// Opens the platform file picker (Windows & Android) for an image and
  /// processes it into original + Windows thumbnail + Mobile thumbnail.
  Future<ProcessedEntityImage?> pickAndProcess({
    required String entityKind,
    required String entityUid,
    Future<void> Function()? authorize,
  }) async {
    await authorize?.call();
    final file = await FilePicker.pickFile(type: FileType.image);
    if (file == null) return null;
    if ((await file.length() ?? 0) > maxBytes) {
      throw ArgumentError('Image exceeds 20 MB');
    }
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return null;
    await authorize?.call();
    final ext = p.extension(file.name).toLowerCase().replaceAll('.', '');
    return processBytes(
      entityKind: entityKind,
      entityUid: entityUid,
      bytes: bytes,
      extension: ext.isEmpty ? 'jpg' : ext,
    );
  }

  /// Saves original bytes and produces center-cropped compressed thumbnails
  /// for both Windows (256×256) and Mobile (160×160).
  Future<ProcessedEntityImage> processBytes({
    required String entityKind,
    required String entityUid,
    required Uint8List bytes,
    String extension = 'jpg',
  }) => _mutate(
    entityKind,
    entityUid,
    () => _processBytes(
      entityKind: entityKind,
      entityUid: entityUid,
      bytes: bytes,
      extension: extension,
    ),
  );

  Future<ProcessedEntityImage> _processBytes({
    required String entityKind,
    required String entityUid,
    required Uint8List bytes,
    required String extension,
  }) async {
    _validateIdentity(entityKind, entityUid);
    if (bytes.isEmpty ||
        bytes.length > maxBytes ||
        !const {
          'jpg',
          'jpeg',
          'png',
          'webp',
          'gif',
          'bmp',
        }.contains(extension.toLowerCase())) {
      throw ArgumentError('Invalid image format or size');
    }
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    ui.Image? source;
    try {
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      if (descriptor.width * descriptor.height > maxPixels) {
        throw ArgumentError('Image exceeds 24 megapixels');
      }
      final longest = max(descriptor.width, descriptor.height);
      final scale = longest > 1024 ? 1024 / longest : 1.0;
      codec = await descriptor.instantiateCodec(
        targetWidth: max(1, (descriptor.width * scale).round()),
        targetHeight: max(1, (descriptor.height * scale).round()),
      );
      source = (await codec.getNextFrame()).image;
      // Decode and validate both thumbnails before replacing the current image.
      final win = await _cropAndResize(source, windowsThumbSize);
      final mob = await _cropAndResize(source, mobileThumbSize);
      final dir = await _mediaDir(entityKind, entityUid);
      await dir.create(recursive: true);
      final generation = List.generate(
        12,
        (_) => Random.secure().nextInt(256),
      ).map((v) => v.toRadixString(16).padLeft(2, '0')).join();
      final names = [
        'original_$generation.${extension.toLowerCase()}',
        'win_$generation.png',
        'mob_$generation.png',
      ];
      final files = names.map((name) => File(p.join(dir.path, name))).toList();
      final pointer = File(p.join(dir.path, 'current.json'));
      final pending = File(p.join(dir.path, 'pending_$generation.json'));
      try {
        await files[0].writeAsBytes(bytes, flush: true);
        await files[1].writeAsBytes(win, flush: true);
        await files[2].writeAsBytes(mob, flush: true);
        await pending.writeAsString(jsonEncode(names), flush: true);
        // Replacing one small manifest publishes the complete generation.
        await pending.rename(pointer.path);
      } catch (_) {
        for (final file in [...files, pending]) {
          if (await file.exists()) await file.delete();
        }
        rethrow;
      }
      final result = ProcessedEntityImage(
        entityKind: entityKind,
        entityUid: entityUid,
        originalPath: files[0].path,
        windowsThumbPath: files[1].path,
        mobileThumbPath: files[2].path,
      );
      _notifyChanged(entityKind, entityUid, result.preferredThumbPath);
      // Reclaim only obsolete generated files after publishing all three files.
      await for (final entry in dir.list(followLinks: false)) {
        if (entry is File &&
            !names.contains(p.basename(entry.path)) &&
            RegExp(r'^(original_|win_|mob_|pending_)[0-9a-f]{24}\.')
                .hasMatch(p.basename(entry.path))) {
          try {
            _evictFile(entry.path);
            await entry.delete();
          } on FileSystemException {
            /* Retry on next replacement. */
          }
        }
      }
      return result;
    } finally {
      source?.dispose();
      codec?.dispose();
      descriptor?.dispose();
      buffer.dispose();
    }
  }

  Future<ProcessedEntityImage?> promoteDraft({
    required String entityKind,
    required String fromUid,
    required String toUid,
  }) async {
    if (fromUid == toUid) {
      return resolveExisting(entityKind: entityKind, entityUid: toUid);
    }
    final draft = await resolveExisting(
      entityKind: entityKind,
      entityUid: fromUid,
    );
    if (draft == null) return null;
    final result = await processBytes(
      entityKind: entityKind,
      entityUid: toUid,
      bytes: await File(draft.originalPath).readAsBytes(),
      extension: p.extension(draft.originalPath).substring(1),
    );
    await clear(entityKind: entityKind, entityUid: fromUid);
    return result;
  }

  Future<ProcessedEntityImage?> resolveExisting({
    required String entityKind,
    required String entityUid,
    bool forceRefresh = false,
  }) async {
    if (entityUid.trim().isEmpty) return null;
    final dir = await _mediaDir(entityKind, entityUid);
    final manifest = File(p.join(dir.path, 'current.json'));
    List<String>? paths;
    if (await manifest.exists()) {
      final bytes = await manifest.readAsBytes();
      if (bytes.length > 2048) {
        throw const FormatException('Invalid image manifest');
      }
      final names = jsonDecode(utf8.decode(bytes));
      if (names is! List ||
          names.length != 3 ||
          names.any(
            (v) =>
                v is! String ||
                !RegExp(r'^[a-zA-Z0-9_.-]+$').hasMatch(v) ||
                v == '.' ||
                v == '..',
          )) {
        throw const FormatException('Invalid image manifest');
      }
      paths = names.map((v) => p.join(dir.path, v as String)).toList();
    } else {
      final legacy = await _legacyDir(entityKind, entityUid);
      if (await legacy.exists()) {
        final originals = await legacy
            .list()
            .where(
              (v) => v is File && p.basename(v.path).startsWith('original.'),
            )
            .toList();
        if (originals.isNotEmpty) {
          paths = [
            originals.first.path,
            p.join(legacy.path, 'thumb_win.png'),
            p.join(legacy.path, 'thumb_mob.png'),
          ];
        }
      }
    }
    if (paths == null || !await File(paths[0]).exists()) {
      _resolvedCache[_cacheKey(entityKind, entityUid)] = null;
      return null;
    }
    if (forceRefresh) {
      for (final path in paths) {
        _evictFile(path);
      }
    }
    final result = ProcessedEntityImage(
      entityKind: entityKind,
      entityUid: entityUid,
      originalPath: paths[0],
      windowsThumbPath: paths[1],
      mobileThumbPath: paths[2],
    );
    _resolvedCache[_cacheKey(entityKind, entityUid)] =
        result.preferredThumbPath;
    return result;
  }

  Future<void> clear({
    required String entityKind,
    required String entityUid,
  }) => _mutate(entityKind, entityUid, () async {
    _validateIdentity(entityKind, entityUid);
    for (final dir in [
      await _mediaDir(entityKind, entityUid),
      await _legacyDir(entityKind, entityUid),
    ]) {
      if (!await dir.exists()) continue;
      // All paths derive from validated identities within app media storage.
      await dir.delete(recursive: true);
    }
    _notifyChanged(entityKind, entityUid, null);
  });

  /// Resolves the best display path for a stored path string (supports either
  /// direct path or `thumb_win.png`/`thumb_mob.png` sibling swap per platform).
  static String? resolvePlatformPath(String? rawPath) {
    if (rawPath == null || rawPath.trim().isEmpty) return null;
    final clean = rawPath.trim();
    final dir = p.dirname(clean);
    final isDesktop =
        !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);
    final preferred = p.join(
      dir,
      isDesktop ? 'thumb_win.png' : 'thumb_mob.png',
    );
    if (File(preferred).existsSync()) return preferred;
    if (File(clean).existsSync()) return clean;
    return null;
  }

  /// Pure Flutter `dart:ui` center-crop + resize (zero native plugin dependency).
  Future<Uint8List> _cropAndResize(ui.Image source, int targetSize) async {
    final side = min(source.width, source.height).toDouble();
    final src = Rect.fromLTWH(
      (source.width - side) / 2,
      (source.height - side) / 2,
      side,
      side,
    );
    final dst = Rect.fromLTWH(
      0,
      0,
      targetSize.toDouble(),
      targetSize.toDouble(),
    );
    final recorder = ui.PictureRecorder();
    Canvas(recorder, dst).drawImageRect(
      source,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.high,
    );
    final picture = recorder.endRecording();
    ui.Image? thumbnail;
    try {
      thumbnail = await picture.toImage(targetSize, targetSize);
      final data = await thumbnail.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Image encoding failed');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      thumbnail?.dispose();
      picture.dispose();
    }
  }

  /// Smart default icon resolver when no photo is attached.
  /// Matches entity type and keyword (bakery, tea, dairy, snacks, etc.).
  static IconData defaultIconFor({required String entityKind, String? label}) {
    final q = (label ?? '').trim().toLowerCase();
    switch (entityKind.toLowerCase()) {
      case 'customer':
        return Icons.person_outline;
      case 'supplier':
        return Icons.local_shipping_outlined;
      case 'employee':
      case 'staff':
        return Icons.badge_outlined;
      case 'branch':
        return Icons.storefront_outlined;
      case 'asset':
        if (q.contains('laptop') ||
            q.contains('computer') ||
            q.contains('pos')) {
          return Icons.computer_outlined;
        }
        if (q.contains('printer')) return Icons.print_outlined;
        if (q.contains('fridge') || q.contains('freezer') || q.contains('ac')) {
          return Icons.ac_unit_outlined;
        }
        if (q.contains('oven') || q.contains('mixer')) {
          return Icons.microwave_outlined;
        }
        if (q.contains('vehicle') || q.contains('van') || q.contains('bike')) {
          return Icons.delivery_dining_outlined;
        }
        return Icons.precision_manufacturing_outlined;
      case 'expense':
        if (q.contains('rent')) return Icons.home_work_outlined;
        if (q.contains('electric') || q.contains('power') || q.contains('eb')) {
          return Icons.bolt_outlined;
        }
        if (q.contains('salary') || q.contains('wage')) {
          return Icons.payments_outlined;
        }
        if (q.contains('transport') || q.contains('fuel')) {
          return Icons.local_gas_station_outlined;
        }
        return Icons.receipt_long_outlined;
      default:
        // Category & Product smart icons
        if (q.contains('cake') ||
            q.contains('pastry') ||
            q.contains('bakery') ||
            q.contains('bread') ||
            q.contains('bun') ||
            q.contains('puff') ||
            q.contains('rusk') ||
            q.contains('cookie') ||
            q.contains('roll')) {
          return Icons.bakery_dining_outlined;
        }
        if (q.contains('tea') ||
            q.contains('coffee') ||
            q.contains('juice') ||
            q.contains('drink') ||
            q.contains('beverage') ||
            q.contains('soda') ||
            q.contains('chai') ||
            q.contains('lassi') ||
            q.contains('badam')) {
          return Icons.local_cafe_outlined;
        }
        if (q.contains('milk') ||
            q.contains('dairy') ||
            q.contains('curd') ||
            q.contains('butter') ||
            q.contains('cheese') ||
            q.contains('ghee') ||
            q.contains('paneer')) {
          return Icons.water_drop_outlined;
        }
        if (q.contains('sweet') ||
            q.contains('laddu') ||
            q.contains('halwa') ||
            q.contains('chocolate') ||
            q.contains('ice cream') ||
            q.contains('jam') ||
            q.contains('mysore')) {
          return Icons.icecream_outlined;
        }
        if (q.contains('snack') ||
            q.contains('samosa') ||
            q.contains('chips') ||
            q.contains('biscuit') ||
            q.contains('mixture') ||
            q.contains('bonda') ||
            q.contains('vada') ||
            q.contains('bajji') ||
            q.contains('burger') ||
            q.contains('pizza') ||
            q.contains('sandwich')) {
          return Icons.fastfood_outlined;
        }
        if (q.contains('rice') ||
            q.contains('grain') ||
            q.contains('flour') ||
            q.contains('grocery') ||
            q.contains('masala') ||
            q.contains('spice') ||
            q.contains('dosa') ||
            q.contains('idli') ||
            q.contains('biryani')) {
          return Icons.rice_bowl_outlined;
        }
        if (q.contains('fruit') || q.contains('veg') || q.contains('fresh')) {
          return Icons.eco_outlined;
        }
        if (q.contains('medicine') ||
            q.contains('pharma') ||
            q.contains('tablet')) {
          return Icons.medication_outlined;
        }
        if (q.contains('electronic') ||
            q.contains('mobile') ||
            q.contains('cable')) {
          return Icons.devices_outlined;
        }
        if (entityKind.toLowerCase() == 'category') {
          return Icons.category_outlined;
        }
        return Icons.inventory_2_outlined;
    }
  }
}

/// Reusable entity avatar/thumbnail widget used in lists & cards across all modules.
/// Automatically resolves saved local thumbnails by [entityUid] and refreshes
/// whenever [ImageProcessEngine.instance.version] updates.
class EntityImageAvatar extends StatefulWidget {
  const EntityImageAvatar({
    super.key,
    required this.entityKind,
    this.entityUid,
    this.imagePath,
    this.label,
    this.size = 42,
    this.inactive = false,
  });

  final String entityKind;
  final String? entityUid;
  final String? imagePath;
  final String? label;
  final double size;
  final bool inactive;

  @override
  State<EntityImageAvatar> createState() => _EntityImageAvatarState();
}

class _EntityImageAvatarState extends State<EntityImageAvatar> {
  String? _resolvedUidPath;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _loadForUid();
  }

  @override
  void didUpdateWidget(covariant EntityImageAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entityUid != widget.entityUid ||
        oldWidget.entityKind != widget.entityKind ||
        oldWidget.imagePath != widget.imagePath) {
      _loadForUid();
    }
  }

  void _loadForUid() {
    final request = ++_request;
    final uid = (widget.entityUid ?? '').trim();
    if (uid.isEmpty || (widget.imagePath ?? '').trim().isNotEmpty) {
      _resolvedUidPath = null;
      return;
    }
    final engine = ImageProcessEngine.instance;
    if (engine.hasCached(widget.entityKind, uid)) {
      _resolvedUidPath = engine.cachedPathSync(widget.entityKind, uid);
      return;
    }
    engine
        .resolveExisting(entityKind: widget.entityKind, entityUid: uid)
        .then(
          (res) {
            if (!mounted || request != _request) return;
            final next = res?.preferredThumbPath;
            if (next != _resolvedUidPath) {
              setState(() => _resolvedUidPath = next);
            }
          },
          onError: (Object error) {
            if (mounted && request == _request) {
              setState(() => _resolvedUidPath = null);
            }
          },
        );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: ImageProcessEngine.instance.version,
      builder: (_, _, _) {
        final uid = (widget.entityUid ?? '').trim();
        String? raw = widget.imagePath;
        if ((raw == null || raw.trim().isEmpty) && uid.isNotEmpty) {
          final engine = ImageProcessEngine.instance;
          raw = engine.hasCached(widget.entityKind, uid)
              ? engine.cachedPathSync(widget.entityKind, uid)
              : _resolvedUidPath;
        }
        final resolved = ImageProcessEngine.resolvePlatformPath(raw);
        if (resolved != null) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              File(resolved),
              key: ValueKey(
                '$resolved::${ImageProcessEngine.instance.version.value}',
              ),
              width: widget.size,
              height: widget.size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _fallback(theme),
            ),
          );
        }
        return _fallback(theme);
      },
    );
  }

  Widget _fallback(ThemeData theme) => Container(
    width: widget.size,
    height: widget.size,
    decoration: BoxDecoration(
      color: widget.inactive
          ? theme.colorScheme.surfaceContainerHighest
          : theme.colorScheme.primaryContainer.withValues(alpha: 0.65),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(
      ImageProcessEngine.defaultIconFor(
        entityKind: widget.entityKind,
        label: widget.label,
      ),
      size: widget.size * 0.54,
      color: widget.inactive
          ? theme.colorScheme.outline
          : theme.colorScheme.primary,
    ),
  );
}

/// Reusable form control for picking, compressing, previewing, or clearing an image.
class EntityImagePickerField extends StatefulWidget {
  const EntityImagePickerField({
    super.key,
    required this.entityKind,
    required this.entityUid,
    required this.label,
    this.initialPath,
    this.authorize,
    required this.onChanged,
  });

  final String entityKind;
  final String entityUid;
  final String label;
  final String? initialPath;
  final Future<void> Function()? authorize;
  final ValueChanged<ProcessedEntityImage?> onChanged;

  @override
  State<EntityImagePickerField> createState() => _EntityImagePickerFieldState();
}

class _EntityImagePickerFieldState extends State<EntityImagePickerField> {
  String? _currentPath;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _currentPath = widget.initialPath;
    if (_currentPath == null && widget.entityUid.trim().isNotEmpty) {
      ImageProcessEngine.instance
          .resolveExisting(
            entityKind: widget.entityKind,
            entityUid: widget.entityUid,
          )
          .then(
            (existing) {
              if (!mounted || existing == null) return;
              if (existing.entityUid == widget.entityUid) {
                setState(() => _currentPath = existing.preferredThumbPath);
              }
            },
            onError: (Object error) {
              if (mounted) setState(() => _currentPath = null);
            },
          );
    }
  }

  Future<void> _pick() async {
    setState(() => _busy = true);
    try {
      await widget.authorize?.call();
      final result = await ImageProcessEngine.instance.pickAndProcess(
        entityKind: widget.entityKind,
        entityUid: widget.entityUid,
        authorize: widget.authorize,
      );
      if (!mounted) return;
      if (result != null) {
        setState(() => _currentPath = result.preferredThumbPath);
        widget.onChanged(result);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Image could not be saved: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clear() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.authorize?.call();
      await ImageProcessEngine.instance.clear(
        entityKind: widget.entityKind,
        entityUid: widget.entityUid,
      );
      if (!mounted) return;
      setState(() => _currentPath = null);
      widget.onChanged(null);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Image could not be removed: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      EntityImageAvatar(
        entityKind: widget.entityKind,
        imagePath: _currentPath,
        label: widget.label,
        size: 52,
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _currentPath == null
                  ? 'Default icon (auto-matched)'
                  : 'Image ready (Win + Mobile thumbs)',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _busy ? null : _pick,
                  icon: const Icon(Icons.photo_library_outlined, size: 16),
                  label: Text(_busy ? 'Processing...' : 'Upload Image'),
                ),
                if (_currentPath != null)
                  TextButton(
                    onPressed: _busy ? null : _clear,
                    child: const Text('Remove'),
                  ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}
