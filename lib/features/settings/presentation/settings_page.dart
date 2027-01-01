import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _lockEnabled = false;
  bool _bioAvailable = false;
  bool _bioEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadSecurityState();
  }

  Future<void> _loadSecurityState() async {
    final sec = ref.read(securityServiceProvider);
    final lockOn = await sec.isLockEnabled();
    final canBio = await sec.canUseBiometrics();
    final bioOn = await sec.isBiometricEnabled();
    if (!mounted) return;
    setState(() {
      _lockEnabled = lockOn;
      _bioAvailable = canBio;
      _bioEnabled = bioOn;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final themePref = ref.watch(themePreferenceProvider);
    final reporting = ref.watch(reportingCurrencyProvider);
    final snap = ref.watch(financialSnapshotProvider).value;

    return ListView(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 24),
      children: [
        // Brand Identity Header using 100% transparent official logo (ZERO background!)
        CompactPanel(
          useSelectedGradient: true,
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const SmartMoneyLogo(size: 54),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Smart Money',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: tokens.textPrimary,
                      ),
                    ),
                    Text(
                      'Take control of your money, secure your future.',
                      style: TextStyle(
                        fontSize: 11,
                        color: tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'v1.0.0+1 • Clean Architecture • Local-first',
                      style: TextStyle(
                        fontSize: 9.5,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Global Theme Engine (10 families x Light/Dark = 20 appearances)
        const CompactSectionHeader(
          title: 'Appearance (10 Families × Light / Dark)',
          subtitle: 'Every dark theme retains its family hue',
        ),
        CompactPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Display mode',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode, size: 15),
                        label: Text('Light'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode, size: 15),
                        label: Text('Dark'),
                      ),
                    ],
                    selected: {
                      themePref.themeMode == ThemeMode.dark
                          ? ThemeMode.dark
                          : ThemeMode.light,
                    },
                    onSelectionChanged: (s) => ref
                        .read(themePreferenceProvider.notifier)
                        .setMode(s.first),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 3.1,
                ),
                itemCount: SmartMoneyThemeFamily.values.length,
                itemBuilder: (ctx, i) {
                  final fam = SmartMoneyThemeFamily.values[i];
                  final famTokens = SmartMoneyThemeEngine.tokensFor(
                    fam,
                    themePref.themeMode == ThemeMode.dark
                        ? Brightness.dark
                        : Brightness.light,
                  );
                  final selected = fam == themePref.family;
                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => ref
                        .read(themePreferenceProvider.notifier)
                        .setFamily(fam),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        gradient: famTokens.chromeGradient,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected ? Colors.white : Colors.transparent,
                          width: selected ? 2.2 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          if (selected)
                            const Padding(
                              padding: EdgeInsets.only(right: 4),
                              child: Icon(
                                Icons.check_circle,
                                size: 15,
                                color: Colors.white,
                              ),
                            ),
                          Expanded(
                            child: Text(
                              fam.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),

        // Preferences
        const CompactSectionHeader(title: 'Preferences'),
        CompactPanel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ListTile(
                dense: true,
                leading: const Icon(Icons.currency_exchange, size: 20),
                title: const Text(
                  'Default Reporting Currency',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CurrencyBadge(code: reporting),
                    const Icon(Icons.chevron_right, size: 18),
                  ],
                ),
                onTap: () async {
                  if (snap == null) return;
                  await showModalBottomSheet<void>(
                    context: context,
                    builder: (ctx) => SafeArea(
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final c in snap.currencies)
                            ListTile(
                              dense: true,
                              leading: CurrencyBadge(code: c.code),
                              title: Text(c.name),
                              onTap: () async {
                                await ref
                                    .read(reportingCurrencyProvider.notifier)
                                    .setCurrency(c.code);
                                if (ctx.mounted) Navigator.pop(ctx);
                              },
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const Divider(),
              ListTile(
                dense: true,
                leading: const Icon(Icons.date_range_outlined, size: 20),
                title: const Text(
                  'Date Format',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      ref.watch(dateFormatProvider),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: tokens.textSecondary,
                      ),
                    ),
                    const Icon(Icons.chevron_right, size: 18),
                  ],
                ),
                onTap: () async {
                  await showModalBottomSheet<void>(
                    context: context,
                    builder: (ctx) => SafeArea(
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final pat
                              in DateFormatNotifier.supportedPatterns)
                            ListTile(
                              dense: true,
                              title: Text(pat),
                              trailing: ref.read(dateFormatProvider) == pat
                                  ? const Icon(Icons.check, size: 18)
                                  : null,
                              onTap: () async {
                                await ref
                                    .read(dateFormatProvider.notifier)
                                    .setPattern(pat);
                                if (ctx.mounted) Navigator.pop(ctx);
                              },
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const Divider(),
              ListTile(
                dense: true,
                leading: const Icon(Icons.person_outline, size: 20),
                title: const Text(
                  'Primary Profile ("You")',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  snap?.people.where((p) => p.isSelf).firstOrNull?.name ??
                      'Not set — tap People to choose yourself',
                  style: TextStyle(fontSize: 10.5, color: tokens.textSecondary),
                ),
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => context.push('/people'),
              ),
              const Divider(),
              ListTile(
                dense: true,
                leading: const Icon(Icons.public_outlined, size: 20),
                title: const Text(
                  'Device Region & Timezone',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${DateTime.now().timeZoneName} (UTC${DateTime.now().timeZoneOffset.isNegative ? '' : '+'}${DateTime.now().timeZoneOffset.inHours}:${(DateTime.now().timeZoneOffset.inMinutes.abs() % 60).toString().padLeft(2, '0')})',
                  style: TextStyle(fontSize: 10.5, color: tokens.textSecondary),
                ),
              ),
              const Divider(),
              ListTile(
                dense: true,
                leading: const Icon(Icons.privacy_tip_outlined, size: 20),
                title: const Text(
                  'Privacy & About Smart Money',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Row(
                      children: [
                        SmartMoneyLogo(size: 32),
                        SizedBox(width: 8),
                        Text(
                          'Smart Money',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    content: const SingleChildScrollView(
                      child: Text(
                        'Version 1.0.0+1\n'
                        'Take control of your money, secure your future.\n\n'
                        'Local-first Privacy Guarantee:\n'
                        '• All financial records live strictly on your device in SQLite.\n'
                        '• No cloud account server, no ads, no third-party tracking.\n'
                        '• HTTPS calls fetch currency rates only using 3-letter ISO codes.\n'
                        '• Exported backups use AES-256-GCM authenticated encryption.\n'
                        '• Android auto-backup is disabled for financial safety.',
                        style: TextStyle(fontSize: 12.5, height: 1.4),
                      ),
                    ),
                    actions: [
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Management & Secondary Destinations
        const CompactSectionHeader(title: 'Manage Data & Reports'),
        CompactPanel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _LinkTile(
                Icons.people_outline,
                'People',
                'Saved individuals for ownership & sharing',
                () => context.push('/people'),
              ),
              const Divider(),
              _LinkTile(
                Icons.home_work_outlined,
                'Households & Groups',
                'Shared living groups & membership history',
                () => context.push('/households'),
              ),
              const Divider(),
              _LinkTile(
                Icons.label_outline_rounded,
                'Categories',
                'Income, expense, investment & loan labels',
                () => context.push('/categories'),
              ),
              const Divider(),
              _LinkTile(
                Icons.picture_as_pdf_outlined,
                'Reports & PDF Statements',
                '11 verified financial reports',
                () => context.push('/reports'),
              ),
              const Divider(),
              _LinkTile(
                Icons.verified_outlined,
                'Financial Audit',
                '12 read-only integrity checks',
                () => context.push('/audit'),
              ),
              const Divider(),
              _LinkTile(
                Icons.currency_exchange,
                'Currency Rates Matrix',
                'Live, cached & stale FX provenance',
                () => context.push('/converter'),
              ),
            ],
          ),
        ),

        // Security, Backup & Diagnostics
        const CompactSectionHeader(title: 'Security, Backup & Health'),
        CompactPanel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              SwitchListTile(
                dense: true,
                secondary: const Icon(Icons.lock_outline, size: 20),
                title: const Text(
                  'PIN App Lock',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Protect financial data with Android Keystore-backed PIN',
                  style: TextStyle(fontSize: 10.5),
                ),
                value: _lockEnabled,
                onChanged: (val) async {
                  if (val) {
                    await _setupPinDialog(context);
                  } else {
                    final ok = await showConfirmDialog(
                      context,
                      title: 'Disable App Lock?',
                      message: 'Anyone using this device will be able to open Smart Money directly.',
                      confirmLabel: 'Disable',
                    );
                    if (ok) {
                      await ref.read(securityServiceProvider).disableLock();
                      await _loadSecurityState();
                    }
                  }
                },
              ),
              if (_lockEnabled && _bioAvailable) ...[
                const Divider(),
                SwitchListTile(
                  dense: true,
                  secondary: const Icon(Icons.fingerprint, size: 20),
                  title: const Text(
                    'Biometric Unlock',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  value: _bioEnabled,
                  onChanged: (v) async {
                    await ref
                        .read(securityServiceProvider)
                        .setBiometricEnabled(v);
                    await _loadSecurityState();
                  },
                ),
              ],
              const Divider(),
              _LinkTile(
                Icons.backup_outlined,
                'Encrypted Backup & Restore',
                'AES-256-GCM + SHA-256 verification',
                () => context.push('/backup'),
              ),
              const Divider(),
              _LinkTile(
                Icons.monitor_heart_outlined,
                'Diagnostics & App Health',
                'Current health & redacted incident log',
                () => context.push('/diagnostics'),
              ),
            ],
          ),
        ),

        const CompactSectionHeader(title: 'Data Management'),
        CompactPanel(
          padding: EdgeInsets.zero,
          child: ListTile(
            dense: true,
            leading: Icon(
              Icons.delete_forever_outlined,
              color: tokens.danger,
              size: 20,
            ),
            title: Text(
              'Erase All Local Records',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: tokens.danger,
              ),
            ),
            subtitle: const Text(
              'Keeps ISO currencies and standard categories only',
              style: TextStyle(fontSize: 10.5),
            ),
            onTap: () async {
              final ok = await showConfirmDialog(
                context,
                title: 'Erase ALL Financial Records?',
                message: 'This permanently deletes all accounts, transactions, people, shared expenses, loans and investments on this device. Export an encrypted backup first!',
                confirmLabel: 'Erase Everything',
                isDestructive: true,
              );
              if (ok) {
                await ref.read(smartMoneyRepositoryProvider).eraseAllUserData();
                await ref.read(financialSnapshotProvider.notifier).refresh();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('All local records erased.')),
                  );
                }
              }
            },
          ),
        ),
      ],
    );
  }

  Future<void> _setupPinDialog(BuildContext context) async {
    final pinCtrl = TextEditingController();
    String? error;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text(
            'Set App Lock PIN',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          content: TextField(
            controller: pinCtrl,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: 8,
            decoration: InputDecoration(
              labelText: '4–8 digit PIN',
              errorText: error,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final res = await ref
                    .read(securityServiceProvider)
                    .setPin(pinCtrl.text.trim());
                if (!ctx.mounted) return;
                res.fold(
                  onSuccess: (_) async {
                    await _loadSecurityState();
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  onFailure: (f) => setModalState(() => error = f.message),
                );
              },
              child: const Text('Enable'),
            ),
          ],
        ),
      ),
    );
    pinCtrl.dispose();
  }
}

class _LinkTile extends StatelessWidget {
  const _LinkTile(this.icon, this.title, this.subtitle, this.onTap);
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      leading: Icon(icon, size: 20),
      title: Text(
        title,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 10.5)),
      trailing: const Icon(Icons.chevron_right, size: 18),
      onTap: onTap,
    );
  }
}
