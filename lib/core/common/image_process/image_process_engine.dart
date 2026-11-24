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

    return ProcessedEntityImage(
      entityKind: entityKind,
      entityUid: entityUid,
      originalPath: origPath,
      windowsThumbPath: winPath,
      mobileThumbPath: mobPath,
    );
  }

  /// Resolves an existing processed image from disk (if saved for this entity).
  Future<ProcessedEntityImage?> resolveExisting({
    required String entityKind,
    required String entityUid,
  }) async {
    try {
      final safeKind = entityKind.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final safeUid = entityUid.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory(p.join(docs.path, 'kallah_media', safeKind, safeUid));
      if (!await dir.exists()) return null;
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
        return null;
      }
      return ProcessedEntityImage(
        entityKind: entityKind,
        entityUid: entityUid,
        originalPath: origPath ?? winPath,
        windowsThumbPath: winPath,
        mobileThumbPath: mobPath,
      );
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
        await dir.delete(recursive: true);
      }
    } catch (_) {}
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
            q.contains('bread') || q.contains('bun') || q.contains('puff')) {
          return Icons.bakery_dining_outlined;
        }
        if (q.contains('tea') || q.contains('coffee') || q.contains('juice') ||
            q.contains('drink') || q.contains('beverage') || q.contains('soda')) {
          return Icons.local_cafe_outlined;
        }
        if (q.contains('milk') || q.contains('dairy') || q.contains('curd') ||
            q.contains('butter') || q.contains('cheese') || q.contains('ghee')) {
          return Icons.water_drop_outlined;
        }
        if (q.contains('sweet') || q.contains('laddu') || q.contains('halwa') ||
            q.contains('chocolate') || q.contains('ice cream')) {
          return Icons.icecream_outlined;
        }
        if (q.contains('snack') || q.contains('samosa') || q.contains('chips') ||
            q.contains('biscuit') || q.contains('mixture')) {
          return Icons.fastfood_outlined;
        }
        if (q.contains('rice') || q.contains('grain') || q.contains('flour') ||
            q.contains('grocery') || q.contains('masala') || q.contains('spice')) {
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
class EntityImageAvatar extends StatelessWidget {
  const EntityImageAvatar({
    super.key,
    required this.entityKind,
    this.imagePath,
    this.label,
    this.size = 42,
    this.inactive = false,
  });

  final String entityKind;
  final String? imagePath;
  final String? label;
  final double size;
  final bool inactive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final resolved = ImageProcessEngine.resolvePlatformPath(imagePath);
    if (resolved != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          File(resolved),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallback(theme),
        ),
      );
    }
    return _fallback(theme);
  }

  Widget _fallback(ThemeData theme) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: inactive
              ? theme.colorScheme.surfaceContainerHighest
              : theme.colorScheme.primaryContainer.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          ImageProcessEngine.defaultIconFor(
            entityKind: entityKind,
            label: label,
          ),
          size: size * 0.54,
          color: inactive
              ? theme.colorScheme.outline
              : theme.colorScheme.onPrimaryContainer,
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
