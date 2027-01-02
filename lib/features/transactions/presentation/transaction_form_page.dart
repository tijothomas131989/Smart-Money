import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/design_system/theme/smart_money_theme.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/financial_engine.dart';
import '../../../core/finance/money.dart';
import '../../../core/finance/repository_contract.dart';
import '../../../core/finance/scaled_decimal.dart';

enum _TransferTarget { account, loan }

class _TxVisualPalette {
  const _TxVisualPalette({
    required this.accent,
    required this.appBarGradient,
    required this.pageGradient,
    required this.cardGradient,
    required this.badgeBg,
    required this.border,
    required this.icon,
    required this.label,
  });

  final Color accent;
  final LinearGradient appBarGradient;
  final LinearGradient pageGradient;
  final LinearGradient cardGradient;
  final Color badgeBg;
  final Color border;
  final IconData icon;
  final String label;

  static _TxVisualPalette forType(TransactionType type, bool isDark) {
    switch (type) {
      case TransactionType.expense:
        const accent = Color(0xFFDC2626);
        return _TxVisualPalette(
          accent: accent,
          appBarGradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFB91C1C), Color(0xFFDC2626)],
          ),
          pageGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [
                    Color(0xFF2B1216),
                    Color(0xFF1E1013),
                    Color(0xFF141114),
                  ]
                : const [
                    Color(0xFFFFE4E6),
                    Color(0xFFFFF1F2),
                    Color(0xFFFFFFFF),
                  ],
          ),
          cardGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [Color(0xFF2C161A), Color(0xFF201215)]
                : const [Color(0xFFFFFFFF), Color(0xFFFFF1F2)],
          ),
          badgeBg: accent.withValues(alpha: isDark ? 0.25 : 0.12),
          border: accent.withValues(alpha: isDark ? 0.45 : 0.28),
          icon: Icons.arrow_upward_rounded,
          label: 'Expense',
        );
      case TransactionType.income:
        const accent = Color(0xFF16A34A);
        return _TxVisualPalette(
          accent: accent,
          appBarGradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF15803D), Color(0xFF16A34A)],
          ),
          pageGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [
                    Color(0xFF0E2618),
                    Color(0xFF0E1D15),
                    Color(0xFF111513),
                  ]
                : const [
                    Color(0xFFDCFCE7),
                    Color(0xFFF0FDF4),
                    Color(0xFFFFFFFF),
                  ],
          ),
          cardGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [Color(0xFF132A1C), Color(0xFF102117)]
                : const [Color(0xFFFFFFFF), Color(0xFFF0FDF4)],
          ),
          badgeBg: accent.withValues(alpha: isDark ? 0.25 : 0.12),
          border: accent.withValues(alpha: isDark ? 0.45 : 0.28),
          icon: Icons.arrow_downward_rounded,
          label: 'Income',
        );
      case TransactionType.transfer:
        const accent = Color(0xFF2563EB);
        return _TxVisualPalette(
          accent: accent,
          appBarGradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1D4ED8), Color(0xFF2563EB)],
          ),
          pageGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [
                    Color(0xFF101E36),
                    Color(0xFF0F1929),
                    Color(0xFF111318),
                  ]
                : const [
                    Color(0xFFDBEAFE),
                    Color(0xFFEFF6FF),
                    Color(0xFFFFFFFF),
                  ],
          ),
          cardGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [Color(0xFF152540), Color(0xFF111E33)]
                : const [Color(0xFFFFFFFF), Color(0xFFEFF6FF)],
          ),
          badgeBg: accent.withValues(alpha: isDark ? 0.25 : 0.12),
          border: accent.withValues(alpha: isDark ? 0.45 : 0.28),
          icon: Icons.swap_horiz_rounded,
          label: 'Transfer',
        );
    }
  }
}

class TransactionFormPage extends ConsumerStatefulWidget {
  const TransactionFormPage({
    super.key,
    required this.initialType,
    this.includeItems = false,
    this.initialAccountId,
    this.initialLoanId,
  });

  final TransactionType initialType;
  final bool includeItems;
  final String? initialAccountId;
  final String? initialLoanId;

  @override
  ConsumerState<TransactionFormPage> createState() =>
      _TransactionFormPageState();
}

class _TransactionFormPageState extends ConsumerState<TransactionFormPage> {
  late TransactionType _type;
  late bool _withItems;
  late _TransferTarget _transferTarget;
  final _amountCtrl = TextEditingController();
  final _destAmountCtrl = TextEditingController();
  final _transferFeeCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  // Optional custom loan split when transferring to a loan
  bool _customLoanSplit = false;
  final _loanPrincipalCtrl = TextEditingController();
  final _loanInterestCtrl = TextEditingController(text: '0');
  final _loanPenaltyCtrl = TextEditingController(text: '0');
  final _loanFeeCtrl = TextEditingController(text: '0');

  String? _sourceAccountId;
  String? _destAccountId;
  String? _destLoanId;
  String? _categoryId;
  String? _personId;
  String? _householdId;
  DateTime _date = DateTime.now();
  bool _saving = false;
  String? _error;
  late final String _idempotencyKey;

  final List<_ItemDraftRow> _itemRows = [];

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _withItems = widget.includeItems;
    _transferTarget = widget.initialLoanId != null
        ? _TransferTarget.loan
        : _TransferTarget.account;
    _destLoanId = widget.initialLoanId;
    _idempotencyKey = const Uuid().v4();
    if (_type == TransactionType.income) {
      _destAccountId = widget.initialAccountId;
    } else {
      _sourceAccountId = widget.initialAccountId;
    }
    if (_withItems) {
      _itemRows.add(_ItemDraftRow());
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _destAmountCtrl.dispose();
    _transferFeeCtrl.dispose();
    _descCtrl.dispose();
    _notesCtrl.dispose();
    _loanPrincipalCtrl.dispose();
    _loanInterestCtrl.dispose();
    _loanPenaltyCtrl.dispose();
    _loanFeeCtrl.dispose();
    for (final r in _itemRows) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);
    final tokens = SmartMoneyTokens.of(context);
    final palette = _TxVisualPalette.forType(_type, tokens.isDark);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeInOutCubic,
      decoration: BoxDecoration(gradient: palette.pageGradient),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: SmartMoneySecondaryAppBar(
          gradientOverride: palette.appBarGradient,
          title: _withItems && _type == TransactionType.expense
              ? 'Add Purchase / Items'
              : switch (_type) {
                  TransactionType.income => 'Add Income',
                  TransactionType.expense => 'Add Expense',
                  TransactionType.transfer =>
                    _transferTarget == _TransferTarget.loan
                        ? 'Transfer to Loan'
                        : 'Transfer Between Accounts',
                },
        ),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: CompactErrorState(message: '$e')),
          data: (snap) {
            final activeAccounts = snap.accounts
                .where((a) => a.status == AccountStatus.active)
                .toList();
            if (activeAccounts.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: CompactEmptyState(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'Create an account first',
                    message: 'Transactions need a real account so balances stay accurate.',
                    actionLabel: 'Go to Accounts',
                    onAction: () => context.go('/accounts'),
                  ),
                ),
              );
            }

            final activeLoans = snap.loans
                .where((l) => l.status == LoanStatus.active)
                .toList();
            final cats = snap.categories
                .where(
                  (c) =>
                      !c.isArchived &&
                      ((_type == TransactionType.income &&
                              c.kind == CategoryKind.income) ||
                          (_type == TransactionType.expense &&
                              c.kind == CategoryKind.expense)),
                )
                .toList();

            final profile = ref.watch(userProfileProvider);
            final expectedCurrency = profile.effectiveCurrencyForDate(
              _date,
              fallbackCurrency: ref.read(reportingCurrencyProvider),
            );
            if (_type != TransactionType.income && _sourceAccountId == null) {
              _sourceAccountId =
                  activeAccounts
                      .where((a) => a.currencyCode == expectedCurrency)
                      .firstOrNull
                      ?.id ??
                  activeAccounts.first.id;
            }
            if (_type == TransactionType.income && _destAccountId == null) {
              _destAccountId =
                  activeAccounts
                      .where((a) => a.currencyCode == expectedCurrency)
                      .firstOrNull
                      ?.id ??
                  activeAccounts.first.id;
            }
            if (_type == TransactionType.transfer &&
                _transferTarget == _TransferTarget.account &&
                (_destAccountId == null ||
                    _destAccountId == _sourceAccountId)) {
              final other = activeAccounts
                  .where((a) => a.id != _sourceAccountId)
                  .firstOrNull;
              _destAccountId = other?.id;
            }
            if (_type == TransactionType.transfer &&
                _transferTarget == _TransferTarget.loan &&
                _destLoanId == null &&
                activeLoans.isNotEmpty) {
              _destLoanId = activeLoans.first.id;
            }

            final sourceAcc = activeAccounts
                .where((a) => a.id == _sourceAccountId)
                .firstOrNull;
            final destAcc = activeAccounts
                .where((a) => a.id == _destAccountId)
                .firstOrNull;
            final destLoan = activeLoans
                .where((l) => l.id == _destLoanId)
                .firstOrNull;

            final selectedAccount = _type == TransactionType.income
                ? destAcc
                : sourceAcc;
            final activeCurrency =
                selectedAccount?.currencyCode ?? expectedCurrency;

            final isTransfer = _type == TransactionType.transfer;
            final isLoanTransfer =
                isTransfer && _transferTarget == _TransferTarget.loan;
            final targetCurrency = isLoanTransfer
                ? destLoan?.currencyCode
                : destAcc?.currencyCode;
            final isCrossCurrency =
                isTransfer &&
                sourceAcc != null &&
                targetCurrency != null &&
                sourceAcc.currencyCode != targetCurrency;

            // Optional FX conversion hint from cached rates
            final parsedSourceAmount = Money.tryParse(
              _amountCtrl.text,
              activeCurrency,
            );
            final fxHint =
                (isCrossCurrency &&
                    parsedSourceAmount != null &&
                    parsedSourceAmount.isPositive)
                ? FinancialEngine.tryConvert(
                    amount: parsedSourceAmount,
                    targetCurrency: targetCurrency,
                    rates: snap.exchangeRates,
                  )
                : null;
            final parsedDestAmount = isCrossCurrency
                ? Money.tryParse(_destAmountCtrl.text, targetCurrency)
                : null;
            final parsedFee =
                (isTransfer && _transferFeeCtrl.text.trim().isNotEmpty)
                ? Money.tryParse(_transferFeeCtrl.text, activeCurrency)
                : null;

            final effectiveCreditAmount = isCrossCurrency
                ? parsedDestAmount
                : parsedSourceAmount;

            return ListView(
              padding: const EdgeInsets.all(12),
              children: [
                // Main animated color-coded form card
                AnimatedContainer(
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.easeInOutCubic,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: palette.cardGradient,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: palette.border, width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: palette.accent.withValues(
                          alpha: tokens.isDark ? 0.16 : 0.08,
                        ),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Animated type header pill
                      Row(
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: palette.badgeBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: palette.border),
                            ),
                            child: Icon(
                              palette.icon,
                              size: 18,
                              color: palette.accent,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 280),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: palette.accent,
                                  ),
                                  child: Text(
                                    isLoanTransfer
                                        ? 'Loan Transfer'
                                        : isCrossCurrency
                                        ? 'Cross-Currency Transfer'
                                        : 'New ${palette.label}',
                                  ),
                                ),
                                Text(
                                  switch (_type) {
                                    TransactionType.expense =>
                                      'Deducts from selected account',
                                    TransactionType.income =>
                                      'Adds to selected account',
                                    TransactionType.transfer =>
                                      isLoanTransfer
                                          ? 'Pay any loan from any account & currency'
                                          : 'All currencies & optional transfer fee',
                                  },
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: tokens.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          CurrencyBadge(code: activeCurrency),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Color-tinted SegmentedButton
                      Theme(
                        data: Theme.of(context).copyWith(
                          colorScheme: Theme.of(context).colorScheme.copyWith(
                            secondaryContainer: palette.badgeBg,
                            onSecondaryContainer: palette.accent,
                          ),
                        ),
                        child: SegmentedButton<TransactionType>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: TransactionType.expense,
                              label: Text('Expense'),
                            ),
                            ButtonSegment(
                              value: TransactionType.income,
                              label: Text('Income'),
                            ),
                            ButtonSegment(
                              value: TransactionType.transfer,
                              label: Text('Transfer'),
                            ),
                          ],
                          selected: {_type},
                          onSelectionChanged: (s) {
                            setState(() {
                              _type = s.first;
                              _categoryId = null;
                              _error = null;
                              if (_type == TransactionType.transfer &&
                                  _destAccountId == _sourceAccountId) {
                                _destAccountId = activeAccounts
                                    .where((a) => a.id != _sourceAccountId)
                                    .firstOrNull
                                    ?.id;
                              }
                            });
                          },
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Transfer target selector: Own/Other Account vs Loan
                      if (isTransfer) ...[
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            ChoiceChip(
                              avatar: Icon(
                                Icons.account_balance_wallet_outlined,
                                size: 14,
                                color:
                                    _transferTarget == _TransferTarget.account
                                    ? palette.accent
                                    : tokens.textSecondary,
                              ),
                              label: const Text('To Account'),
                              selected:
                                  _transferTarget == _TransferTarget.account,
                              selectedColor: palette.badgeBg,
                              onSelected: (_) => setState(() {
                                _transferTarget = _TransferTarget.account;
                                _error = null;
                              }),
                            ),
                            ChoiceChip(
                              avatar: Icon(
                                Icons.account_balance_rounded,
                                size: 14,
                                color: _transferTarget == _TransferTarget.loan
                                    ? palette.accent
                                    : tokens.textSecondary,
                              ),
                              label: Text(
                                activeLoans.isEmpty
                                    ? 'To Loan'
                                    : 'To Loan (${activeLoans.length})',
                              ),
                              selected: _transferTarget == _TransferTarget.loan,
                              selectedColor: palette.badgeBg,
                              onSelected: (_) => setState(() {
                                _transferTarget = _TransferTarget.loan;
                                _error = null;
                                if (_destLoanId == null &&
                                    activeLoans.isNotEmpty) {
                                  _destLoanId = activeLoans.first.id;
                                }
                              }),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],

                      // Source Account (Expense or Transfer)
                      if (_type != TransactionType.income)
                        DropdownButtonFormField<String?>(
                          initialValue:
                              activeAccounts.any(
                                (a) => a.id == _sourceAccountId,
                              )
                              ? _sourceAccountId
                              : null,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: isTransfer
                                ? 'From account *'
                                : 'Paid from account *',
                          ),
                          items: activeAccounts
                              .map(
                                (a) => DropdownMenuItem(
                                  value: a.id,
                                  child: Text(
                                    '${a.name} (${a.currencyCode})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) => setState(() {
                            _sourceAccountId = v;
                            if (isTransfer && _destAccountId == v) {
                              _destAccountId = activeAccounts
                                  .where((a) => a.id != v)
                                  .firstOrNull
                                  ?.id;
                            }
                            _destAmountCtrl.clear();
                            _error = null;
                          }),
                        ),

                      if (isTransfer) const SizedBox(height: 8),

                      // Destination Account (Income or Account Transfer)
                      if (_type == TransactionType.income ||
                          (isTransfer &&
                              _transferTarget == _TransferTarget.account))
                        DropdownButtonFormField<String?>(
                          initialValue:
                              activeAccounts.any(
                                (a) =>
                                    a.id == _destAccountId &&
                                    (!isTransfer || a.id != _sourceAccountId),
                              )
                              ? _destAccountId
                              : null,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: isTransfer
                                ? 'To account (any currency) *'
                                : 'Received into account *',
                          ),
                          items: activeAccounts
                              .where(
                                (a) => !isTransfer || a.id != _sourceAccountId,
                              )
                              .map(
                                (a) => DropdownMenuItem(
                                  value: a.id,
                                  child: Text(
                                    '${a.name} (${a.currencyCode})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) => setState(() {
                            _destAccountId = v;
                            _destAmountCtrl.clear();
                            _error = null;
                          }),
                        ),

                      // Destination Loan (Loan Transfer)
                      if (isLoanTransfer) ...[
                        if (activeLoans.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: palette.badgeBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: palette.border),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  size: 16,
                                  color: palette.accent,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'No active loans yet. Add a loan first to transfer money to it.',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: tokens.textPrimary,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => context.push('/forms/loan'),
                                  child: const Text('Add Loan'),
                                ),
                              ],
                            ),
                          )
                        else
                          DropdownButtonFormField<String?>(
                            initialValue:
                                activeLoans.any((l) => l.id == _destLoanId)
                                ? _destLoanId
                                : null,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'To loan (any currency) *',
                            ),
                            items: activeLoans.map((l) {
                              final pos = FinancialEngine.calculateLoanPosition(
                                l,
                              );
                              return DropdownMenuItem(
                                value: l.id,
                                child: Text(
                                  '${l.name} (${l.currencyCode} • ${pos.remainingPrincipal.format()} left)',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: (v) => setState(() {
                              _destLoanId = v;
                              _destAmountCtrl.clear();
                              _error = null;
                            }),
                          ),
                      ],

                      const SizedBox(height: 8),
                      // Main amount + date row
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _amountCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: isTransfer
                                    ? 'Amount sent ($activeCurrency) *'
                                    : 'Amount ($activeCurrency) *',
                                prefixText:
                                    '${CurrencyCatalog.symbolOf(activeCurrency)} ',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: _date,
                                  firstDate: DateTime(2015),
                                  lastDate: DateTime(2035),
                                );
                                if (picked != null) {
                                  final newCurrency = profile
                                      .effectiveCurrencyForDate(
                                        picked,
                                        fallbackCurrency: ref.read(
                                          reportingCurrencyProvider,
                                        ),
                                      );
                                  final matchingAcc = activeAccounts
                                      .where(
                                        (a) => a.currencyCode == newCurrency,
                                      )
                                      .firstOrNull;
                                  setState(() {
                                    _date = picked;
                                    if (matchingAcc != null) {
                                      if (_type == TransactionType.income) {
                                        _destAccountId = matchingAcc.id;
                                      } else if (_type ==
                                          TransactionType.expense) {
                                        _sourceAccountId = matchingAcc.id;
                                      }
                                    }
                                  });
                                }
                              },
                              icon: const Icon(Icons.calendar_today, size: 14),
                              label: Text(
                                DateFormat('dd MMM yy').format(_date),
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Cross-currency manual destination amount + live FX helper
                      AnimatedSize(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        child: isCrossCurrency
                            ? Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: palette.badgeBg,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: palette.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.currency_exchange_rounded,
                                            size: 15,
                                            color: palette.accent,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              '$activeCurrency → $targetCurrency conversion',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: palette.accent,
                                              ),
                                            ),
                                          ),
                                          if (fxHint != null)
                                            InkWell(
                                              onTap: () => setState(() {
                                                _destAmountCtrl.text = fxHint
                                                    .converted
                                                    .toPlainString();
                                              }),
                                              child: Text(
                                                'Use ~${fxHint.converted.toPlainString()}',
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: palette.accent,
                                                  decoration:
                                                      TextDecoration.underline,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      TextField(
                                        controller: _destAmountCtrl,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                              decimal: true,
                                            ),
                                        decoration: InputDecoration(
                                          labelText: isLoanTransfer
                                              ? 'Amount credited to loan ($targetCurrency) *'
                                              : 'Amount received ($targetCurrency) *',
                                          prefixText:
                                              '${CurrencyCatalog.symbolOf(targetCurrency)} ',
                                          helperText:
                                              'Enter exact amount received in $targetCurrency',
                                        ),
                                        onChanged: (_) => setState(() {}),
                                      ),
                                      if (parsedSourceAmount != null &&
                                          parsedSourceAmount.isPositive &&
                                          parsedDestAmount != null &&
                                          parsedDestAmount.isPositive) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          'Applied rate: 1 $activeCurrency = ${(parsedDestAmount.toDisplayDouble() / parsedSourceAmount.toDisplayDouble()).toStringAsFixed(4)} $targetCurrency',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: tokens.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),

                      // Transfer Fee in source/main currency
                      AnimatedSize(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        child: isTransfer
                            ? Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: TextField(
                                  controller: _transferFeeCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText:
                                        'Transfer fee ($activeCurrency, optional)',
                                    prefixText:
                                        '${CurrencyCatalog.symbolOf(activeCurrency)} ',
                                    helperText:
                                        'Recorded as a linked expense in $activeCurrency',
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),

                      // Live Transfer Summary Box
                      if (isTransfer &&
                          parsedSourceAmount != null &&
                          parsedSourceAmount.isPositive) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: palette.accent.withValues(
                              alpha: tokens.isDark ? 0.16 : 0.08,
                            ),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: palette.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Flexible(
                                    child: Text(
                                      'Total deducted from source',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    (parsedSourceAmount +
                                            (parsedFee != null &&
                                                    parsedFee.isPositive
                                                ? parsedFee
                                                : Money.zero(activeCurrency)))
                                        .format(),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: palette.accent,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (parsedFee != null && parsedFee.isPositive)
                                Text(
                                  '${parsedSourceAmount.format()} transfer + ${parsedFee.format()} fee',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: tokens.textSecondary,
                                  ),
                                ),
                              if (effectiveCreditAmount != null &&
                                  effectiveCreditAmount.isPositive)
                                Text(
                                  isLoanTransfer
                                      ? 'Credited to loan: ${effectiveCreditAmount.format()}'
                                      : 'Credited to destination: ${effectiveCreditAmount.format()}',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: tokens.textPrimary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],

                      // Optional loan split toggle
                      if (isLoanTransfer && destLoan != null) ...[
                        const SizedBox(height: 6),
                        SwitchListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: _customLoanSplit,
                          title: const Text(
                            'Customize Principal / Interest / Fee split',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            _customLoanSplit
                                ? 'Split must equal ${destLoan.currencyCode} credited amount'
                                : 'Defaults to 100% Principal reduction',
                            style: const TextStyle(fontSize: 10.5),
                          ),
                          onChanged: (v) {
                            setState(() {
                              _customLoanSplit = v;
                              if (v &&
                                  _loanPrincipalCtrl.text.trim().isEmpty &&
                                  effectiveCreditAmount != null &&
                                  effectiveCreditAmount.isPositive) {
                                _loanPrincipalCtrl.text = effectiveCreditAmount
                                    .toPlainString();
                              }
                            });
                          },
                        ),
                        if (_customLoanSplit) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _loanPrincipalCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText:
                                        'Principal (${destLoan.currencyCode})',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: TextField(
                                  controller: _loanInterestCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText:
                                        'Interest (${destLoan.currencyCode})',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _loanPenaltyCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText:
                                        'Penalty (${destLoan.currencyCode})',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: TextField(
                                  controller: _loanFeeCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText:
                                        'Loan fee (${destLoan.currencyCode})',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],

                      const SizedBox(height: 8),
                      TextField(
                        controller: _descCtrl,
                        decoration: InputDecoration(
                          labelText: isLoanTransfer
                              ? 'Description (optional for loan)'
                              : isTransfer
                              ? 'Description (e.g. Move to savings) *'
                              : 'Description *',
                        ),
                      ),
                      if (!isTransfer) ...[
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String?>(
                          initialValue: _categoryId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Category',
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('Uncategorized'),
                            ),
                            for (final c in cats)
                              DropdownMenuItem(
                                value: c.id,
                                child: Text(c.name),
                              ),
                          ],
                          onChanged: (v) => setState(() => _categoryId = v),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          if (snap.people.isNotEmpty)
                            Expanded(
                              child: DropdownButtonFormField<String?>(
                                initialValue: _personId,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Person',
                                ),
                                items: [
                                  const DropdownMenuItem(
                                    value: null,
                                    child: Text('Unspecified'),
                                  ),
                                  for (final p in snap.people.where(
                                    (x) => x.isActive,
                                  ))
                                    DropdownMenuItem(
                                      value: p.id,
                                      child: Text(p.name),
                                    ),
                                ],
                                onChanged: (v) => setState(() => _personId = v),
                              ),
                            ),
                          if (snap.people.isNotEmpty &&
                              snap.households.isNotEmpty)
                            const SizedBox(width: 8),
                          if (snap.households.isNotEmpty)
                            Expanded(
                              child: DropdownButtonFormField<String?>(
                                initialValue: _householdId,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Household',
                                ),
                                items: [
                                  const DropdownMenuItem(
                                    value: null,
                                    child: Text('None'),
                                  ),
                                  for (final h in snap.households)
                                    DropdownMenuItem(
                                      value: h.id,
                                      child: Text(h.name),
                                    ),
                                ],
                                onChanged: (v) =>
                                    setState(() => _householdId = v),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _notesCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                        ),
                      ),
                      if (_type == TransactionType.expense) ...[
                        const SizedBox(height: 8),
                        SwitchListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: _withItems,
                          title: const Text(
                            'Include itemised receipt lines',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: const Text(
                            'Linked to this single expense (never double-counted)',
                            style: TextStyle(fontSize: 10.5),
                          ),
                          onChanged: (v) => setState(() {
                            _withItems = v;
                            if (v && _itemRows.isEmpty) {
                              _itemRows.add(_ItemDraftRow());
                            }
                          }),
                        ),
                      ],
                    ],
                  ),
                ),

                if (_type == TransactionType.expense && _withItems) ...[
                  CompactSectionHeader(
                    title: 'Purchase Items (${_itemRows.length})',
                    trailing: TextButton.icon(
                      onPressed: () =>
                          setState(() => _itemRows.add(_ItemDraftRow())),
                      icon: const Icon(Icons.add, size: 15),
                      label: const Text('Add item'),
                    ),
                  ),
                  for (var i = 0; i < _itemRows.length; i++) ...[
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: palette.cardGradient,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: palette.border),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: _itemRows[i].nameCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Item name *',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                ),
                                onPressed: _itemRows.length == 1
                                    ? null
                                    : () => setState(() {
                                        _itemRows[i].dispose();
                                        _itemRows.removeAt(i);
                                      }),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _itemRows[i].qtyCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: const InputDecoration(
                                    labelText: 'Qty',
                                  ),
                                  onChanged: (_) =>
                                      _recalcTotalFromItems(activeCurrency),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: TextField(
                                  controller: _itemRows[i].unitCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Unit',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: _itemRows[i].priceCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText: 'Unit Price ($activeCurrency)',
                                  ),
                                  onChanged: (_) =>
                                      _recalcTotalFromItems(activeCurrency),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  CompactErrorState(message: _error!),
                ],
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accent,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(44),
                  ),
                  onPressed: _saving
                      ? null
                      : () => _submit(
                          activeCurrency: activeCurrency,
                          sourceAcc: sourceAcc,
                          destAcc: destAcc,
                          destLoan: destLoan,
                        ),
                  icon: Icon(
                    _saving ? Icons.hourglass_top : Icons.check_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _saving
                        ? 'Saving...'
                        : isLoanTransfer
                        ? 'Transfer to Loan'
                        : 'Save ${palette.label}',
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _recalcTotalFromItems(String currency) {
    var total = Money.zero(currency);
    for (final r in _itemRows) {
      final qty = ScaledDecimal.tryParse(r.qtyCtrl.text) ?? ScaledDecimal.zero;
      final unit = Money.tryParse(r.priceCtrl.text, currency);
      if (unit != null && qty.isPositive) {
        total += unit.multiplyByDecimal(qty);
      }
    }
    if (total.isPositive) {
      _amountCtrl.text = total.toPlainString();
    }
  }

  Future<void> _submit({
    required String activeCurrency,
    required AccountEntity? sourceAcc,
    required AccountEntity? destAcc,
    required LoanEntity? destLoan,
  }) async {
    final amount = Money.tryParse(_amountCtrl.text, activeCurrency);
    if (amount == null || !amount.isPositive) {
      setState(() => _error = 'Enter a valid amount greater than zero.');
      return;
    }

    // Transfer to Loan (same or cross-currency + optional fee)
    if (_type == TransactionType.transfer &&
        _transferTarget == _TransferTarget.loan) {
      if (sourceAcc == null) {
        setState(() => _error = 'Select the source account.');
        return;
      }
      if (destLoan == null) {
        setState(() => _error = 'Select an active loan to pay.');
        return;
      }
      final loanCurrency = destLoan.currencyCode;
      final isCross = sourceAcc.currencyCode != loanCurrency;
      final Money loanTotal;
      if (isCross) {
        final parsedDest = Money.tryParse(_destAmountCtrl.text, loanCurrency);
        if (parsedDest == null || !parsedDest.isPositive) {
          setState(
            () => _error =
                'Enter the exact amount credited to loan in $loanCurrency.',
          );
          return;
        }
        loanTotal = parsedDest;
      } else {
        loanTotal = amount;
      }

      Money? transferFee;
      if (_transferFeeCtrl.text.trim().isNotEmpty) {
        transferFee = Money.tryParse(
          _transferFeeCtrl.text,
          sourceAcc.currencyCode,
        );
        if (transferFee == null || transferFee.isNegative) {
          setState(
            () => _error = 'Enter a valid transfer fee (or leave blank).',
          );
          return;
        }
      }

      Money principalPart = loanTotal;
      Money interestPart = Money.zero(loanCurrency);
      Money penaltyPart = Money.zero(loanCurrency);
      Money feePart = Money.zero(loanCurrency);
      if (_customLoanSplit) {
        principalPart =
            Money.tryParse(_loanPrincipalCtrl.text, loanCurrency) ??
            Money.zero(loanCurrency);
        interestPart =
            Money.tryParse(_loanInterestCtrl.text, loanCurrency) ??
            Money.zero(loanCurrency);
        penaltyPart =
            Money.tryParse(_loanPenaltyCtrl.text, loanCurrency) ??
            Money.zero(loanCurrency);
        feePart =
            Money.tryParse(_loanFeeCtrl.text, loanCurrency) ??
            Money.zero(loanCurrency);
        if (!FinancialEngine.isRepaymentSplitValid(
          total: loanTotal,
          principal: principalPart,
          interest: interestPart,
          penalty: penaltyPart,
          fee: feePart,
        )) {
          setState(
            () => _error =
                'Principal + Interest + Penalty + Loan Fee must equal ${loanTotal.format()}.',
          );
          return;
        }
      }

      final combinedNotes = [
        if (_descCtrl.text.trim().isNotEmpty) _descCtrl.text.trim(),
        if (_notesCtrl.text.trim().isNotEmpty) _notesCtrl.text.trim(),
      ].join(' — ');

      setState(() {
        _saving = true;
        _error = null;
      });
      final res = await ref
          .read(smartMoneyRepositoryProvider)
          .recordLoanRepayment(
            loanId: destLoan.id,
            paymentAccountId: sourceAcc.id,
            paidAt: _date,
            total: loanTotal,
            principalPart: principalPart,
            interestPart: interestPart,
            penaltyPart: penaltyPart,
            feePart: feePart,
            notes: combinedNotes,
            idempotencyKey: _idempotencyKey,
            paymentAccountAmount: isCross ? amount : null,
            transferFee: transferFee != null && transferFee.isPositive
                ? transferFee
                : null,
          );
      if (!mounted) return;
      res.fold(
        onSuccess: (_) async {
          await ref.read(financialSnapshotProvider.notifier).refresh();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Loan transfer recorded and allocated.'),
              ),
            );
            context.pushReplacement('/wealth/loans/${destLoan.id}');
          }
        },
        onFailure: (f) => setState(() {
          _saving = false;
          _error = f.message;
        }),
      );
      return;
    }

    // Account-to-account Transfer (same or cross-currency + optional fee)
    Money? destAmount;
    Money? transferFee;
    if (_type == TransactionType.transfer) {
      if (sourceAcc == null || destAcc == null) {
        setState(() => _error = 'Choose both source and destination accounts.');
        return;
      }
      if (sourceAcc.currencyCode != destAcc.currencyCode) {
        destAmount = Money.tryParse(_destAmountCtrl.text, destAcc.currencyCode);
        if (destAmount == null || !destAmount.isPositive) {
          setState(
            () => _error =
                'Enter the exact amount received in ${destAcc.currencyCode}.',
          );
          return;
        }
      }
      if (_transferFeeCtrl.text.trim().isNotEmpty) {
        transferFee = Money.tryParse(
          _transferFeeCtrl.text,
          sourceAcc.currencyCode,
        );
        if (transferFee == null || transferFee.isNegative) {
          setState(
            () => _error = 'Enter a valid transfer fee (or leave blank).',
          );
          return;
        }
      }
    }

    final purchaseDrafts = <PurchaseItemDraft>[];
    if (_type == TransactionType.expense && _withItems) {
      for (final r in _itemRows) {
        final name = r.nameCtrl.text.trim();
        final qty = ScaledDecimal.tryParse(r.qtyCtrl.text);
        final price = Money.tryParse(r.priceCtrl.text, activeCurrency);
        if (name.isEmpty ||
            qty == null ||
            !qty.isPositive ||
            price == null ||
            !price.isPositive) {
          setState(
            () => _error =
                'Complete name, quantity, and unit price for all items.',
          );
          return;
        }
        purchaseDrafts.add(
          PurchaseItemDraft(
            name: name,
            quantity: qty,
            unit: r.unitCtrl.text.trim().isEmpty
                ? 'pcs'
                : r.unitCtrl.text.trim(),
            unitPrice: price,
            total: price.multiplyByDecimal(qty),
          ),
        );
      }
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final res = await ref
        .read(smartMoneyRepositoryProvider)
        .createTransaction(
          type: _type,
          amount: amount,
          occurredAt: _date,
          categoryId: _type == TransactionType.transfer ? null : _categoryId,
          sourceAccountId: _type == TransactionType.income
              ? null
              : _sourceAccountId,
          destinationAccountId: _type == TransactionType.expense
              ? null
              : _destAccountId,
          personId: _personId,
          householdId: _householdId,
          description: _descCtrl.text,
          notes: _notesCtrl.text,
          idempotencyKey: _idempotencyKey,
          purchaseItems: purchaseDrafts,
          destinationAmount: destAmount,
          transferFee: transferFee != null && transferFee.isPositive
              ? transferFee
              : null,
        );
    if (!mounted) return;
    res.fold(
      onSuccess: (_) async {
        await ref.read(financialSnapshotProvider.notifier).refresh();
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Saved to ledger.')));
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/transactions');
          }
        }
      },
      onFailure: (f) => setState(() {
        _saving = false;
        _error = f.message;
      }),
    );
  }
}

class _ItemDraftRow {
  final nameCtrl = TextEditingController();
  final qtyCtrl = TextEditingController(text: '1');
  final unitCtrl = TextEditingController(text: 'pcs');
  final priceCtrl = TextEditingController();

  void dispose() {
    nameCtrl.dispose();
    qtyCtrl.dispose();
    unitCtrl.dispose();
    priceCtrl.dispose();
  }
}
