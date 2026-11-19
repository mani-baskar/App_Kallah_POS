import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../activation/activation_service.dart';

class SecretAccessPage extends StatefulWidget {
  const SecretAccessPage({
    super.key,
    required this.challenge,
    required this.onVerify,
  });

  final SecretAccessChallenge challenge;
  final Future<void> Function(String code) onVerify;

  @override
  State<SecretAccessPage> createState() => _SecretAccessPageState();
}

class _SecretAccessPageState extends State<SecretAccessPage>
    with WidgetsBindingObserver {
  final _code = TextEditingController();
  Timer? _expiryTimer;
  int _remainingSeconds = 0;
  bool _verifying = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updateExpiry();
    _expiryTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _updateExpiry(),
    );
  }

  void _updateExpiry() {
    if (!mounted) return;
    final remaining = widget.challenge.expiresAt
        .difference(DateTime.now().toUtc())
        .inSeconds
        .clamp(0, 90)
        .toInt();
    setState(() {
      _remainingSeconds = remaining;
      if (remaining == 0) _code.clear();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _code.clear();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _expiryTimer?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_verifying || _remainingSeconds <= 0) return;
    final value = _code.text;
    if (!RegExp(r'^[0-9]{4}$').hasMatch(value)) {
      setState(() => _error = '4 இலக்க OTP-ஐ உள்ளிடவும்.');
      return;
    }

    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      await widget.onVerify(value);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute<void>(
          builder: (_) => const SecretPage._verified(),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      _code.clear();
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Secret Access')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        Icons.lock_person_outlined,
                        size: 48,
                        color: colors.primary,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Admin App OTP',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Admin App-ல் காட்டப்படும் 4 இலக்க OTP-ஐ உள்ளிடவும்.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 18),
                      TextField(
                        key: const ValueKey('secret-access-code'),
                        controller: _code,
                        autofocus: true,
                        enabled: !_verifying && _remainingSeconds > 0,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        maxLength: 4,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(4),
                        ],
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 9,
                        ),
                        decoration: const InputDecoration(
                          labelText: '4-digit OTP',
                          counterText: '',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) {
                          if (_error != null) setState(() => _error = null);
                        },
                        onSubmitted: (_) => _verify(),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _remainingSeconds > 0
                            ? 'OTP expires in $_remainingSeconds seconds'
                            : 'OTP காலாவதியாகிவிட்டது. மீண்டும் request செய்யவும்.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _remainingSeconds > 0
                              ? colors.onSurfaceVariant
                              : colors.error,
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          key: const ValueKey('secret-access-error'),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: colors.error),
                        ),
                      ],
                      const SizedBox(height: 18),
                      SizedBox(
                        height: 50,
                        child: FilledButton(
                          key: const ValueKey('secret-access-verify'),
                          onPressed: _verifying || _remainingSeconds <= 0
                              ? null
                              : _verify,
                          child: _verifying
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Verify OTP'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Internet connection மற்றும் server verification கட்டாயம். '
                        'Offline access கிடையாது.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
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

class SecretPage extends StatelessWidget {
  const SecretPage._verified();

  @override
  Widget build(BuildContext context) => Scaffold(
        key: const ValueKey('secret-page'),
        appBar: AppBar(title: const Text('Secret Page')),
        body: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.verified_user_outlined, size: 48),
              SizedBox(height: 12),
              Text(
                'Secret access verified',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      );
}
