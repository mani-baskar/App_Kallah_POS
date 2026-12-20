import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_ffi/sqflite_ffi.dart' show sqfliteDatabaseFactoryFfi;
import 'activation/activation_service.dart';
import 'activation/secure_device_store.dart';
import 'core/database/app_database.dart';
import 'core/database/database_tables.dart';
import 'core/common/app_data_provider.dart';
import 'core/common/controlling/controlling_engine.dart';
import 'core/common/device_data_access/device_data_request_engine.dart';
import 'core/common/sync/business_transaction/business_transaction_engine.dart';
import 'core/common/sync/infrastructure/infrastructure_engine.dart';
import 'core/common/sync/sync_policy.dart';
import 'app.dart';
import 'core/config/app_environment.dart';

// மொபைலில் system bars மறைந்து full-screen KALLAH UI திறக்கும்.
// Windows-ல் Flutter window இயல்பாகவே திறக்கும்; native fullscreen தனியாக தேவை.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && Platform.isWindows) {
    try {
      await preserveZeroedPreferences(await getApplicationSupportDirectory());
    } on FileSystemException {
      debugPrint('Windows preferences could not be checked.');
    }
  }
  await _initializeEnvironment();
  if (!kIsWeb && Platform.isAndroid) {
    // Do not race a cold background job refreshing the same saved session.
    await const MethodChannel('kallah/pending_sync').invokeMethod<void>('attachForeground');
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
  runApp(const KallahApp());
}

// A power interruption can leave the Windows preferences file filled with NULs.
// Preserve the original before the plugin reads it. Never reset partial JSON.
Future<void> preserveZeroedPreferences(Directory support) async {
  final file = File(path.join(support.path, 'shared_preferences.json'));
  if (await FileSystemEntity.type(file.path, followLinks: false) !=
      FileSystemEntityType.file) {
    return;
  }
  final bytes = await file.readAsBytes();
  if (bytes.isEmpty || bytes.any((byte) => byte != 0)) return;
  final backup = '${file.path}.zeroed-${DateTime.now().microsecondsSinceEpoch}.bak';
  if (!await File(backup).exists()) await file.rename(backup);
}

Future<void> _initializeEnvironment() async {
  if (AppEnvironment.localDevEnabled) {
    const ca = String.fromEnvironment('KALLAH_LOCAL_DEV_CA_B64');
    if (ca.isEmpty) {
      throw StateError('Local DEV requires the trusted local HTTPS CA');
    }
    SecurityContext.defaultContext.setTrustedCertificatesBytes(base64Decode(ca));
    debugPrint('KALLAH local DEV transport enabled (HTTPS)');
  }
  await AppEnvironment.load();
}

// Android JobService entrypoint; no UI, new activation or copied credentials.
@pragma('vm:entry-point')
Future<void> kallahPendingBillsMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('kallah/pending_sync_worker');
  ControllingEngine? controller;
  var stopped = false;
  Future<bool?>? running;
  Future<bool?> run(String mode) async {
    AppDatabase? database;
    BackendTransport? transport;
    final activation = ActivationService();
    final provider = AppDataProvider();
    try {
      await _initializeEnvironment();
      final stored = await activation.restoreSession();
      if (stored == null) return null;
      final installation = await SecureDeviceStore().readInstallationInstanceId();
      if (installation == null || stopped) return false;
      final root = await getApplicationSupportDirectory();
      final dbPath = path.join(root.path, DatabaseTables.suggestedFileName);
      if (!await File(dbPath).exists()) return null;
      // The foreground launch waits on the native worker gate through cleanup.
      final session = stored;
      if (stopped) return false;
      database = AppDatabase(databaseFactory: sqfliteDatabaseFactoryFfi,
        databasePath: dbPath, databaseKey: session.databaseKey,
        tenantUid: session.tenantUid, branchUid: session.branchUid,
        deviceId: int.tryParse(session.deviceUid ?? ''), userId: session.userId);
      await database.open();
      provider.bindDatabase(database);
      final verifier = SignedEnvelopeVerifier.forEnvironment(session.environment);
      if (!verifier.configured || stopped) return false;
      transport = BackendTransport(sessionProvider: activation.sessionForSync,
        refreshSession: activation.refreshSessionAfterRejection);
      final commandChannel = HttpDeviceCommandChannel.pinned(
        transport: transport,
        proof: HttpBusinessReplica.installationProof(installation),
        installation: installation,
        database: database,
        verifier: verifier,
      );
      controller = ControllingEngine(database: database, initialSession: session,
        sessionProvider: activation.sessionForSync, provider: provider,
        onState: (_, _) {}, onCatalogChanged: () async {}, onSessionRejected: () {},
        androidBackgroundJobs: false,
        infrastructureTransport: transport,
        commandChannel: commandChannel,
        replica: HttpBusinessReplica.customerPilot(transport: transport,
          installation: installation, verifier: verifier),
        writeLeases: WriteLeaseAuthority.pinned(installation: installation, verifier: verifier));
      if (stopped) return false;
      return await controller!.syncPendingInBackground(mode: mode);
    } catch (_) {
      return false;
    } finally {
      await controller?.dispose();
      transport?.close();
      await database?.close();
      activation.dispose();
    }
  }
  channel.setMethodCallHandler((call) async {
    if (call.method == 'stop') {
      stopped = true;
      controller?.cancelBackgroundSync();
      return null;
    }
    if (call.method == 'run') return running ??= run(call.arguments as String? ?? 'refresh');
    throw MissingPluginException();
  });
  await channel.invokeMethod<void>('ready');
}
