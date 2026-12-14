import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/industrial_widgets.dart';

class CreateInvoiceScreen extends ConsumerStatefulWidget {
  const CreateInvoiceScreen({super.key});

  @override
  ConsumerState<CreateInvoiceScreen> createState() => _CreateInvoiceScreenState();
}

class _CreateInvoiceScreenState extends ConsumerState<CreateInvoiceScreen> {
  List<dynamic> _customers = [];
  List<dynamic> _products = [];
  String? _selectedCustomerId;
  DateTime _invoiceDate = DateTime.now();
  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));
  String _status = 'FINAL';
  final _notesCtrl = TextEditingController();
  final _termsCtrl = TextEditingController(
    text: '1. Interest @ 18% p.a. will be charged for delayed payment beyond 30 days.\n2. Any dispute subject to local jurisdiction only.',
  );

  final List<_LineItem> _items = [
    _LineItem(description: '', qty: 1, unit: 'Nos', rate: 0, discount: 0, gstPercent: 18),
  ];

  bool _loading = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadRefs();
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    _termsCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadRefs() async {
    try {
      final api = ref.read(apiClientProvider);
      final results = await Future.wait([
        api.get('/api/customers'),
        api.get('/api/products'),
      ]);
      if (!mounted) return;
      final custs = results[0] is List ? results[0] as List : [];
      final prods = results[1] is List ? results[1] as List : [];
      setState(() {
        _customers = custs;
        _products = prods;
        if (custs.isNotEmpty) _selectedCustomerId = custs.first['id'].toString();
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Map<String, dynamic>? get _selectedCustomer {
    if (_selectedCustomerId == null) return null;
    try {
      return _customers.firstWhere((c) => c['id'].toString() == _selectedCustomerId) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  bool get _isIntraState {
    final st = (_selectedCustomer?['state'] ?? 'Karnataka').toString().trim().toLowerCase();
    return st == 'karnataka' || st.isEmpty;
  }

  _InvoiceTotals _computeTotals() {
    double subTotal = 0;
    double discountTotal = 0;
    double cgstTotal = 0;
    double sgstTotal = 0;
    double igstTotal = 0;
    final intra = _isIntraState;

    for (final it in _items) {
      final base = it.qty * it.rate;
      final taxable = (base - it.discount).clamp(0, double.infinity);
      final tax = taxable * (it.gstPercent / 100.0);
      subTotal += base;
      discountTotal += it.discount;
      if (intra) {
        cgstTotal += tax / 2;
        sgstTotal += tax / 2;
      } else {
        igstTotal += tax;
      }
    }
    final grandTotal = (subTotal - discountTotal) + cgstTotal + sgstTotal + igstTotal;
    return _InvoiceTotals(
      subTotal: subTotal,
      discountTotal: discountTotal,
      cgstTotal: cgstTotal,
      sgstTotal: sgstTotal,
      igstTotal: igstTotal,
      grandTotal: grandTotal,
    );
  }

  void _showAddCustomerSheet() {
    final nameCtrl = TextEditingController();
    final gstinCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final stateCtrl = TextEditingController(text: 'Karnataka');
    final addrCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Add Customer', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Customer / Company Name *')),
              const SizedBox(height: 10),
              TextField(controller: gstinCtrl, decoration: const InputDecoration(labelText: 'GSTIN (Optional)')),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone'))),
                  const SizedBox(width: 10),
                  Expanded(child: TextField(controller: stateCtrl, decoration: const InputDecoration(labelText: 'State *'))),
                ],
              ),
              const SizedBox(height: 10),
              TextField(controller: addrCtrl, decoration: const InputDecoration(labelText: 'Address')),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) return;
                  try {
                    final created = await ref.read(apiClientProvider).post('/api/customers', data: {
                      'name': nameCtrl.text.trim(),
                      'gstin': gstinCtrl.text.trim(),
                      'phone': phoneCtrl.text.trim(),
                      'state': stateCtrl.text.trim().isEmpty ? 'Karnataka' : stateCtrl.text.trim(),
                      'address': addrCtrl.text.trim(),
                    });
                    if (ctx.mounted) Navigator.pop(ctx);
                    await _loadRefs();
                    if (created is Map && created['id'] != null && mounted) {
                      setState(() => _selectedCustomerId = created['id'].toString());
                    }
                  } catch (e) {
                    if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                },
                child: const Text('Save Customer'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submitInvoice() async {
    if (_selectedCustomerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a customer')));
      return;
    }
    final validItems = _items.where((i) => i.description.trim().isNotEmpty && i.qty > 0).toList();
    if (validItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add at least one item with description')));
      return;
    }

    setState(() => _submitting = true);
    try {
      final totals = _computeTotals();
      final intra = _isIntraState;
      final itemPayloads = validItems.map((it) {
        final taxable = (it.qty * it.rate - it.discount).clamp(0, double.infinity);
        final tax = taxable * (it.gstPercent / 100.0);
        return {
          if (it.productId != null) 'productId': it.productId,
          'description': it.description.trim(),
          'qty': it.qty,
          'unit': it.unit,
          'rate': it.rate,
          'discount': it.discount,
          'gstPercent': it.gstPercent,
          'cgst': intra ? double.parse((tax / 2).toStringAsFixed(2)) : 0,
          'sgst': intra ? double.parse((tax / 2).toStringAsFixed(2)) : 0,
          'igst': intra ? 0 : double.parse(tax.toStringAsFixed(2)),
          'amount': double.parse((taxable + tax).toStringAsFixed(2)),
        };
      }).toList();

      await ref.read(apiClientProvider).post('/api/invoices', data: {
        'customerId': _selectedCustomerId,
        'invoiceDate': DateFormat('yyyy-MM-dd').format(_invoiceDate),
        'dueDate': DateFormat('yyyy-MM-dd').format(_dueDate),
        'subTotal': double.parse(totals.subTotal.toStringAsFixed(2)),
        'discountTotal': double.parse(totals.discountTotal.toStringAsFixed(2)),
        'cgstTotal': double.parse(totals.cgstTotal.toStringAsFixed(2)),
        'sgstTotal': double.parse(totals.sgstTotal.toStringAsFixed(2)),
        'igstTotal': double.parse(totals.igstTotal.toStringAsFixed(2)),
        'grandTotal': double.parse(totals.grandTotal.toStringAsFixed(2)),
        'amountInWords': 'INR ${totals.grandTotal.toStringAsFixed(2)} Only',
        'notes': _notesCtrl.text.trim(),
        'terms': _termsCtrl.text.trim(),
        'status': _status,
        'items': itemPayloads,
      });

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invoice generated & synced!')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final totals = _computeTotals();

    return Scaffold(
      appBar: AppBar(title: const Text('Create GST Invoice')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
              children: [
                // Customer Selection
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Customer Details', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                            TextButton.icon(
                              onPressed: _showAddCustomerSheet,
                              icon: const Icon(Icons.person_add_alt_1_outlined, size: 16),
                              label: const Text('New Customer', style: TextStyle(fontSize: 12.5)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedCustomerId,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Select Customer'),
                          items: _customers
                              .map((c) => DropdownMenuItem(
                                    value: c['id'].toString(),
                                    child: Text('${c['name']} (${c['state'] ?? 'Karnataka'})', overflow: TextOverflow.ellipsis),
                                  ))
                              .toList(),
                          onChanged: (v) => setState(() => _selectedCustomerId = v),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            StatusBadge(
                              label: _isIntraState ? 'Intra-State (CGST + SGST)' : 'Inter-State (IGST)',
                              color: _isIntraState ? AppColors.success : AppColors.amber,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  final d = await showDatePicker(
                                    context: context,
                                    initialDate: _invoiceDate,
                                    firstDate: DateTime(2024),
                                    lastDate: DateTime(2030),
                                  );
                                  if (d != null) setState(() => _invoiceDate = d);
                                },
                                child: InputDecorator(
                                  decoration: const InputDecoration(labelText: 'Invoice Date', isDense: true),
                                  child: Text(DateFormat('dd MMM yyyy').format(_invoiceDate)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: _status,
                                decoration: const InputDecoration(labelText: 'Status', isDense: true),
                                items: const [
                                  DropdownMenuItem(value: 'FINAL', child: Text('FINAL')),
                                  DropdownMenuItem(value: 'DRAFT', child: Text('DRAFT')),
                                ],
                                onChanged: (v) => setState(() => _status = v ?? 'FINAL'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Line Items Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Line Items (${_items.length})', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          _items.add(_LineItem(description: '', qty: 1, unit: 'Nos', rate: 0, discount: 0, gstPercent: 18));
                        });
                      },
                      icon: const Icon(Icons.add, size: 17),
                      label: const Text('Add Item'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                ...List.generate(_items.length, (idx) {
                  final it = _items[idx];
                  final taxable = (it.qty * it.rate - it.discount).clamp(0, double.infinity);
                  final lineTotal = taxable + (taxable * (it.gstPercent / 100.0));

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Item #${idx + 1}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                                if (_items.length > 1)
                                  IconButton(
                                    onPressed: () => setState(() => _items.removeAt(idx)),
                                    icon: const Icon(Icons.delete_outline, color: AppColors.danger, size: 20),
                                    visualDensity: VisualDensity.compact,
                                  ),
                              ],
                            ),
                            if (_products.isNotEmpty) ...[
                              DropdownButtonFormField<String?>(
                                initialValue: it.productId,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Pick from Catalog (or type manually below)',
                                  isDense: true,
                                ),
                                items: [
                                  const DropdownMenuItem(value: null, child: Text('Custom / Manual Item')),
                                  ..._products.map((p) => DropdownMenuItem(
                                        value: p['id'].toString(),
                                        child: Text('${p['name']} (${Formatters.inr(num.tryParse(p['price']?.toString() ?? '0') ?? 0)})',
                                            overflow: TextOverflow.ellipsis),
                                      )),
                                ],
                                onChanged: (pid) {
                                  setState(() {
                                    it.productId = pid;
                                    if (pid != null) {
                                      final p = _products.firstWhere((e) => e['id'].toString() == pid);
                                      it.description = p['name']?.toString() ?? '';
                                      it.unit = p['unit']?.toString() ?? 'Nos';
                                      it.rate = (num.tryParse(p['price']?.toString() ?? '0') ?? 0).toDouble();
                                      it.gstPercent = (num.tryParse(p['gstPercent']?.toString() ?? '18') ?? 18).toDouble();
                                    }
                                  });
                                },
                              ),
                              const SizedBox(height: 10),
                            ],
                            TextFormField(
                              key: ValueKey('desc_${idx}_${it.productId ?? 'manual'}'),
                              initialValue: it.description,
                              decoration: const InputDecoration(labelText: 'Item / Service Description *', isDense: true),
                              onChanged: (v) => it.description = v,
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    initialValue: it.qty.toString(),
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(labelText: 'Qty', isDense: true),
                                    onChanged: (v) => setState(() => it.qty = double.tryParse(v) ?? 1),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextFormField(
                                    key: ValueKey('unit_${idx}_${it.productId ?? 'manual'}'),
                                    initialValue: it.unit,
                                    decoration: const InputDecoration(labelText: 'Unit', isDense: true),
                                    onChanged: (v) => it.unit = v,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 2,
                                  child: TextFormField(
                                    key: ValueKey('rate_${idx}_${it.productId ?? 'manual'}'),
                                    initialValue: it.rate.toString(),
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(labelText: 'Rate (₹)', isDense: true),
                                    onChanged: (v) => setState(() => it.rate = double.tryParse(v) ?? 0),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    initialValue: it.discount.toString(),
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(labelText: 'Discount (₹)', isDense: true),
                                    onChanged: (v) => setState(() => it.discount = double.tryParse(v) ?? 0),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: DropdownButtonFormField<double>(
                                    initialValue: [0.0, 5.0, 12.0, 18.0, 28.0].contains(it.gstPercent) ? it.gstPercent : 18.0,
                                    decoration: const InputDecoration(labelText: 'GST %', isDense: true),
                                    items: const [0.0, 5.0, 12.0, 18.0, 28.0]
                                        .map((g) => DropdownMenuItem(value: g, child: Text('${g.toInt()}%')))
                                        .toList(),
                                    onChanged: (v) => setState(() => it.gstPercent = v ?? 18.0),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text('Line Total', style: TextStyle(fontSize: 11, color: muted)),
                                    Text(Formatters.inr(lineTotal), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),

                // Live GST Tax Summary Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Tax & Total Summary', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 10),
                        _SumRow(label: 'Sub Total', val: Formatters.inr(totals.subTotal)),
                        if (totals.discountTotal > 0)
                          _SumRow(label: 'Discount', val: '- ${Formatters.inr(totals.discountTotal)}'),
                        if (totals.cgstTotal > 0) _SumRow(label: 'CGST', val: Formatters.inr(totals.cgstTotal)),
                        if (totals.sgstTotal > 0) _SumRow(label: 'SGST', val: Formatters.inr(totals.sgstTotal)),
                        if (totals.igstTotal > 0) _SumRow(label: 'IGST', val: Formatters.inr(totals.igstTotal)),
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Grand Total', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                            Text(
                              Formatters.inr(totals.grandTotal),
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                TextField(
                  controller: _notesCtrl,
                  decoration: const InputDecoration(labelText: 'Notes (Optional)'),
                  maxLines: 2,
                ),
                const SizedBox(height: 18),

                FilledButton.icon(
                  onPressed: _submitting ? null : _submitInvoice,
                  icon: _submitting
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check_circle_outline),
                  label: const Text('Generate & Save Invoice'),
                ),
              ],
            ),
    );
  }
}

class _LineItem {
  String? productId;
  String description;
  double qty;
  String unit;
  double rate;
  double discount;
  double gstPercent;

  _LineItem({
    required this.description,
    required this.qty,
    required this.unit,
    required this.rate,
    required this.discount,
    required this.gstPercent,
  });
}

class _InvoiceTotals {
  final double subTotal;
  final double discountTotal;
  final double cgstTotal;
  final double sgstTotal;
  final double igstTotal;
  final double grandTotal;

  _InvoiceTotals({
    required this.subTotal,
    required this.discountTotal,
    required this.cgstTotal,
    required this.sgstTotal,
    required this.igstTotal,
    required this.grandTotal,
  });
}

class _SumRow extends StatelessWidget {
  final String label;
  final String val;

  const _SumRow({required this.label, required this.val});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13.5, color: muted)),
          Text(val, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
