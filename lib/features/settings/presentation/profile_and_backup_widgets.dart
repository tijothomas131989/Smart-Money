import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../core/backup/legacy_backup_codec.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/country_catalog.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/money.dart';
import '../../../core/finance/user_profile.dart';

/// Searchable Country + Flag + Currency picker sheet used in Home Converter,
/// Profile Edit, and First-Time Onboarding.
Future<CountryInfo?> showCountryCurrencyPicker(
  BuildContext context, {
  String title = 'Select Country / Currency',
  String? selectedCountryName,
  String? selectedCurrencyCode,
}) {
  return showModalBottomSheet<CountryInfo>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _CountryPickerSheet(
      title: title,
      selectedCountryName: selectedCountryName,
      selectedCurrencyCode: selectedCurrencyCode,
    ),
  );
}

class _CountryPickerSheet extends StatefulWidget {
  const _CountryPickerSheet({
    required this.title,
    this.selectedCountryName,
    this.selectedCurrencyCode,
  });

  final String title;
  final String? selectedCountryName;
  final String? selectedCurrencyCode;

  @override
  State<_CountryPickerSheet> createState() => _CountryPickerSheetState();
}

class _CountryPickerSheetState extends State<_CountryPickerSheet> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    final filtered = CountryCatalog.countries.where((c) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return c.name.toLowerCase().contains(q) ||
          c.currencyCode.toLowerCase().contains(q) ||
          c.currencySymbol.toLowerCase().contains(q);
    }).toList();

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.72,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _searchCtrl,
                  autofocus: false,
                  decoration: const InputDecoration(
                    hintText: 'Search country or currency (e.g. India, EUR)...',
                    prefixIcon: Icon(Icons.search, size: 18),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v.trim()),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.separated(
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (ctx, i) {
                final c = filtered[i];
                final isSelected =
                    (widget.selectedCountryName != null &&
                        widget.selectedCountryName!.toLowerCase() ==
                            c.name.toLowerCase()) ||
                    (widget.selectedCountryName == null &&
                        widget.selectedCurrencyCode != null &&
                        widget.selectedCurrencyCode!.toUpperCase() ==
                            c.currencyCode);
                return ListTile(
                  dense: true,
                  leading: Text(c.flag, style: const TextStyle(fontSize: 22)),
                  title: Text(
                    c.name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    '${c.currencyCode} (${c.currencySymbol})',
                    style: TextStyle(fontSize: 11, color: tokens.textSecondary),
                  ),
                  trailing: isSelected
                      ? Icon(
                          Icons.check_circle,
                          size: 18,
                          color: tokens.primary,
                        )
                      : null,
                  onTap: () => Navigator.pop(ctx, c),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// First-time onboarding modal asking for name, current residence country,
/// and current starting balance (or one-tap JSON/encrypted backup import).
Future<void> showInitialOnboardingDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => const _InitialOnboardingDialog(),
  );
}

class _InitialOnboardingDialog extends ConsumerStatefulWidget {
  const _InitialOnboardingDialog();

  @override
  ConsumerState<_InitialOnboardingDialog> createState() =>
      _InitialOnboardingDialogState();
}

class _InitialOnboardingDialogState
    extends ConsumerState<_InitialOnboardingDialog> {
  final _nameCtrl = TextEditingController();
  final _balanceCtrl = TextEditingController();
  CountryInfo _country = CountryCatalog.byName('India');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _balanceCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveInitialSetup() async {
    final bal = Money.tryParse(
      _balanceCtrl.text.trim().isEmpty ? '0' : _balanceCtrl.text.trim(),
      _country.currencyCode,
    );
    if (bal == null) {
      setState(() => _error = 'Enter a valid starting balance.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });

    final repo = ref.read(smartMoneyRepositoryProvider);
    final name = _nameCtrl.text.trim();
    final now = DateTime.now().toUtc();

    final selfRes = await repo.savePerson(
      name: name.isNotEmpty ? name : 'Me',
      isSelf: true,
    );
    final selfId = selfRes.valueOrNull?.id;
    await repo.saveAccount(
      name: 'Main ${_country.currencyCode} Account',
      type: AccountType.bank,
      institution: _country.name,
      currencyCode: _country.currencyCode,
      openingBalance: bal,
      ownerPersonIds: selfId != null ? [selfId] : const [],
      notes: 'Initial balance entered during first-time setup.',
    );

    final history = [
      CountryCurrencyPeriod(
        country: _country.name,
        currencyCode: _country.currencyCode,
        effectiveDate: now,
      ),
    ];
    await repo.setPreference('profile_name', name);
    await repo.setPreference('profile_origin_country', _country.name);
    await repo.setPreference('profile_residence_country', _country.name);
    await repo.setPreference('reporting_currency', _country.currencyCode);
    await repo.setPreference(
      'country_currency_history',
      UserProfile.encodeCurrencyHistory(history),
    );
    await repo.setPreference('profile_onboarded', 'true');

    await ref
        .read(financialSnapshotProvider.notifier)
        .refresh(syncPreferences: true);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _importBackupInstead() async {
    final result = await importBackupFromFilePicker(context, ref);
    if (result && mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SmartMoneyTokens.of(context);
    return AlertDialog(
      title: const Row(
        children: [
          SmartMoneyLogo(size: 32),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Welcome to Smart Money',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Set your current country and balance to start tracking accurately, or restore an existing backup.',
              style: TextStyle(fontSize: 11.5, color: tokens.textSecondary),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Your full name',
                prefixIcon: Icon(Icons.person_outline, size: 18),
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () async {
                final picked = await showCountryCurrencyPicker(
                  context,
                  title: 'Currently Living In',
                  selectedCountryName: _country.name,
                );
                if (picked != null && mounted) {
                  setState(() => _country = picked);
                }
              },
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Currently resident country',
                  suffixIcon: Icon(Icons.keyboard_arrow_down_rounded),
                ),
                child: Text(
                  '${_country.flag}  ${_country.name} (${_country.currencyCode})',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _balanceCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: InputDecoration(
                labelText:
                    'Current balance (${_country.currencySymbol} ${_country.currencyCode})',
                prefixIcon: const Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 18,
                ),
                errorText: _error,
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _saving ? null : _importBackupInstead,
              icon: const Icon(Icons.upload_file_rounded, size: 17),
              label: const Text(
                'Restore Backup File (.json / .smbak)',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving
              ? null
              : () async {
                  await ref
                      .read(smartMoneyRepositoryProvider)
                      .setPreference('profile_onboarded', 'true');
                  await ref.read(financialSnapshotProvider.notifier).refresh();
                  if (context.mounted) Navigator.pop(context);
                },
          child: const Text('Skip'),
        ),
        FilledButton(
          onPressed: _saving ? null : _saveInitialSetup,
          child: Text(_saving ? 'Saving...' : 'Start Tracking'),
        ),
      ],
    );
  }
}

/// Shared file-picker restore helper supporting BOTH portable Smart Money `.json`
/// backups AND AES-256-GCM encrypted `.smbak` envelopes. Returns true if restored.
Future<bool> importBackupFromFilePicker(
  BuildContext context,
  WidgetRef ref,
) async {
  try {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json', 'smbak', 'txt'],
    );
    if (files.isEmpty) return false;
    final pf = files.first;
    final bytes = await pf.readAsBytes();
    final rawText = utf8.decode(bytes, allowMalformed: true);

    if (!context.mounted) return false;
    return await restoreBackupFromRawText(
      context,
      ref,
      rawText: rawText,
      fileName: pf.name,
    );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not read backup file: $e')));
    }
    return false;
  }
}

Future<bool> restoreBackupFromRawText(
  BuildContext context,
  WidgetRef ref, {
  required String rawText,
  required String fileName,
}) async {
  final Object? decoded;
  try {
    decoded = jsonDecode(rawText.trim());
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selected file is not valid JSON.')),
      );
    }
    return false;
  }

  final repo = ref.read(smartMoneyRepositoryProvider);

  // Case 1: Portable Smart Money JSON backup format
  if (decoded is Map && LegacyBackupCodec.isLegacyBackup(decoded)) {
    final map = decoded.map((k, v) => MapEntry(k.toString(), v));
    final preview = LegacyBackupCodec.previewLegacy(map);
    if (!context.mounted) return false;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Restore Smart Money Backup?',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              fileName,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${preview.profileName.isNotEmpty ? 'Profile: ${preview.profileName}\n' : ''}'
              'Country: ${preview.residenceCountry} (${preview.currencyCode})\n'
              'Theme: ${preview.themeName.isNotEmpty ? preview.themeName : 'Default'}\n\n'
              '${preview.summaryLine}\n\n'
              'This replaces current local records atomically.',
              style: const TextStyle(fontSize: 12, height: 1.4),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Import & Restore'),
          ),
        ],
      ),
    );
    if (confirm != true) return false;

    final res = await repo.importLegacyBackupJson(map);
    if (res.isFailure) {
      await repo.recordBackupEvent(
        BackupRecordEntity(
          id: const Uuid().v4(),
          operation: 'restore',
          fileName: fileName,
          schemaVersion: 1,
          checksumSha256: 'json-portable',
          encrypted: false,
          status: 'failed',
          errorMessage: res.failureOrNull!.message,
          createdAt: DateTime.now().toUtc(),
        ),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(res.failureOrNull!.message)));
      }
      return false;
    }

    await repo.recordBackupEvent(
      BackupRecordEntity(
        id: const Uuid().v4(),
        operation: 'restore',
        fileName: fileName,
        schemaVersion: 1,
        checksumSha256: 'json-portable',
        encrypted: false,
        status: 'success',
        createdAt: DateTime.now().toUtc(),
      ),
    );
    await ref
        .read(financialSnapshotProvider.notifier)
        .refresh(syncPreferences: true);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Restored ${preview.transactionCount} transactions & ${preview.loanCount} loans!',
          ),
        ),
      );
    }
    return true;
  }

  // Case 2: Encrypted .smbak envelope
  if (decoded is Map && LegacyBackupCodec.isEncryptedEnvelope(decoded)) {
    if (!context.mounted) return false;
    final passCtrl = TextEditingController();
    final pass = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Decrypt Backup File',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: TextField(
          controller: passCtrl,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Backup passphrase *'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, passCtrl.text),
            child: const Text('Verify & Restore'),
          ),
        ],
      ),
    );
    passCtrl.dispose();
    if (pass == null || pass.isEmpty) return false;

    final decRes = await ref
        .read(securityServiceProvider)
        .decryptBackup(envelopeJson: rawText.trim(), passphrase: pass);
    if (decRes.isFailure) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(decRes.failureOrNull!.message)));
      }
      return false;
    }
    final (payload, checksum) = decRes.valueOrNull!;
    final restoreRes = await repo.restoreFromRawDatabaseJson(payload);
    if (restoreRes.isFailure) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(restoreRes.failureOrNull!.message)),
        );
      }
      return false;
    }
    await repo.recordBackupEvent(
      BackupRecordEntity(
        id: const Uuid().v4(),
        operation: 'restore',
        fileName: fileName,
        schemaVersion: (payload['schemaVersion'] as int?) ?? 1,
        checksumSha256: checksum,
        encrypted: true,
        status: 'success',
        createdAt: DateTime.now().toUtc(),
      ),
    );
    await ref
        .read(financialSnapshotProvider.notifier)
        .refresh(syncPreferences: true);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Encrypted backup verified & restored.')),
      );
    }
    return true;
  }

  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Unrecognized backup format. Choose a Smart Money .json or .smbak file.',
        ),
      ),
    );
  }
  return false;
}

/// Dialog shown when residence country changes to a DIFFERENT currency.
/// Asks the effective date AND the current balance in the new currency.
Future<(DateTime effectiveDate, Money? openingBalance)?>
showCountryCurrencyChangeDialog(
  BuildContext context, {
  required CountryInfo newCountry,
  required bool currencyChanged,
  required String oldCurrencyCode,
}) async {
  DateTime effectiveDate = DateTime.now();
  final balCtrl = TextEditingController();
  String? error;

  final res = await showDialog<(DateTime, Money?)>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => AlertDialog(
        title: Text(
          currencyChanged
              ? 'Moved to ${newCountry.flag} ${newCountry.name}'
              : 'Residence Updated (${newCountry.flag} ${newCountry.name})',
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                currencyChanged
                    ? 'Currency changed from $oldCurrencyCode to ${newCountry.currencyCode}. From the date you choose below, all new transactions will use ${newCountry.currencyCode}.'
                    : 'Same currency (${newCountry.currencyCode}) — no balance reset needed. Choose the effective date for your residence change.',
                style: const TextStyle(fontSize: 12, height: 1.35),
              ),
              const SizedBox(height: 10),
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_outlined, size: 18),
                title: const Text(
                  'Effective from date',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  DateFormat('EEEE, dd-MM-yyyy').format(effectiveDate),
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: const Icon(Icons.edit_calendar_outlined, size: 18),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: effectiveDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) {
                    setModalState(() => effectiveDate = picked);
                  }
                },
              ),
              if (currencyChanged) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: balCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: InputDecoration(
                    labelText:
                        'Current balance in ${newCountry.currencyCode} (${newCountry.currencySymbol})',
                    hintText: '0.00',
                    errorText: error,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!currencyChanged) {
                Navigator.pop(ctx, (effectiveDate, null));
                return;
              }
              final parsed = Money.tryParse(
                balCtrl.text.trim().isEmpty ? '0' : balCtrl.text.trim(),
                newCountry.currencyCode,
              );
              if (parsed == null) {
                setModalState(
                  () => error =
                      'Enter a valid ${newCountry.currencyCode} amount.',
                );
                return;
              }
              Navigator.pop(ctx, (effectiveDate, parsed));
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    ),
  );
  balCtrl.dispose();
  return res;
}
