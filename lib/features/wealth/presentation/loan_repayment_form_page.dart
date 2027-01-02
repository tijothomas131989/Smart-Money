import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../app/shell/smart_money_shell.dart';
import '../../../core/design_system/components/compact_components.dart';
import '../../../core/finance/domain_models.dart';
import '../../../core/finance/financial_engine.dart';
import '../../../core/finance/money.dart';

class LoanRepaymentFormPage extends ConsumerStatefulWidget {
  const LoanRepaymentFormPage({super.key, this.initialLoanId});
  final String? initialLoanId;

  @override
  ConsumerState<LoanRepaymentFormPage> createState() =>
      _LoanRepaymentFormPageState();
}

class _LoanRepaymentFormPageState extends ConsumerState<LoanRepaymentFormPage> {
  String? _loanId;
  String? _accountId;
  DateTime _date = DateTime.now();
  final _principalCtrl = TextEditingController();
  final _interestCtrl = TextEditingController(text: '0');
  final _penaltyCtrl = TextEditingController(text: '0');
  final _feeCtrl = TextEditingController(text: '0');
  final _sourceAmountCtrl = TextEditingController();
  final _transferFeeCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _saving = false;
  String? _error;
  late final String _idempotencyKey;

  @override
  void initState() {
    super.initState();
    _loanId = widget.initialLoanId;
    _idempotencyKey = const Uuid().v4();
  }

  @override
  void dispose() {
    _principalCtrl.dispose();
    _interestCtrl.dispose();
    _penaltyCtrl.dispose();
    _feeCtrl.dispose();
    _sourceAmountCtrl.dispose();
    _transferFeeCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapAsync = ref.watch(financialSnapshotProvider);

    return GradientScaffoldBody(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: const SmartMoneySecondaryAppBar(title: 'Record Loan Repayment'),
        body: snapAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: CompactErrorState(message: '$e')),
          data: (snap) {
            final activeLoans = snap.loans
                .where((l) => l.status == LoanStatus.active)
                .toList();
            if (activeLoans.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: CompactEmptyState(
                    icon: Icons.account_balance_outlined,
                    title: 'No active loans',
                    message:
                        'Create a loan first before recording a repayment.',
                    actionLabel: 'Add Loan',
                    onAction: () => context.pushReplacement('/forms/loan'),
                  ),
                ),
              );
            }
            _loanId ??= activeLoans.first.id;
            final loan = activeLoans.firstWhere(
              (l) => l.id == _loanId,
              orElse: () => activeLoans.first,
            );
            final code = loan.currencyCode;
            final allActiveAccounts = snap.accounts
                .where((a) => a.status == AccountStatus.active)
                .toList();
            final selectedAccount = allActiveAccounts
                .where((a) => a.id == _accountId)
                .firstOrNull;
            final isCrossCurrency =
                selectedAccount != null && selectedAccount.currencyCode != code;
            final srcCode = selectedAccount?.currencyCode ?? code;

            final p =
                Money.tryParse(_principalCtrl.text, code) ?? Money.zero(code);
            final i =
                Money.tryParse(_interestCtrl.text, code) ?? Money.zero(code);
            final pen =
                Money.tryParse(_penaltyCtrl.text, code) ?? Money.zero(code);
            final fee = Money.tryParse(_feeCtrl.text, code) ?? Money.zero(code);
            final total = p + i + pen + fee;

            final fxHint = (isCrossCurrency && total.isPositive)
                ? FinancialEngine.tryConvert(
                    amount: total,
                    targetCurrency: srcCode,
                    rates: snap.exchangeRates,
                  )
                : null;

            return ListView(
              padding: const EdgeInsets.all(10),
              children: [
                CompactPanel(
                  child: Column(
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: loan.id,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Loan *'),
                        items: activeLoans
                            .map(
                              (l) => DropdownMenuItem(
                                value: l.id,
                                child: Text('${l.name} (${l.currencyCode})'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() {
                          _loanId = v;
                          _sourceAmountCtrl.clear();
                        }),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String?>(
                        initialValue:
                            allActiveAccounts.any((a) => a.id == _accountId)
                            ? _accountId
                            : null,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Paid from account (any currency)',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('Track on loan only'),
                          ),
                          for (final a in allActiveAccounts)
                            DropdownMenuItem(
                              value: a.id,
                              child: Text('${a.name} (${a.currencyCode})'),
                            ),
                        ],
                        onChanged: (v) => setState(() {
                          _accountId = v;
                          _sourceAmountCtrl.clear();
                          _transferFeeCtrl.clear();
                        }),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _principalCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: 'Principal ($code)',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _interestCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: 'Interest ($code)',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _penaltyCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: 'Penalty ($code)',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _feeCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: 'Loan Fees ($code)',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                      if (isCrossCurrency) ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: _sourceAmountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText:
                                'Amount deducted from ${selectedAccount.name} ($srcCode) *',
                            prefixText: '${CurrencyCatalog.symbolOf(srcCode)} ',
                            suffix: fxHint != null
                                ? InkWell(
                                    onTap: () => setState(() {
                                      _sourceAmountCtrl.text = fxHint.converted
                                          .toPlainString();
                                    }),
                                    child: Text(
                                      'Use ~${fxHint.converted.toPlainString()}',
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      ],
                      if (selectedAccount != null) ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: _transferFeeCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Transfer fee ($srcCode, optional)',
                            prefixText: '${CurrencyCatalog.symbolOf(srcCode)} ',
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _date,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) setState(() => _date = picked);
                        },
                        icon: const Icon(Icons.calendar_today, size: 14),
                        label: Text(
                          'Payment date: ${DateFormat('dd MMM yyyy').format(_date)}',
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _notesCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                CompactPanel(
                  useSelectedGradient: true,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: Text(
                          'Total Repayment (P + I + Pen + Fee)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        total.format(),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  CompactErrorState(message: _error!),
                ],
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _saving
                      ? null
                      : () => _submit(
                          loan.id,
                          code,
                          p,
                          i,
                          pen,
                          fee,
                          total,
                          selectedAccount,
                        ),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(_saving ? 'Saving...' : 'Record Repayment'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _submit(
    String loanId,
    String code,
    Money p,
    Money i,
    Money pen,
    Money fee,
    Money total,
    AccountEntity? selectedAccount,
  ) async {
    if (!total.isPositive) {
      setState(() => _error = 'Total repayment must be greater than zero.');
      return;
    }

    Money? paymentAccountAmount;
    Money? transferFee;
    if (selectedAccount != null) {
      final srcCode = selectedAccount.currencyCode;
      if (srcCode != code) {
        paymentAccountAmount = Money.tryParse(_sourceAmountCtrl.text, srcCode);
        if (paymentAccountAmount == null || !paymentAccountAmount.isPositive) {
          setState(
            () => _error =
                'Enter the exact amount deducted from ${selectedAccount.name} ($srcCode).',
          );
          return;
        }
      }
      if (_transferFeeCtrl.text.trim().isNotEmpty) {
        transferFee = Money.tryParse(_transferFeeCtrl.text, srcCode);
        if (transferFee == null || transferFee.isNegative) {
          setState(
            () => _error = 'Enter a valid transfer fee (or leave blank).',
          );
          return;
        }
      }
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final res = await ref
        .read(smartMoneyRepositoryProvider)
        .recordLoanRepayment(
          loanId: loanId,
          paymentAccountId: _accountId,
          paidAt: _date,
          total: total,
          principalPart: p,
          interestPart: i,
          penaltyPart: pen,
          feePart: fee,
          notes: _notesCtrl.text,
          idempotencyKey: _idempotencyKey,
          paymentAccountAmount: paymentAccountAmount,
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
              content: Text('Loan repayment allocated and saved.'),
            ),
          );
          context.pushReplacement('/wealth/loans/$loanId');
        }
      },
      onFailure: (f) => setState(() {
        _saving = false;
        _error = f.message;
      }),
    );
  }
}
