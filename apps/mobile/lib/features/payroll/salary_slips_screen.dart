import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/pdf/pdf_generator.dart';
import '../../core/realtime/realtime_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/industrial_widgets.dart';

class SalarySlipsScreen extends ConsumerStatefulWidget {
  const SalarySlipsScreen({super.key});

  @override
  ConsumerState<SalarySlipsScreen> createState() => _SalarySlipsScreenState();
}

class _SalarySlipsScreenState extends ConsumerState<SalarySlipsScreen> {
  List<dynamic> _slips = [];
  List<dynamic> _workers = [];
  bool _loading = true;
  RealtimeSyncHandle? _syncHandle;

  @override
  void initState() {
    super.initState();
    _loadData();
    _syncHandle = subscribeToTables(['SalarySlip', 'Worker'], () {
      if (mounted) _loadData(silent: true);
    });
  }

  @override
  void dispose() {
    _syncHandle?.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final api = ref.read(apiClientProvider);
      final slipsRes = await api.get('/api/salary-slips');
      final workersRes = await api.get('/api/workers', query: {'status': 'ACTIVE'});
      if (mounted) {
        setState(() {
          _slips = slipsRes is List ? slipsRes : [];
          _workers = workersRes is List ? workersRes : [];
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

  Future<void> _markPaid(String slipId) async {
    try {
      final api = ref.read(apiClientProvider);
      await api.patch('/api/salary-slips/$slipId', data: {
        'paymentStatus': 'PAID',
        'paymentDate': DateFormat('yyyy-MM-dd').format(DateTime.now()),
        'paymentMode': 'BANK_TRANSFER',
      });
      _loadData(silent: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Marked as PAID')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  void _showGenerateSheet() {
    if (_workers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No active workers found')));
      return;
    }

    String selectedWorkerId = _workers.first['id'].toString();
    int month = DateTime.now().month;
    int year = DateTime.now().year;
    final presentCtrl = TextEditingController(text: '26');
    final absentCtrl = TextEditingController(text: '0');
    final otHoursCtrl = TextEditingController(text: '0');
    final basicCtrl = TextEditingController(text: (_workers.first['basicSalary'] ?? 15000).toString());
    final otAmtCtrl = TextEditingController(text: '0');
    final allowCtrl = TextEditingController(text: '0');
    final bonusCtrl = TextEditingController(text: '0');
    final deductCtrl = TextEditingController(text: '0');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Generate Salary Slip', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: selectedWorkerId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Employee'),
                  items: _workers
                      .map((w) => DropdownMenuItem(
                            value: w['id'].toString(),
                            child: Text('${w['name']} (${w['designation']})', overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    final w = _workers.firstWhere((e) => e['id'].toString() == v);
                    setModal(() {
                      selectedWorkerId = v;
                      basicCtrl.text = (w['basicSalary'] ?? 0).toString();
                    });
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: month,
                        decoration: const InputDecoration(labelText: 'Month'),
                        items: List.generate(
                          12,
                          (i) => DropdownMenuItem(
                            value: i + 1,
                            child: Text(DateFormat('MMM').format(DateTime(2026, i + 1))),
                          ),
                        ),
                        onChanged: (v) => setModal(() => month = v ?? month),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        initialValue: year.toString(),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Year'),
                        onChanged: (v) => year = int.tryParse(v) ?? year,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: presentCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Present Days'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: absentCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Absent Days'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: otHoursCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'OT Hrs'))),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: basicCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Basic (₹)'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: otAmtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'OT Pay (₹)'))),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: allowCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Allowances (₹)'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: bonusCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Bonus (₹)'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: deductCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Deductions (₹)'))),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    final basic = double.tryParse(basicCtrl.text) ?? 0;
                    final otAmt = double.tryParse(otAmtCtrl.text) ?? 0;
                    final allow = double.tryParse(allowCtrl.text) ?? 0;
                    final bonus = double.tryParse(bonusCtrl.text) ?? 0;
                    final deduct = double.tryParse(deductCtrl.text) ?? 0;
                    final netPay = (basic + otAmt + allow + bonus - deduct).clamp(0, double.infinity);

                    try {
                      final api = ref.read(apiClientProvider);
                      await api.post('/api/salary-slips', data: {
                        'workerId': selectedWorkerId,
                        'month': month,
                        'year': year,
                        'daysPresent': double.tryParse(presentCtrl.text) ?? 0,
                        'daysAbsent': double.tryParse(absentCtrl.text) ?? 0,
                        'overtimeHours': double.tryParse(otHoursCtrl.text) ?? 0,
                        'basicSalary': basic,
                        'overtimeAmount': otAmt,
                        'allowances': allow,
                        'bonus': bonus,
                        'deductions': deduct,
                        'netPay': netPay,
                        'paymentStatus': 'UNPAID',
                      });
                      if (ctx.mounted) Navigator.pop(ctx);
                      _loadData(silent: true);
                    } catch (e) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
                      }
                    }
                  },
                  child: const Text('Generate & Save Slip'),
                ),
              ],
            ),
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

    return Scaffold(
      appBar: AppBar(title: Text(s.salarySlips)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showGenerateSheet,
        icon: const Icon(Icons.add),
        label: Text(s.newSlip),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _slips.isEmpty
              ? EmptyStateView(
                  icon: Icons.receipt_long_outlined,
                  title: 'No salary slips generated',
                  subtitle: 'Tap New Slip to calculate and issue monthly payroll.',
                  action: FilledButton(onPressed: _showGenerateSheet, child: const Text('Generate Salary Slip')),
                )
              : RefreshIndicator(
                  onRefresh: () => _loadData(),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                    itemCount: _slips.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (ctx, i) {
                      final slip = _slips[i] as Map<String, dynamic>;
                      final worker = slip['worker'] as Map<String, dynamic>? ?? {};
                      final isPaid = slip['paymentStatus'] == 'PAID';
                      final netPay = num.tryParse(slip['netPay']?.toString() ?? '0') ?? 0;
                      final month = int.tryParse(slip['month']?.toString() ?? '1') ?? 1;
                      final year = int.tryParse(slip['year']?.toString() ?? '2026') ?? 2026;
                      final period = DateFormat('MMM yyyy').format(DateTime(year, month));

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      worker['name']?.toString() ?? 'Worker',
                                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                                    ),
                                  ),
                                  StatusBadge(
                                    label: slip['paymentStatus']?.toString() ?? 'UNPAID',
                                    color: isPaid ? AppColors.success : AppColors.amber,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${slip['slipNumber'] ?? ''} • $period • ${slip['daysPresent'] ?? 0}d present',
                                style: TextStyle(fontSize: 12, color: muted),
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
                                        Formatters.inr(netPay),
                                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      if (!isPaid)
                                        TextButton(
                                          onPressed: () => _markPaid(slip['id'].toString()),
                                          child: Text(s.markPaid, style: const TextStyle(fontSize: 12)),
                                        ),
                                      IconButton(
                                        tooltip: 'Preview PDF',
                                        icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                                        onPressed: () async {
                                          final bytes = await PdfGenerator.buildSalarySlipPdf(slip);
                                          await PdfGenerator.previewAndShare(bytes, '${slip['slipNumber'] ?? 'slip'}.pdf');
                                        },
                                      ),
                                      IconButton(
                                        tooltip: 'Share PDF',
                                        icon: const Icon(Icons.share_outlined, size: 20),
                                        onPressed: () async {
                                          final bytes = await PdfGenerator.buildSalarySlipPdf(slip);
                                          await PdfGenerator.shareDirect(bytes, '${slip['slipNumber'] ?? 'slip'}.pdf');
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
    );
  }
}
