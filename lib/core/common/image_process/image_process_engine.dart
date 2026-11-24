import 'dart:io';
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
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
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
  ImageProcessEngine._();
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

  void _notifyChanged(String entityKind, String entityUid, [String? thumbPath]) {
    _resolvedCache[_cacheKey(entityKind, entityUid)] = thumbPath;
    version.value = version.value + 1;
  }

  /// Synchronous cache lookup for already-resolved entity thumbnails.
  String? cachedPathSync(String entityKind, String entityUid) =>
      _resolvedCache[_cacheKey(entityKind, entityUid)];

  /// Whether this entity has already been resolved into the in-memory cache.
  bool hasCached(String entityKind, String entityUid) =>
      _resolvedCache.containsKey(_cacheKey(entityKind, entityUid));

  /// Root directory for all processed KALLAH media.
  Future<Directory> _mediaDir(String entityKind, String entityUid) async {
    final safeKind = entityKind.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final safeUid = entityUid.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'kallah_media', safeKind, safeUid));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Opens the platform file picker (Windows & Android) for an image and
  /// processes it into original + Windows thumbnail + Mobile thumbnail.
  Future<ProcessedEntityImage?> pickAndProcess({
    required String entityKind,
    required String entityUid,
  }) async {
    final file = await FilePicker.pickFile(type: FileType.image);
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return null;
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
  }) async {
    final dir = await _mediaDir(entityKind, entityUid);
    final origPath = p.join(dir.path, 'original.$extension');
    final winPath = p.join(dir.path, 'thumb_win.png');
    final mobPath = p.join(dir.path, 'thumb_mob.png');

    await File(origPath).writeAsBytes(bytes, flush: true);

    final winBytes = await _cropAndResize(bytes, windowsThumbSize);
    final mobBytes = await _cropAndResize(bytes, mobileThumbSize);

    await File(winPath).writeAsBytes(winBytes ?? bytes, flush: true);
    await File(mobPath).writeAsBytes(mobBytes ?? bytes, flush: true);

    _evictFile(origPath);
    _evictFile(winPath);
    _evictFile(mobPath);

    final processed = ProcessedEntityImage(
      entityKind: entityKind,
      entityUid: entityUid,
      originalPath: origPath,
      windowsThumbPath: winPath,
      mobileThumbPath: mobPath,
    );
    _notifyChanged(entityKind, entityUid, processed.preferredThumbPath);
    return processed;
  }

  /// Moves a draft entity image folder (`fromUid`) to its persisted DB UID (`toUid`).
  Future<ProcessedEntityImage?> promoteDraft({
    required String entityKind,
    required String fromUid,
    required String toUid,
  }) async {
    if (fromUid == toUid || fromUid.trim().isEmpty || toUid.trim().isEmpty) {
      return resolveExisting(entityKind: entityKind, entityUid: toUid);
    }
    try {
      final src = await _mediaDir(entityKind, fromUid);
      final files = src.listSync().whereType<File>().toList();
      if (files.isEmpty) return null;
      final dst = await _mediaDir(entityKind, toUid);
      for (final f in files) {
        final target = p.join(dst.path, p.basename(f.path));
        await f.copy(target);
        _evictFile(target);
      }
      await src.delete(recursive: true);
      _resolvedCache.remove(_cacheKey(entityKind, fromUid));
      final resolved = await resolveExisting(
        entityKind: entityKind,
        entityUid: toUid,
        forceRefresh: true,
      );
      _notifyChanged(entityKind, toUid, resolved?.preferredThumbPath);
      return resolved;
    } catch (_) {
      return null;
    }
  }

  /// Resolves an existing processed image from disk (if saved for this entity).
  Future<ProcessedEntityImage?> resolveExisting({
    required String entityKind,
    required String entityUid,
    bool forceRefresh = false,
  }) async {
    if (entityUid.trim().isEmpty) return null;
    try {
      final safeKind = entityKind.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final safeUid = entityUid.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory(p.join(docs.path, 'kallah_media', safeKind, safeUid));
      if (!await dir.exists()) {
        _resolvedCache[_cacheKey(entityKind, entityUid)] = null;
        return null;
      }
      final winPath = p.join(dir.path, 'thumb_win.png');
      final mobPath = p.join(dir.path, 'thumb_mob.png');
      String? origPath;
      for (final entity in dir.listSync()) {
        if (entity is File && p.basename(entity.path).startsWith('original.')) {
          origPath = entity.path;
          break;
        }
      }
      if (origPath == null && !File(winPath).existsSync() && !File(mobPath).existsSync()) {
        _resolvedCache[_cacheKey(entityKind, entityUid)] = null;
        return null;
      }
      if (forceRefresh) {
        if (origPath != null) _evictFile(origPath);
        _evictFile(winPath);
        _evictFile(mobPath);
      }
      final processed = ProcessedEntityImage(
        entityKind: entityKind,
        entityUid: entityUid,
        originalPath: origPath ?? winPath,
        windowsThumbPath: winPath,
        mobileThumbPath: mobPath,
      );
      _resolvedCache[_cacheKey(entityKind, entityUid)] = processed.preferredThumbPath;
      return processed;
    } catch (_) {
      return null;
    }
  }

  /// Removes stored original & thumbnails for an entity.
  Future<void> clear({
    required String entityKind,
    required String entityUid,
  }) async {
    try {
      final dir = await _mediaDir(entityKind, entityUid);
      if (await dir.exists()) {
        for (final entity in dir.listSync()) {
          if (entity is File) _evictFile(entity.path);
        }
        await dir.delete(recursive: true);
      }
    } catch (_) {}
    _notifyChanged(entityKind, entityUid, null);
  }

  /// Resolves the best display path for a stored path string (supports either
  /// direct path or `thumb_win.png`/`thumb_mob.png` sibling swap per platform).
  static String? resolvePlatformPath(String? rawPath) {
    if (rawPath == null || rawPath.trim().isEmpty) return null;
    final clean = rawPath.trim();
    final dir = p.dirname(clean);
    final isDesktop =
        !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);
    final preferred = p.join(dir, isDesktop ? 'thumb_win.png' : 'thumb_mob.png');
    if (File(preferred).existsSync()) return preferred;
    if (File(clean).existsSync()) return clean;
    return null;
  }

  /// Pure Flutter `dart:ui` center-crop + resize (zero native plugin dependency).
  Future<Uint8List?> _cropAndResize(Uint8List sourceBytes, int targetSize) async {
    try {
      final codec = await ui.instantiateImageCodec(sourceBytes);
      final frame = await codec.getNextFrame();
      final src = frame.image;
      final w = src.width.toDouble();
      final h = src.height.toDouble();
      final side = w < h ? w : h;
      final srcRect = Rect.fromLTWH((w - side) / 2, (h - side) / 2, side, side);
      final dstRect = Rect.fromLTWH(
        0,
        0,
        targetSize.toDouble(),
        targetSize.toDouble(),
      );
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, dstRect);
      canvas.drawImageRect(
        src,
        srcRect,
        dstRect,
        Paint()..filterQuality = FilterQuality.medium,
      );
      final picture = recorder.endRecording();
      final outImg = await picture.toImage(targetSize, targetSize);
      final byteData = await outImg.toByteData(format: ui.ImageByteFormat.png);
      src.dispose();
      outImg.dispose();
      return byteData?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  /// Smart default icon resolver when no photo is attached.
  /// Matches entity type and keyword (bakery, tea, dairy, snacks, etc.).
  static IconData defaultIconFor({
    required String entityKind,
    String? label,
  }) {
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
        if (q.contains('laptop') || q.contains('computer') || q.contains('pos')) {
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
        if (q.contains('cake') || q.contains('pastry') || q.contains('bakery') ||
            q.contains('bread') || q.contains('bun') || q.contains('puff') ||
            q.contains('rusk') || q.contains('cookie') || q.contains('roll')) {
          return Icons.bakery_dining_outlined;
        }
        if (q.contains('tea') || q.contains('coffee') || q.contains('juice') ||
            q.contains('drink') || q.contains('beverage') || q.contains('soda') ||
            q.contains('chai') || q.contains('lassi') || q.contains('badam')) {
          return Icons.local_cafe_outlined;
        }
        if (q.contains('milk') || q.contains('dairy') || q.contains('curd') ||
            q.contains('butter') || q.contains('cheese') || q.contains('ghee') ||
            q.contains('paneer')) {
          return Icons.water_drop_outlined;
        }
        if (q.contains('sweet') || q.contains('laddu') || q.contains('halwa') ||
            q.contains('chocolate') || q.contains('ice cream') || q.contains('jam') ||
            q.contains('mysore')) {
          return Icons.icecream_outlined;
        }
        if (q.contains('snack') || q.contains('samosa') || q.contains('chips') ||
            q.contains('biscuit') || q.contains('mixture') || q.contains('bonda') ||
            q.contains('vada') || q.contains('bajji') || q.contains('burger') ||
            q.contains('pizza') || q.contains('sandwich')) {
          return Icons.fastfood_outlined;
        }
        if (q.contains('rice') || q.contains('grain') || q.contains('flour') ||
            q.contains('grocery') || q.contains('masala') || q.contains('spice') ||
            q.contains('dosa') || q.contains('idli') || q.contains('biryani')) {
          return Icons.rice_bowl_outlined;
        }
        if (q.contains('fruit') || q.contains('veg') || q.contains('fresh')) {
          return Icons.eco_outlined;
        }
        if (q.contains('medicine') || q.contains('pharma') || q.contains('tablet')) {
          return Icons.medication_outlined;
        }
        if (q.contains('electronic') || q.contains('mobile') || q.contains('cable')) {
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
        .then((res) {
      if (!mounted) return;
      final next = res?.preferredThumbPath;
      if (next != _resolvedUidPath) {
        setState(() => _resolvedUidPath = next);
      }
    });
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
              key: ValueKey('$resolved::${ImageProcessEngine.instance.version.value}'),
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
    required this.onChanged,
  });

  final String entityKind;
  final String entityUid;
  final String label;
  final String? initialPath;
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
          .then((existing) {
        if (!mounted || existing == null) return;
        setState(() => _currentPath = existing.preferredThumbPath);
      });
    }
  }

  Future<void> _pick() async {
    setState(() => _busy = true);
    try {
      final result = await ImageProcessEngine.instance.pickAndProcess(
        entityKind: widget.entityKind,
        entityUid: widget.entityUid,
      );
      if (!mounted) return;
      if (result != null) {
        setState(() => _currentPath = result.preferredThumbPath);
        widget.onChanged(result);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clear() async {
    await ImageProcessEngine.instance.clear(
      entityKind: widget.entityKind,
      entityUid: widget.entityUid,
    );
    if (!mounted) return;
    setState(() => _currentPath = null);
    widget.onChanged(null);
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
