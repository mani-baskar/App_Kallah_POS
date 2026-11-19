import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqflite_common/sqlite_api.dart' show databaseFactory;
import 'package:sqflite_ffi/sqflite_ffi.dart' show sqfliteDatabaseFactoryFfi;

import 'app.dart';

// மொபைலில் system bars மறைந்து full-screen KALLAH UI திறக்கும்.
// Windows-ல் Flutter window இயல்பாகவே திறக்கும்; native fullscreen தனியாக தேவை.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && (Platform.isAndroid || Platform.isWindows)) {
    // Android + Windows இரண்டிலும் ஒரே bundled SQLCipher engine.
    databaseFactory = sqfliteDatabaseFactoryFfi;
  }
  if (!kIsWeb && Platform.isAndroid) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
  runApp(const KallahApp());
}
