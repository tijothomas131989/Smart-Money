import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design_system/components/compact_components.dart';
import '../../core/design_system/theme/smart_money_theme.dart';
import '../providers.dart';

/// Optional biometric / PIN gate protecting financial records when enabled.
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate> {
  bool _checked = false;
  bool _locked = false;
  bool _bioAvailable = false;
  bool _bioEnabled = false;
  final _pinCtrl = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _checkLock();
  }

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkLock() async {
    final sec = ref.read(securityServiceProvider);
    final enabled = await sec.isLockEnabled();
    final bioOn = await sec.isBiometricEnabled();
    final canBio = await sec.canUseBiometrics();
    if (!mounted) return;
    setState(() {
      _checked = true;
      _locked = enabled;
      _bioEnabled = bioOn;
      _bioAvailable = canBio;
    });
    if (enabled && bioOn && canBio) {
      await _tryBiometric();
    }
  }

  Future<void> _tryBiometric() async {
    final ok = await ref.read(securityServiceProvider).authenticateBiometric();
    if (ok && mounted) {
      setState(() {
        _locked = false;
        _error = null;
      });
    }
  }

  Future<void> _verifyPin() async {
    final ok = await ref
        .read(securityServiceProvider)
        .verifyPin(_pinCtrl.text.trim());
    if (!mounted) return;
    if (ok) {
      setState(() {
        _locked = false;
        _error = null;
      });
    } else {
      setState(() => _error = 'Incorrect PIN. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_checked || !_locked) return widget.child;
    final tokens = SmartMoneyTokens.of(context);
    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: CompactPanel(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SmartMoneyLogo(size: 72),
                    const SizedBox(height: 10),
                    Text(
                      'Smart Money Locked',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Verify your identity to access your finances.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _pinCtrl,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: 8,
                      decoration: InputDecoration(
                        labelText: 'Enter PIN',
                        counterText: '',
                        errorText: _error,
                      ),
                      onSubmitted: (_) => _verifyPin(),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _verifyPin,
                        child: const Text('Unlock'),
                      ),
                    ),
                    if (_bioEnabled && _bioAvailable) ...[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _tryBiometric,
                        icon: const Icon(Icons.fingerprint, size: 20),
                        label: const Text('Use biometrics'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
