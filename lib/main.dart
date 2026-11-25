import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'core/config/app_environment.dart';

// மொபைலில் system bars மறைந்து full-screen KALLAH UI திறக்கும்.
// Windows-ல் Flutter window இயல்பாகவே திறக்கும்; native fullscreen தனியாக தேவை.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppEnvironment.load();
  if (!kIsWeb && Platform.isAndroid) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
  runApp(const KallahApp());
}
