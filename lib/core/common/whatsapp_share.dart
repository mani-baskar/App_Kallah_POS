import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

/// One reusable attachment + caption share entry point.
/// WhatsApp does not expose an official free deep link that preselects both
/// a phone number and an attachment; the user must select the recipient.
class WhatsAppShare {
  WhatsAppShare._();

  static Future<void> shareAttachment({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
    required String caption,
    String? contact,
  }) async {
    if (bytes.isEmpty) {
      throw ArgumentError('Attachment cannot be empty');
    }
    if (filename.trim().isEmpty ||
        filename.contains('/') || filename.contains('\\')) {
      throw ArgumentError.value(filename, 'filename', 'Invalid filename');
    }
    if (mimeType != 'image/png' &&
        mimeType != 'image/jpeg' &&
        mimeType != 'application/pdf') {
      throw ArgumentError.value(mimeType, 'mimeType', 'Use PNG, JPEG or PDF');
    }

    // A recipient cannot be injected into a WhatsApp attachment share intent.
    // Copy the supplied phone number so it can be pasted in WhatsApp's picker.
    final provided = contact?.trim() ?? '';
    if (provided.isNotEmpty) {
      final enteredDigits = provided.replaceAll(RegExp(r'[^0-9]'), '');
      if (enteredDigits.length < 10 || enteredDigits.length > 15) {
        throw const FormatException('Contact must have 10 to 15 digits');
      }
      // Local Indian 10-digit numbers need their country code in WhatsApp.
      final digits = enteredDigits.length == 10
          ? '91$enteredDigits'
          : enteredDigits;
      await Clipboard.setData(ClipboardData(text: '+$digits'));
    }

    // share_plus owns the Android content URI/file permissions. No paid API,
    // hidden send, WhatsApp automation, or native project changes.
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: mimeType)],
        fileNameOverrides: [filename],
        text: caption,
        title: 'Share with WhatsApp',
      ),
    );
  }
}
