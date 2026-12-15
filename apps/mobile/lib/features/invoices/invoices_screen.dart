import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/pdf/pdf_generator.dart';
import '../../core/realtime/realtime_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/industrial_widgets.dart';

class InvoicesScreen extends ConsumerStatefulWidget {
  const InvoicesScreen({super.key});

  @override
  ConsumerState<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends ConsumerState<InvoicesScreen> {
  List<dynamic> _invoices = [];
  String _search = '';
  String _statusFilter = 'ALL';
  bool _loading = true;
  RealtimeSyncHandle? _syncHandle;

  @override
  void initState() {
    super.initState();
    _load();
    _syncHandle = subscribeToTables(['Invoice', 'Payment'], () {
      if (mounted) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _syncHandle?.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final res = await ref.read(apiClientProvider).get('/api/invoices');
      if (mounted) {
        setState(() {
          _invoices = res is List ? res : [];
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  void _showPaymentSheet(Map<String, dynamic> inv) {
    final amtCtrl = TextEditingController(text: (inv['grandTotal'] ?? 0).toString());
    String mode = 'BANK_TRANSFER';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Record Payment • ${inv['invoiceNumber']}',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              TextField(controller: amtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount Received (₹)')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: mode,
                decoration: const InputDecoration(labelText: 'Payment Mode'),
                items: const [
                  DropdownMenuItem(value: 'BANK_TRANSFER', child: Text('BANK TRANSFER')),
                  DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                  DropdownMenuItem(value: 'CASH', child: Text('CASH')),
                  DropdownMenuItem(value: 'CHEQUE', child: Text('CHEQUE')),
                ],
                onChanged: (v) => setModal(() => mode = v ?? 'BANK_TRANSFER'),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  try {
                    await ref.read(apiClientProvider).post('/api/payments', data: {
                      'invoiceId': inv['id'],
                      'amount': double.tryParse(amtCtrl.text) ?? 0,
                      'mode': mode,
                      'paymentDate': DateFormat('yyyy-MM-dd').format(DateTime.now()),
                    });
                    if (ctx.mounted) Navigator.pop(ctx);
                    _load(silent: true);
                  } catch (e) {
                    if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                },
                child: const Text('Save Payment'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(ref.watch(localeProvider));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    final filtered = _invoices.where((inv) {
      if (_statusFilter != 'ALL' && inv['paymentStatus'] != _statusFilter) return false;
      if (_search.trim().isNotEmpty) {
        final q = _search.toLowerCase();
        final numMatch = inv['invoiceNumber']?.toString().toLowerCase().contains(q) ?? false;
        final custMatch = inv['customer']?['name']?.toString().toLowerCase().contains(q) ?? false;
        return numMatch || custMatch;
      }
      return true;
    }).toList();

    double totalBilled = 0;
    int unpaidCount = 0;
    for (final inv in _invoices) {
      if (inv['status'] != 'CANCELLED') {
        totalBilled += (num.tryParse(inv['grandTotal']?.toString() ?? '0') ?? 0).toDouble();
        if (inv['paymentStatus'] != 'PAID') unpaidCount++;
      }
    }

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final created = await context.push('/invoices/create');
          if (created == true) _load(silent: true);
        },
        icon: const Icon(Icons.add),
        label: Text(s.createInvoice),
      ),
      body: Column(
        children: [
          // Top Summary & Filter Bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: Theme.of(context).cardTheme.color,
              border: Border(bottom: BorderSide(color: border)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.primaryDark.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.totalBilled, style: TextStyle(fontSize: 11.5, color: muted, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text(Formatters.inr(totalBilled), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.amber.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.pendingSettlement, style: TextStyle(fontSize: 11.5, color: muted, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text('$unpaidCount ${s.navInvoices}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.amber)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                VisualHelpBanner(
                  imagePath: 'assets/images/onboarding_payroll.jpg',
                  title: s.guideInvoicesTitle,
                  description: s.guideInvoicesDesc,
                  accentColor: AppColors.amber,
                  prefKey: 'invoices',
                  showGuideLabel: s.showGuide,
                ),
                const SizedBox(height: 10),
                TextField(
                  onChanged: (v) => setState(() => _search = v),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: s.searchInvoices,
                    prefixIcon: const Icon(Icons.search, size: 18),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: ['ALL', 'UNPAID', 'PARTIAL', 'PAID'].map((st) {
                      final sel = _statusFilter == st;
                      final label = st == 'ALL'
                          ? s.t('ALL', 'सभी')
                          : st == 'UNPAID'
                              ? s.t('UNPAID', 'बकाया')
                              : st == 'PARTIAL'
                                  ? s.t('PARTIAL', 'आंशिक')
                                  : s.t('PAID', 'भुगतान');
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(label, style: const TextStyle(fontSize: 12)),
                          selected: sel,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setState(() => _statusFilter = st),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? EmptyStateView(
                        icon: Icons.receipt_long_outlined,
                        title: 'No invoices found',
                        subtitle: 'Tap Create Invoice to generate a GST Tax Invoice.',
                        action: FilledButton(
                          onPressed: () async {
                            final created = await context.push('/invoices/create');
                            if (created == true) _load(silent: true);
                          },
                          child: const Text('Create Invoice'),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () => _load(),
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (ctx, i) {
                            final inv = filtered[i] as Map<String, dynamic>;
                            final status = inv['paymentStatus']?.toString() ?? 'UNPAID';
                            final color = status == 'PAID'
                                ? AppColors.success
                                : (status == 'PARTIAL' ? AppColors.amber : AppColors.danger);
                            final dt = inv['invoiceDate'] != null
                                ? DateFormat('dd MMM yyyy').format(DateTime.parse(inv['invoiceDate'].toString()))
                                : '';

                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            inv['invoiceNumber']?.toString() ?? 'INV',
                                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        StatusBadge(label: status, color: color),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${inv['customer']?['name'] ?? 'Customer'} • $dt',
                                      style: TextStyle(fontSize: 13, color: muted),
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: FittedBox(
                                            alignment: Alignment.centerLeft,
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              Formatters.inr(num.tryParse(inv['grandTotal']?.toString() ?? '0') ?? 0),
                                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                                            ),
                                          ),
                                        ),
                                        Row(
                                          children: [
                                            if (status != 'PAID')
                                              TextButton(
                                                onPressed: () => _showPaymentSheet(inv),
                                                child: Text(s.pay, style: const TextStyle(fontSize: 12.5)),
                                              ),
                                            IconButton(
                                              tooltip: 'Preview PDF',
                                              icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                                              onPressed: () async {
                                                final bytes = await PdfGenerator.buildInvoicePdf(inv);
                                                await PdfGenerator.previewAndShare(bytes, '${inv['invoiceNumber'] ?? 'invoice'}.pdf');
                                              },
                                            ),
                                            IconButton(
                                              tooltip: 'Share PDF',
                                              icon: const Icon(Icons.share_outlined, size: 20),
                                              onPressed: () async {
                                                final bytes = await PdfGenerator.buildInvoicePdf(inv);
                                                await PdfGenerator.shareDirect(bytes, '${inv['invoiceNumber'] ?? 'invoice'}.pdf');
                                              },
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
