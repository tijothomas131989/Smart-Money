import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../core/backup/auto_backup_service.dart';
import '../../../core/backup/legacy_backup_codec.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/country_catalog.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/user_profile.dart';
import 'profile_and_backup_widgets.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final Set<String> _expanded = {};
  bool _lockEnabled = false;
  bool _bioAvailable = false;
  bool _bioEnabled = false;
  bool _autoBackupEnabled = true;
  bool _backupBusy = false;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    final sec = ref.read(securityServiceProvider);
    final lockOn = await sec.isLockEnabled();
    final canBio = await sec.canUseBiometrics();
    final bioOn = await sec.isBiometricEnabled();
    final autoOn = await ref.read(autoBackupServiceProvider).isEnabled();
    if (!mounted) return;
    setState(() {
      _lockEnabled = lockOn;
      _bioAvailable = canBio;
      _bioEnabled = bioOn;
      _autoBackupEnabled = autoOn;
    });
  }

  void _toggleSection(String key) {
    setState(() {
      if (_expanded.contains(key)) {
        _expanded.remove(key);
      } else {
        _expanded.add(key);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final themePref = ref.watch(themePreferenceProvider);
    final reporting = ref.watch(reportingCurrencyProvider);
    final snap = ref.watch(financialSnapshotProvider).value;
    final profile = ref.watch(userProfileProvider);
    final isDark = themePref.themeMode == ThemeMode.dark;
    final lastBackupDate = snap?.preferences[AutoBackupService.prefLastDate];
    final lastBackupPath = snap?.preferences[AutoBackupService.prefLastPath];

    // Pressing Back first collapses any expanded Settings card(s).
    return PopScope(
      canPop: _expanded.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _expanded.isNotEmpty) {
          setState(_expanded.clear);
        }
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 24),
        children: [
          // 1. User Profile View Card (first card, Edit button top-right, expandable details)
          _buildProfileCard(context, tokens, profile),
          const SizedBox(height: 8),

          // 2. Compact Theme Section (10 families x Light/Dark = 20 appearances)
          _AccordionCard(
            icon: Icons.palette_outlined,
            title: 'Theme & Appearance',
            subtitle:
                '${themePref.family.displayName} • ${isDark ? 'Dark' : 'Light'}',
            expanded: _expanded.contains('theme'),
            onToggle: () => _toggleSection('theme'),
            trailing: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: tokens.chromeGradient,
                border: Border.all(color: tokens.border, width: 1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Mode',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    SegmentedButton<ThemeMode>(
                      style: const ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: Icon(Icons.light_mode, size: 14),
                          label: Text('Light', style: TextStyle(fontSize: 11)),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: Icon(Icons.dark_mode, size: 14),
                          label: Text('Dark', style: TextStyle(fontSize: 11)),
                        ),
                      ],
                      selected: {isDark ? ThemeMode.dark : ThemeMode.light},
                      onSelectionChanged: (s) => ref
                          .read(themePreferenceProvider.notifier)
                          .setMode(s.first),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 5,
                    crossAxisSpacing: 5,
                    childAspectRatio: 4.1,
                  ),
                  itemCount: SmartMoneyThemeFamily.values.length,
                  itemBuilder: (ctx, i) {
                    final fam = SmartMoneyThemeFamily.values[i];
                    final famTokens = SmartMoneyThemeEngine.tokensFor(
                      fam,
                      isDark ? Brightness.dark : Brightness.light,
                    );
                    final selected = fam == themePref.family;
                    return InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => ref
                          .read(themePreferenceProvider.notifier)
                          .setFamily(fam),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          gradient: famTokens.chromeGradient,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: selected ? Colors.white : Colors.transparent,
                            width: selected ? 2 : 0.8,
                          ),
                        ),
                        child: Row(
                          children: [
                            if (selected)
                              const Padding(
                                padding: EdgeInsets.only(right: 4),
                                child: Icon(
                                  Icons.check_circle,
                                  size: 13,
                                  color: Colors.white,
                                ),
                              ),
                            Expanded(
                              child: Text(
                                fam.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10.5,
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
          const SizedBox(height: 8),

          // 3. Backup & Restore (with direct file picker + daily auto-backup!)
          _AccordionCard(
            icon: Icons.backup_outlined,
            title: 'Backup & Restore',
            subtitle: lastBackupDate != null
                ? 'Daily auto-backup: $lastBackupDate'
                : 'Auto daily backup • Import .json / .smbak',
            expanded: _expanded.contains('backup'),
            onToggle: () => _toggleSection('backup'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Auto Daily Backup',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'Documents/Smart Money/Backup/',
                    style: TextStyle(fontSize: 10, color: tokens.textSecondary),
                  ),
                  value: _autoBackupEnabled,
                  onChanged: (v) async {
                    await ref.read(autoBackupServiceProvider).setEnabled(v);
                    setState(() => _autoBackupEnabled = v);
                  },
                ),
                if (lastBackupPath != null && lastBackupPath.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      'Last file: $lastBackupPath',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _backupBusy
                            ? null
                            : () async {
                                setState(() => _backupBusy = true);
                                await importBackupFromFilePicker(context, ref);
                                if (mounted) {
                                  setState(() => _backupBusy = false);
                                }
                              },
                        icon: const Icon(Icons.folder_open_rounded, size: 15),
                        label: const Text(
                          'Restore File',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _backupBusy || snap == null
                            ? null
                            : () async {
                                setState(() => _backupBusy = true);
                                final saved = await ref
                                    .read(autoBackupServiceProvider)
                                    .runBackupNow(snap, recordAsDaily: true);
                                await ref
                                    .read(financialSnapshotProvider.notifier)
                                    .refresh();
                                if (context.mounted) {
                                  setState(() => _backupBusy = false);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        saved != null
                                            ? 'Backup saved: $saved'
                                            : 'Could not write backup file.',
                                      ),
                                    ),
                                  );
                                }
                              },
                        icon: const Icon(Icons.save_alt_rounded, size: 15),
                        label: const Text(
                          'Backup Now',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextButton.icon(
                        onPressed: snap == null
                            ? null
                            : () async {
                                final jsonText =
                                    LegacyBackupCodec.exportSnapshotToJson(
                                      snap,
                                    );
                                final name =
                                    LegacyBackupCodec.buildBackupFileName(
                                      DateTime.now(),
                                    );
                                await ref
                                    .read(smartMoneyRepositoryProvider)
                                    .recordBackupEvent(
                                      BackupRecordEntity(
                                        id: const Uuid().v4(),
                                        operation: 'backup',
                                        fileName: name,
                                        schemaVersion: 1,
                                        checksumSha256: 'json-portable',
                                        encrypted: false,
                                        status: 'success',
                                        createdAt: DateTime.now().toUtc(),
                                      ),
                                    );
                                await SharePlus.instance.share(
                                  ShareParams(
                                    files: [
                                      XFile.fromData(
                                        Uint8List.fromList(
                                          utf8.encode(jsonText),
                                        ),
                                        mimeType: 'application/json',
                                        name: name,
                                      ),
                                    ],
                                    subject: 'Smart Money Backup ($name)',
                                  ),
                                );
                              },
                        icon: const Icon(Icons.share_outlined, size: 15),
                        label: const Text(
                          'Share JSON',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                    Expanded(
                      child: TextButton.icon(
                        onPressed: () => context.push('/backup'),
                        icon: const Icon(Icons.history_rounded, size: 15),
                        label: const Text(
                          'Encrypted & History',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // 4. Preferences
          _AccordionCard(
            icon: Icons.tune_rounded,
            title: 'Preferences',
            subtitle: '$reporting • ${ref.watch(dateFormatProvider)}',
            expanded: _expanded.contains('prefs'),
            onToggle: () => _toggleSection('prefs'),
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.currency_exchange, size: 19),
                  title: const Text(
                    'Default Reporting Currency',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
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
                const Divider(height: 1),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.date_range_outlined, size: 19),
                  title: const Text(
                    'Date Format',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        ref.watch(dateFormatProvider),
                        style: TextStyle(
                          fontSize: 11,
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
                const Divider(height: 1),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.public_outlined, size: 19),
                  title: const Text(
                    'Device Region & Timezone',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    () {
                      final r = snap?.preferences['user_region'];
                      final tz = snap?.preferences['user_timezone'];
                      final fallbackTz =
                          '${DateTime.now().timeZoneName} (UTC${DateTime.now().timeZoneOffset.isNegative ? '' : '+'}${DateTime.now().timeZoneOffset.inHours}:${(DateTime.now().timeZoneOffset.inMinutes.abs() % 60).toString().padLeft(2, '0')})';
                      final regionLabel = (r != null && r.isNotEmpty)
                          ? r
                          : profile.residenceInfo.name;
                      final tzLabel = (tz != null && tz.isNotEmpty)
                          ? tz
                          : fallbackTz;
                      return '$regionLabel • $tzLabel';
                    }(),
                    style: TextStyle(fontSize: 10, color: tokens.textSecondary),
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  onTap: () => _openRegionTimezoneSheet(
                    context,
                    currentRegion:
                        snap?.preferences['user_region'] ??
                        profile.residenceInfo.name,
                    currentTimezone: snap?.preferences['user_timezone'] ?? '',
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.privacy_tip_outlined, size: 19),
                  title: const Text(
                    'Privacy & About Smart Money',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  onTap: () => _showAboutDialog(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // 5. Manage Data & Reports
          _AccordionCard(
            icon: Icons.folder_copy_outlined,
            title: 'Manage Data & Reports',
            subtitle: 'People, Households, Categories, PDF & Audit',
            expanded: _expanded.contains('data'),
            onToggle: () => _toggleSection('data'),
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _LinkTile(
                  Icons.people_outline,
                  'People',
                  'Saved individuals for ownership & sharing',
                  () => context.push('/people'),
                ),
                const Divider(height: 1),
                _LinkTile(
                  Icons.home_work_outlined,
                  'Households & Groups',
                  'Shared living groups & membership history',
                  () => context.push('/households'),
                ),
                const Divider(height: 1),
                _LinkTile(
                  Icons.label_outline_rounded,
                  'Categories',
                  'Income, expense, investment & loan labels',
                  () => context.push('/categories'),
                ),
                const Divider(height: 1),
                _LinkTile(
                  Icons.picture_as_pdf_outlined,
                  'Reports & PDF Statements',
                  '11 verified financial reports',
                  () => context.push('/reports'),
                ),
                const Divider(height: 1),
                _LinkTile(
                  Icons.verified_outlined,
                  'Financial Audit',
                  '12 read-only integrity checks',
                  () => context.push('/audit'),
                ),
                const Divider(height: 1),
                _LinkTile(
                  Icons.currency_exchange,
                  'Currency Rates Matrix',
                  'Live, cached & stale FX provenance',
                  () => context.push('/converter'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // 6. Security & Diagnostics
          _AccordionCard(
            icon: Icons.shield_outlined,
            title: 'Security & App Health',
            subtitle: _lockEnabled
                ? 'PIN Lock Enabled'
                : 'Unlocked • Diagnostics',
            expanded: _expanded.contains('security'),
            onToggle: () => _toggleSection('security'),
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  dense: true,
                  secondary: const Icon(Icons.lock_outline, size: 19),
                  title: const Text(
                    'PIN App Lock',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text(
                    'Keystore-backed PIN protection',
                    style: TextStyle(fontSize: 10),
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
                        await _loadState();
                      }
                    }
                  },
                ),
                if (_lockEnabled && _bioAvailable) ...[
                  const Divider(height: 1),
                  SwitchListTile(
                    dense: true,
                    secondary: const Icon(Icons.fingerprint, size: 19),
                    title: const Text(
                      'Biometric Unlock',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    value: _bioEnabled,
                    onChanged: (v) async {
                      await ref
                          .read(securityServiceProvider)
                          .setBiometricEnabled(v);
                      await _loadState();
                    },
                  ),
                ],
                const Divider(height: 1),
                _LinkTile(
                  Icons.monitor_heart_outlined,
                  'Diagnostics & App Health',
                  'Current health & redacted incident log',
                  () => context.push('/diagnostics'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // 7. Data Management (Danger Zone)
          _AccordionCard(
            icon: Icons.delete_forever_outlined,
            iconColor: tokens.danger,
            title: 'Data Management',
            titleColor: tokens.danger,
            subtitle: 'Erase local records',
            expanded: _expanded.contains('danger'),
            onToggle: () => _toggleSection('danger'),
            padding: EdgeInsets.zero,
            child: ListTile(
              dense: true,
              leading: Icon(
                Icons.delete_forever_outlined,
                color: tokens.danger,
                size: 19,
              ),
              title: Text(
                'Erase All Local Records',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: tokens.danger,
                ),
              ),
              subtitle: const Text(
                'Keeps ISO currencies and standard categories only',
                style: TextStyle(fontSize: 10),
              ),
              onTap: () async {
                final ok = await showConfirmDialog(
                  context,
                  title: 'Erase ALL Financial Records?',
                  message: 'This permanently deletes all accounts, transactions, people, shared expenses, loans and investments on this device.',
                  confirmLabel: 'Erase Everything',
                  isDestructive: true,
                );
                if (ok) {
                  await ref
                      .read(smartMoneyRepositoryProvider)
                      .eraseAllUserData();
                  await ref.read(financialSnapshotProvider.notifier).refresh();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('All local records erased.'),
                      ),
                    );
                  }
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileCard(
    BuildContext context,
    SmartMoneyTokens tokens,
    UserProfile profile,
  ) {
    final avatarExists =
        profile.avatarPath.isNotEmpty && File(profile.avatarPath).existsSync();
    final isExpanded = _expanded.contains('profile');

    return CompactPanel(
      useSelectedGradient: true,
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Stack(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _toggleSection('profile'),
                child: Padding(
                  padding: const EdgeInsets.only(right: 36),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: tokens.primary.withValues(alpha: 0.16),
                        backgroundImage: avatarExists
                            ? FileImage(File(profile.avatarPath))
                            : null,
                        child: avatarExists
                            ? null
                            : Text(
                                profile.initials,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: tokens.primary,
                                ),
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile.fullName.isNotEmpty
                                  ? profile.fullName
                                  : 'Set up your profile',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: tokens.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${profile.residenceInfo.flag} ${profile.residenceInfo.name} (${profile.currentCurrencyCode})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        isExpanded
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        color: tokens.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
              // Edit button strictly in top-right corner of Profile view card
              Positioned(
                top: 0,
                right: 0,
                child: IconButton(
                  tooltip: 'Edit Profile',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 19,
                    color: tokens.primary,
                  ),
                  onPressed: () => _openEditProfileSheet(context, profile),
                ),
              ),
            ],
          ),
          if (isExpanded) ...[
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 8),
            _ProfileDetailRow(
              Icons.phone_outlined,
              'Phone',
              profile.phone.isNotEmpty ? profile.phone : 'Not added',
            ),
            _ProfileDetailRow(
              Icons.email_outlined,
              'Email',
              profile.email.isNotEmpty ? profile.email : 'Not added',
            ),
            _ProfileDetailRow(
              Icons.flag_outlined,
              'Country of origin',
              '${profile.originInfo.flag} ${profile.originInfo.name}',
            ),
            _ProfileDetailRow(
              Icons.home_outlined,
              'Currently resident',
              '${profile.residenceInfo.flag} ${profile.residenceInfo.name} (${profile.currentCurrencyCode})',
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openEditProfileSheet(
    BuildContext context,
    UserProfile initial,
  ) async {
    final nameCtrl = TextEditingController(text: initial.fullName);
    final phoneCtrl = TextEditingController(text: initial.phone);
    final emailCtrl = TextEditingController(text: initial.email);
    CountryInfo origin = initial.originInfo;
    CountryInfo residence = initial.residenceInfo;
    String avatarPath = initial.avatarPath;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final hasAvatar =
              avatarPath.isNotEmpty && File(avatarPath).existsSync();
          return Padding(
            padding: EdgeInsets.fromLTRB(
              14,
              12,
              14,
              MediaQuery.viewInsetsOf(ctx).bottom + 14,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Edit Profile',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(40),
                      onTap: () async {
                        final picked = await FilePicker.pickFiles(
                          type: FileType.image,
                        );
                        if (picked.isEmpty) return;
                        final pf = picked.first;
                        final supportDir =
                            await getApplicationSupportDirectory();
                        final ext = p.extension(pf.name).isNotEmpty
                            ? p.extension(pf.name)
                            : '.jpg';
                        final dest = File(
                          p.join(supportDir.path, 'profile_avatar$ext'),
                        );
                        final bytes = await pf.readAsBytes();
                        await dest.writeAsBytes(bytes, flush: true);
                        setModalState(() => avatarPath = dest.path);
                      },
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          CircleAvatar(
                            radius: 34,
                            backgroundImage: hasAvatar
                                ? FileImage(File(avatarPath))
                                : null,
                            child: hasAvatar
                                ? null
                                : const Icon(Icons.person_outline, size: 32),
                          ),
                          const CircleAvatar(
                            radius: 11,
                            child: Icon(Icons.camera_alt_outlined, size: 13),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Full name *'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone number',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () async {
                      final picked = await showCountryCurrencyPicker(
                        ctx,
                        title: 'Country of Origin',
                        selectedCountryName: origin.name,
                      );
                      if (picked != null) {
                        setModalState(() => origin = picked);
                      }
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Country of origin',
                        suffixIcon: Icon(Icons.keyboard_arrow_down_rounded),
                      ),
                      child: Text(
                        '${origin.flag}  ${origin.name}',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () async {
                      final picked = await showCountryCurrencyPicker(
                        ctx,
                        title: 'Currently Resident Country',
                        selectedCountryName: residence.name,
                      );
                      if (picked != null) {
                        setModalState(() => residence = picked);
                      }
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Currently resident country',
                        suffixIcon: Icon(Icons.keyboard_arrow_down_rounded),
                      ),
                      child: Text(
                        '${residence.flag}  ${residence.name} (${residence.currencyCode})',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: saving
                        ? null
                        : () async {
                            final oldCountry = initial.currentResidenceCountry;
                            final oldCurrency = initial.currentCurrencyCode;
                            final newCurrency = residence.currencyCode;
                            final countryChanged =
                                residence.name.toLowerCase() !=
                                oldCountry.toLowerCase();
                            final currencyChanged = newCurrency != oldCurrency;

                            DateTime effectiveDate = DateTime.now();
                            dynamic newBalance;
                            if (countryChanged) {
                              final changeRes =
                                  await showCountryCurrencyChangeDialog(
                                    ctx,
                                    newCountry: residence,
                                    currencyChanged: currencyChanged,
                                    oldCurrencyCode: oldCurrency,
                                  );
                              if (changeRes == null) return;
                              effectiveDate = changeRes.$1;
                              newBalance = changeRes.$2;
                            }

                            setModalState(() => saving = true);
                            final repo = ref.read(smartMoneyRepositoryProvider);
                            final name = nameCtrl.text.trim();
                            final phone = phoneCtrl.text.trim();
                            final email = emailCtrl.text.trim();

                            await repo.setPreference('profile_name', name);
                            await repo.setPreference('profile_phone', phone);
                            await repo.setPreference('profile_email', email);
                            await repo.setPreference(
                              'profile_origin_country',
                              origin.name,
                            );
                            await repo.setPreference(
                              'profile_residence_country',
                              residence.name,
                            );
                            await repo.setPreference(
                              'profile_avatar_path',
                              avatarPath,
                            );
                            await repo.setPreference(
                              'profile_onboarded',
                              'true',
                            );

                            // Sync self person record cleanly.
                            final snap = ref
                                .read(financialSnapshotProvider)
                                .value;
                            final existingSelf = snap?.people
                                .where((p) => p.isSelf)
                                .firstOrNull;
                            final savedSelf = await repo.savePerson(
                              id: existingSelf?.id,
                              name: name.isNotEmpty ? name : 'Me',
                              phone: phone.isNotEmpty ? phone : null,
                              email: email.isNotEmpty ? email : null,
                              isSelf: true,
                            );

                            if (countryChanged) {
                              final updatedHistory = [
                                ...initial.currencyHistory,
                                CountryCurrencyPeriod(
                                  country: residence.name,
                                  currencyCode: newCurrency,
                                  effectiveDate: effectiveDate.toUtc(),
                                ),
                              ];
                              await repo.setPreference(
                                'country_currency_history',
                                UserProfile.encodeCurrencyHistory(
                                  updatedHistory,
                                ),
                              );
                              await repo.setPreference(
                                'reporting_currency',
                                newCurrency,
                              );
                              if (currencyChanged && newBalance != null) {
                                final selfId = savedSelf.valueOrNull?.id;
                                await repo.saveAccount(
                                  name: 'Main $newCurrency Account',
                                  type: AccountType.bank,
                                  institution: residence.name,
                                  currencyCode: newCurrency,
                                  openingBalance: newBalance,
                                  ownerPersonIds: selfId != null
                                      ? [selfId]
                                      : const [],
                                  notes:
                                      'Opening balance when moving to ${residence.name}.',
                                );
                              }
                            }

                            await ref
                                .read(financialSnapshotProvider.notifier)
                                .refresh(syncPreferences: true);
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                    child: Text(saving ? 'Saving...' : 'Save Profile'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    emailCtrl.dispose();
  }

  Future<void> _openRegionTimezoneSheet(
    BuildContext context, {
    required String currentRegion,
    required String currentTimezone,
  }) async {
    const timezones = <String>[
      '', // Auto (Device)
      'UTC',
      'Asia/Kolkata (UTC+05:30)',
      'Europe/Podgorica (UTC+01:00)',
      'Europe/Berlin (UTC+01:00)',
      'Europe/Paris (UTC+01:00)',
      'Europe/London (UTC+00:00)',
      'Asia/Dubai (UTC+04:00)',
      'Asia/Riyadh (UTC+03:00)',
      'Asia/Qatar (UTC+03:00)',
      'Asia/Kuwait (UTC+03:00)',
      'Asia/Singapore (UTC+08:00)',
      'Asia/Kuala_Lumpur (UTC+08:00)',
      'Asia/Tokyo (UTC+09:00)',
      'Australia/Sydney (UTC+10:00)',
      'America/New_York (UTC-05:00)',
      'America/Chicago (UTC-06:00)',
      'America/Los_Angeles (UTC-08:00)',
    ];
    String selectedRegion = currentRegion;
    String selectedTz = timezones.contains(currentTimezone)
        ? currentTimezone
        : '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Region & Timezone',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () async {
                    final picked = await showCountryCurrencyPicker(
                      ctx,
                      title: 'Select Region',
                      selectedCountryName: selectedRegion,
                    );
                    if (picked != null) {
                      setModalState(() => selectedRegion = picked.name);
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Region',
                      suffixIcon: Icon(Icons.keyboard_arrow_down_rounded),
                    ),
                    child: Text(
                      '${CountryCatalog.byName(selectedRegion).flag}  $selectedRegion',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedTz,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Timezone'),
                  items: [
                    for (final tz in timezones)
                      DropdownMenuItem(
                        value: tz,
                        child: Text(
                          tz.isEmpty ? 'Auto (Device timezone)' : tz,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                  ],
                  onChanged: (v) => setModalState(() => selectedTz = v ?? ''),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () async {
                    final repo = ref.read(smartMoneyRepositoryProvider);
                    await repo.setPreference('user_region', selectedRegion);
                    await repo.setPreference('user_timezone', selectedTz);
                    await ref
                        .read(financialSnapshotProvider.notifier)
                        .refresh();
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('Save Region & Timezone'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAboutDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            SmartMoneyLogo(size: 32),
            SizedBox(width: 8),
            Text(
              'Smart Money',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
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
            '• Daily portable JSON backups save to Documents/Smart Money/Backup/.\n'
            '• Optional .smbak backups use AES-256-GCM authenticated encryption.',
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
                    await _loadState();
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

class _AccordionCard extends StatelessWidget {
  const _AccordionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.expanded,
    required this.onToggle,
    required this.child,
    this.trailing,
    this.iconColor,
    this.titleColor,
    this.padding = const EdgeInsets.fromLTRB(12, 4, 12, 12),
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool expanded;
  final VoidCallback onToggle;
  final Widget child;
  final Widget? trailing;
  final Color? iconColor;
  final Color? titleColor;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return CompactPanel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          ListTile(
            dense: true,
            leading: Icon(icon, size: 20, color: iconColor ?? tokens.primary),
            title: Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: titleColor ?? tokens.textPrimary,
              ),
            ),
            subtitle: Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, color: tokens.textSecondary),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ?trailing,
                Icon(
                  expanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 20,
                  color: tokens.textSecondary,
                ),
              ],
            ),
            onTap: onToggle,
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 180),
            crossFadeState: expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox.shrink(),
            secondChild: Column(
              children: [
                const Divider(height: 1),
                Padding(padding: padding, child: child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileDetailRow extends StatelessWidget {
  const _ProfileDetailRow(this.icon, this.label, this.value);
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 15, color: tokens.textSecondary),
          const SizedBox(width: 8),
          Text(
            '$label:',
            style: TextStyle(fontSize: 11, color: tokens.textSecondary),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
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
      leading: Icon(icon, size: 19),
      title: Text(
        title,
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 10)),
      trailing: const Icon(Icons.chevron_right, size: 18),
      onTap: onTap,
    );
  }
}
