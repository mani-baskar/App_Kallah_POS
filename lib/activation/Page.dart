import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_ffi/sqflite_ffi.dart' show sqfliteDatabaseFactoryFfi;

import '../Secret Page/secret_page.dart';
import '../Secret Page/secret_db_service.dart';
import '../core/database/app_database.dart';
import '../core/database/database_tables.dart';
import 'activation_service.dart';
import 'secure_device_store.dart';

class ActivationPage extends StatefulWidget {
  const ActivationPage({
    super.key,
    required this.service,
    required this.onActivated,
    this.initialError,
  });

  final ActivationService service;
  final Future<void> Function(ActivationSession session) onActivated;
  final String? initialError;

  @override
  State<ActivationPage> createState() => _ActivationPageState();
}

class _ActivationPageState extends State<ActivationPage> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _licenseKey = TextEditingController();
  final _deviceKey = TextEditingController();

  bool _loading = false;
  bool _showPassword = false;
  bool _requestingSecretRecovery = false;
  bool _recoveryConsoleActive = false;
  int _secretTapCount = 0;
  Timer? _secretTapResetTimer;
  AppDatabase? _recoveryDatabase;
  String? _error;

  @override
  void initState() {
    super.initState();
    _error = widget.initialError;
  }

  @override
  void dispose() {
    _secretTapResetTimer?.cancel();
    _closeRecoveryDatabase();
    _username.dispose();
    _password.dispose();
    _licenseKey.dispose();
    _deviceKey.dispose();
    super.dispose();
  }

  void _recordSecretTap() {
    if (_loading || _requestingSecretRecovery) return;
    _secretTapCount++;
    _secretTapResetTimer?.cancel();
    _secretTapResetTimer = Timer(const Duration(seconds: 4), () {
      _secretTapCount = 0;
    });
    if (_secretTapCount < 10) return;
    _secretTapCount = 0;
    _secretTapResetTimer?.cancel();
    unawaited(_requestSecretRecovery());
  }

  void _closeRecoveryDatabase() {
    _recoveryConsoleActive = false;
    final database = _recoveryDatabase;
    _recoveryDatabase = null;
    if (database != null) {
      unawaited(database.close());
    }
  }

  Future<void> _requestSecretRecovery() async {
    if (_requestingSecretRecovery || _loading) return;
    setState(() {
      _requestingSecretRecovery = true;
      _error = null;
    });

    try {
      // Read the protected activation record even when the license expired.
      // Never generate or overwrite the existing per-device SQLCipher key.
      final saved = await SecureDeviceStore().readActivation();
      if (saved == null || saved.databaseKey.trim().isEmpty) {
        throw StateError(
          'இந்த device-ல் ஏற்கனவே சேமிக்கப்பட்ட activation / database key இல்லை. '
          'Existing local data-வை பாதுகாப்பாக திறக்க முடியாது.',
        );
      }

      final support = await getApplicationSupportDirectory();
      final dbPath = path.join(
        support.path,
        DatabaseTables.suggestedFileName,
      );
      if (!await File(dbPath).exists()) {
        throw StateError(
          'இந்த device-ல் existing SQLite database file கிடைக்கவில்லை. '
          'புதிய empty database உருவாக்கப்படாது.',
        );
      }

      // Recover without refreshing the inactive business login. The separate
      // API verifies the original identity and still requires Admin OTP approval.
      final challenge = await widget.service.requestSecretAccess(recovery: true);
      if (!mounted) return;

      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => SecretAccessPage(
            challenge: challenge,
            onVerify: (code) => widget.service.verifySecretAccess(
              requestId: challenge.requestId,
              code: code,
              recovery: true,
            ),
            openVerifiedConsole: () async {
              // Strictly after server OTP confirmation: reopen the SAME
              // on-disk SQLCipher database with its protected original key.
              final latest = await SecureDeviceStore().readActivation();
              if (latest == null ||
                  latest.databaseKey != saved.databaseKey ||
                  latest.deviceUid != saved.deviceUid ||
                  !await File(dbPath).exists()) {
                throw StateError(
                  'Saved database identity மாற்றப்பட்டுள்ளது. Access denied.',
                );
              }
              final database = AppDatabase(
                databaseFactory: sqfliteDatabaseFactoryFfi,
                databasePath: dbPath,
                databaseKey: latest.databaseKey,
                deviceId: int.tryParse(latest.deviceUid ?? ''),
                branchUid: latest.branchUid,
                tenantUid: latest.tenantUid,
              );
              try {
                await database.open();
                if (!mounted || _recoveryDatabase != null) {
                  throw StateError('Recovery session no longer available.');
                }
                _recoveryDatabase = database;
                _recoveryConsoleActive = true;
                return SecretDbService(
                  database,
                  isActive: () => mounted &&
                      _recoveryConsoleActive &&
                      identical(_recoveryDatabase, database),
                );
              } catch (_) {
                await database.close();
                rethrow;
              }
            },
            onConsoleExit: _closeRecoveryDatabase,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _requestingSecretRecovery = false);
    }
  }

  Future<void> _submit() async {
    if (_loading || _requestingSecretRecovery ||
        !_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final session = await widget.service.activate(
        username: _username.text,
        password: _password.text,
        licenseKey: _licenseKey.text,
        deviceKey: _deviceKey.text,
      );
      await widget.onActivated(session);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _required(String? value) {
    if (value == null || value.trim().isEmpty) return 'Required';
    return null;
  }

  InputDecoration _decoration({
    required String label,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      suffixIcon: suffix,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Theme.of(context).dividerColor),
      ),
      filled: true,
      fillColor: Theme.of(context).colorScheme.surface,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Image.asset(
                            'assets/Kallah Logo.png',
                            height: 58,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => Icon(
                              Icons.storefront_rounded,
                              size: 54,
                              color: colors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        GestureDetector(
                          key: const ValueKey('activation-secret-access-trigger'),
                          behavior: HitTestBehavior.opaque,
                          onTap: _recordSecretTap,
                          child: Text(
                            'KALLAH POS',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: colors.primary,
                                ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        if (_requestingSecretRecovery) ...[
                          const Center(
                            child: SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Requesting Admin OTP...',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                        ],
                        Text(
                          'Activate this device to continue',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 26),
                        TextFormField(
                          key: const ValueKey('activation-username'),
                          controller: _username,
                          validator: _required,
                          autocorrect: false,
                          enableSuggestions: false,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.username],
                          decoration: _decoration(
                            label: 'Username',
                            icon: Icons.person_outline,
                          ),
                        ),
                        const SizedBox(height: 13),
                        TextFormField(
                          key: const ValueKey('activation-password'),
                          controller: _password,
                          validator: _required,
                          obscureText: !_showPassword,
                          enableSuggestions: false,
                          autocorrect: false,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.password],
                          decoration: _decoration(
                            label: 'Password',
                            icon: Icons.lock_outline,
                            suffix: IconButton(
                              tooltip: _showPassword ? 'Hide password' : 'Show password',
                              onPressed: () => setState(
                                () => _showPassword = !_showPassword,
                              ),
                              icon: Icon(
                                _showPassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 13),
                        TextFormField(
                          key: const ValueKey('activation-license-key'),
                          controller: _licenseKey,
                          validator: _required,
                          autocorrect: false,
                          enableSuggestions: false,
                          textInputAction: TextInputAction.next,
                          decoration: _decoration(
                            label: 'License Key',
                            icon: Icons.vpn_key_outlined,
                          ),
                        ),
                        const SizedBox(height: 13),
                        TextFormField(
                          key: const ValueKey('activation-device-key'),
                          controller: _deviceKey,
                          validator: _required,
                          autocorrect: false,
                          enableSuggestions: false,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _submit(),
                          decoration: _decoration(
                            label: 'Device Key',
                            icon: Icons.phonelink_lock_outlined,
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            key: const ValueKey('activation-error'),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colors.errorContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  color: colors.onErrorContainer,
                                  size: 20,
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    _error!,
                                    style: TextStyle(
                                      color: colors.onErrorContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 22),
                        SizedBox(
                          height: 52,
                          child: FilledButton.icon(
                            key: const ValueKey('activation-submit'),
                            onPressed: _loading || _requestingSecretRecovery
                                ? null
                                : _submit,
                            icon: _loading
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.verified_user_outlined),
                            label: Text(
                              _loading ? 'Activating...' : 'Activate KALLAH',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Your activation keys and encrypted local data stay on this device.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
