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

  // Filters
  String _statusFilter = 'ALL'; // ALL | PAID | UNPAID
  int? _monthFilter;
  int? _yearFilter;
  String? _workerFilterId;
  String _sortBy = 'NEWEST'; // NEWEST | HIGH_PAY | LOW_PAY | NAME

  bool get _hasActiveFilters =>
      _statusFilter != 'ALL' || _monthFilter != null || _yearFilter != null || _workerFilterId != null || _sortBy != 'NEWEST';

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

  void _showGenerateSheet(AppStrings s) {
    if (_workers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.t('No active employees found', 'कोई सक्रिय कर्मचारी नहीं मिला'))),
      );
      return;
    }

    String selectedWorkerId = _workers.first['id'].toString();
    int month = DateTime.now().month;
    int year = DateTime.now().year;
    final presentCtrl = TextEditingController(text: '26');
    final absentCtrl = TextEditingController();
    final otHoursCtrl = TextEditingController();
    final basicCtrl = TextEditingController(text: (_workers.first['basicSalary'] ?? 15000).toString());
    final otAmtCtrl = TextEditingController();
    final allowCtrl = TextEditingController();
    final bonusCtrl = TextEditingController();
    final deductCtrl = TextEditingController();
    List<String> unsettledAdvIds = [];
    String deductionNote = '';
    bool advInitialized = false;
    bool saving = false;

    Future<void> loadWorkerAdvances(String wId, StateSetter setModal) async {
      try {
        final res = await ref.read(apiClientProvider).get('/api/advances', query: {
          'workerId': wId,
          'month': month,
          'year': year,
          'unsettledOnly': true,
        });
        final list = res is List ? res : <dynamic>[];
        double totalAdv = 0;
        final ids = <String>[];
        for (final a in list) {
          totalAdv += (num.tryParse(a['amount']?.toString() ?? '0') ?? 0).toDouble();
          if (a['id'] != null) ids.add(a['id'].toString());
        }
        setModal(() {
          unsettledAdvIds = ids;
          deductCtrl.text = totalAdv > 0 ? totalAdv.toStringAsFixed(0) : '';
          deductionNote = totalAdv > 0 ? 'Kharchi/Advance: ${Formatters.inr(totalAdv)}' : '';
        });
      } catch (_) {}
    }

    double computeNetPay() {
      final basic = double.tryParse(basicCtrl.text) ?? 0;
      final otAmt = double.tryParse(otAmtCtrl.text) ?? 0;
      final allow = double.tryParse(allowCtrl.text) ?? 0;
      final bonus = double.tryParse(bonusCtrl.text) ?? 0;
      final deduct = double.tryParse(deductCtrl.text) ?? 0;
      return (basic + otAmt + allow + bonus - deduct).clamp(0, double.infinity);
    }

    const fieldPad = EdgeInsets.symmetric(horizontal: 14, vertical: 14);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          if (!advInitialized) {
            advInitialized = true;
            Future.microtask(() => loadWorkerAdvances(selectedWorkerId, setModal));
          }
          final netPayPreview = computeNetPay();
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

          return Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    s.t('Generate Salary Slip', 'सैलरी स्लिप बनाएँ'),
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),

                  // 1. Employee & Period
                  Text(
                    s.t('Employee & Month', 'कर्मचारी और महीना'),
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: muted),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: selectedWorkerId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: s.t('Select Employee *', 'कर्मचारी चुनें *'),
                      contentPadding: fieldPad,
                    ),
                    items: _workers
                        .map((w) => DropdownMenuItem(
                              value: w['id'].toString(),
                              child: Text('${w['name']} (${w['designation'] ?? ''})', overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      final w = _workers.firstWhere((e) => e['id'].toString() == v);
                      setModal(() {
                        selectedWorkerId = v;
                        basicCtrl.text = (w['basicSalary'] ?? 0).toString();
                      });
                      loadWorkerAdvances(v, setModal);
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: month,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: s.t('Month', 'महीना'),
                            contentPadding: fieldPad,
                          ),
                          items: List.generate(
                            12,
                            (i) => DropdownMenuItem(
                              value: i + 1,
                              child: Text(DateFormat('MMMM').format(DateTime(2026, i + 1))),
                            ),
                          ),
                          onChanged: (v) {
                            setModal(() => month = v ?? month);
                            loadWorkerAdvances(selectedWorkerId, setModal);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          initialValue: year.toString(),
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: s.t('Year', 'वर्ष'),
                            contentPadding: fieldPad,
                          ),
                          onChanged: (v) => year = int.tryParse(v) ?? year,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // 2. Attendance Summary (2-column clean alignment)
                  Text(
                    s.t('Attendance Days', 'उपस्थिति विवरण'),
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: muted),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: presentCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            labelText: s.t('Present Days', 'उपस्थित दिन'),
                            hintText: '26',
                            contentPadding: fieldPad,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: absentCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: s.t('Absent Days', 'अनुपस्थित दिन'),
                            hintText: '0',
                            contentPadding: fieldPad,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: otHoursCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: s.t('Overtime Hours (Optional)', 'ओवरटाइम घंटे (वैकल्पिक)'),
                      hintText: '0',
                      contentPadding: fieldPad,
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 3. Salary & Deductions (2-column clean alignment)
                  Text(
                    s.t('Salary & Deductions', 'वेतन और कटौती (₹)'),
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: muted),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: basicCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setModal(() {}),
                          decoration: InputDecoration(
                            labelText: s.t('Basic Salary (₹) *', 'मूल वेतन (₹) *'),
                            hintText: '0',
                            contentPadding: fieldPad,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: otAmtCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setModal(() {}),
                          decoration: InputDecoration(
                            labelText: s.t('Overtime Pay (₹)', 'ओवरटाइम राशि (₹)'),
                            hintText: '0',
                            contentPadding: fieldPad,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: allowCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setModal(() {}),
                          decoration: InputDecoration(
                            labelText: s.t('Allowances (₹)', 'भत्ते (₹)'),
                            hintText: '0',
                            contentPadding: fieldPad,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: bonusCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setModal(() {}),
                          decoration: InputDecoration(
                            labelText: s.t('Bonus (₹)', 'बोनस (₹)'),
                            hintText: '0',
                            contentPadding: fieldPad,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: deductCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setModal(() {}),
                    decoration: InputDecoration(
                      labelText: s.t('Deductions / Advance (₹)', 'कटौती / खर्ची एडवांस (₹)'),
                      helperText: deductionNote.isNotEmpty
                          ? s.t('Auto-filled: $deductionNote', 'खर्ची अपने-आप जोड़ी गई: $deductionNote')
                          : null,
                      hintText: '0',
                      contentPadding: fieldPad,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Live Net Pay Summary Box
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.primaryDark.withValues(alpha: isDark ? 0.14 : 0.06),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.primaryDark.withValues(alpha: 0.22)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.t('Net Payable Salary', 'कुल देय वेतन'),
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            Formatters.inr(netPayPreview),
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  FilledButton(
                    onPressed: saving
                        ? null
                        : () async {
                            final messenger = ScaffoldMessenger.of(context);
                            final basic = double.tryParse(basicCtrl.text) ?? 0;
                            final otAmt = double.tryParse(otAmtCtrl.text) ?? 0;
                            final allow = double.tryParse(allowCtrl.text) ?? 0;
                            final bonus = double.tryParse(bonusCtrl.text) ?? 0;
                            final deduct = double.tryParse(deductCtrl.text) ?? 0;
                            final netPay = (basic + otAmt + allow + bonus - deduct).clamp(0, double.infinity);

                            setModal(() => saving = true);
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
                                if (deductionNote.isNotEmpty) 'deductionNotes': deductionNote,
                                if (unsettledAdvIds.isNotEmpty) 'settledAdvanceIds': unsettledAdvIds,
                                'netPay': netPay,
                                'paymentStatus': 'UNPAID',
                              });
                              if (ctx.mounted) Navigator.pop(ctx);
                              _loadData(silent: true);
                            } catch (e) {
                              setModal(() => saving = false);
                              messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                            }
                          },
                    child: saving
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(s.t('Generate & Save Slip', 'सैलरी स्लिप बनाएँ और सहेजें')),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showFilterSheet(AppStrings s) {
    String tempStatus = _statusFilter;
    int? tempMonth = _monthFilter;
    int? tempYear = _yearFilter;
    String? tempWorkerId = _workerFilterId;
    String tempSort = _sortBy;

    final years = <int>{DateTime.now().year};
    for (final sl in _slips) {
      final y = int.tryParse(sl['year']?.toString() ?? '');
      if (y != null) years.add(y);
    }
    final sortedYears = years.toList()..sort((a, b) => b.compareTo(a));

    final slipWorkers = <String, String>{};
    for (final sl in _slips) {
      final wid = sl['workerId']?.toString() ?? sl['worker']?['id']?.toString();
      final wname = sl['worker']?['name']?.toString();
      if (wid != null && wid.isNotEmpty && wname != null && wname.isNotEmpty) {
        slipWorkers[wid] = wname;
      }
    }
    for (final w in _workers) {
      final wid = w['id']?.toString();
      final wname = w['name']?.toString();
      if (wid != null && wid.isNotEmpty && wname != null && wname.isNotEmpty) {
        slipWorkers.putIfAbsent(wid, () => wname);
      }
    }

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
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.t('Filter Salary Slips', 'सैलरी स्लिप फ़िल्टर करें'),
                        style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setModal(() {
                          tempStatus = 'ALL';
                          tempMonth = null;
                          tempYear = null;
                          tempWorkerId = null;
                          tempSort = 'NEWEST';
                        });
                      },
                      child: Text(s.t('Reset', 'रीसेट')),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  s.t('Payment Status', 'भुगतान स्थिति'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(s.t('All', 'सभी')),
                      selected: tempStatus == 'ALL',
                      onSelected: (_) => setModal(() => tempStatus = 'ALL'),
                    ),
                    ChoiceChip(
                      label: Text(s.t('Paid', 'पेड (भुगतान)')),
                      selected: tempStatus == 'PAID',
                      onSelected: (_) => setModal(() => tempStatus = 'PAID'),
                    ),
                    ChoiceChip(
                      label: Text(s.t('Due / Unpaid', 'ड्यू (बकाया)')),
                      selected: tempStatus == 'UNPAID',
                      onSelected: (_) => setModal(() => tempStatus = 'UNPAID'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int?>(
                        initialValue: tempMonth,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: s.t('Month', 'महीना'),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        ),
                        items: [
                          DropdownMenuItem<int?>(value: null, child: Text(s.t('All Months', 'सभी महीने'))),
                          ...List.generate(
                            12,
                            (i) => DropdownMenuItem<int?>(
                              value: i + 1,
                              child: Text(DateFormat('MMMM').format(DateTime(2026, i + 1))),
                            ),
                          ),
                        ],
                        onChanged: (v) => setModal(() => tempMonth = v),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<int?>(
                        initialValue: tempYear,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: s.t('Year', 'वर्ष'),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        ),
                        items: [
                          DropdownMenuItem<int?>(value: null, child: Text(s.t('All Years', 'सभी वर्ष'))),
                          ...sortedYears.map((y) => DropdownMenuItem<int?>(value: y, child: Text('$y'))),
                        ],
                        onChanged: (v) => setModal(() => tempYear = v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String?>(
                  initialValue: slipWorkers.containsKey(tempWorkerId) ? tempWorkerId : null,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: s.t('Employee', 'कर्मचारी'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                  items: [
                    DropdownMenuItem<String?>(value: null, child: Text(s.t('All Employees', 'सभी कर्मचारी'))),
                    ...slipWorkers.entries.map(
                      (e) => DropdownMenuItem<String?>(
                        value: e.key,
                        child: Text(e.value, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  onChanged: (v) => setModal(() => tempWorkerId = v),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: tempSort,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: s.t('Sort By', 'क्रमबद्ध करें'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  ),
                  items: [
                    DropdownMenuItem(value: 'NEWEST', child: Text(s.t('Newest First', 'नवीनतम पहले'))),
                    DropdownMenuItem(value: 'HIGH_PAY', child: Text(s.t('Highest Net Pay', 'अधिकतम वेतन पहले'))),
                    DropdownMenuItem(value: 'LOW_PAY', child: Text(s.t('Lowest Net Pay', 'न्यूनतम वेतन पहले'))),
                    DropdownMenuItem(value: 'NAME', child: Text(s.t('Employee Name (A-Z)', 'कर्मचारी के नाम से'))),
                  ],
                  onChanged: (v) => setModal(() => tempSort = v ?? 'NEWEST'),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _statusFilter = tempStatus;
                      _monthFilter = tempMonth;
                      _yearFilter = tempYear;
                      _workerFilterId = tempWorkerId;
                      _sortBy = tempSort;
                    });
                    Navigator.pop(ctx);
                  },
                  child: Text(s.t('Apply Filters', 'फ़िल्टर लागू करें')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _filteredSlips() {
    final list = _slips
        .map((e) => Map<String, dynamic>.from(e as Map))
        .where((slip) {
      final isPaid = slip['paymentStatus'] == 'PAID';
      if (_statusFilter == 'PAID' && !isPaid) return false;
      if (_statusFilter == 'UNPAID' && isPaid) return false;

      if (_monthFilter != null) {
        final m = int.tryParse(slip['month']?.toString() ?? '');
        if (m != _monthFilter) return false;
      }
      if (_yearFilter != null) {
        final y = int.tryParse(slip['year']?.toString() ?? '');
        if (y != _yearFilter) return false;
      }
      if (_workerFilterId != null) {
        final wid = slip['workerId']?.toString() ?? slip['worker']?['id']?.toString();
        if (wid != _workerFilterId) return false;
      }
      return true;
    }).toList();

    list.sort((a, b) {
      if (_sortBy == 'HIGH_PAY') {
        final pa = num.tryParse(a['netPay']?.toString() ?? '0') ?? 0;
        final pb = num.tryParse(b['netPay']?.toString() ?? '0') ?? 0;
        return pb.compareTo(pa);
      }
      if (_sortBy == 'LOW_PAY') {
        final pa = num.tryParse(a['netPay']?.toString() ?? '0') ?? 0;
        final pb = num.tryParse(b['netPay']?.toString() ?? '0') ?? 0;
        return pa.compareTo(pb);
      }
      if (_sortBy == 'NAME') {
        final na = (a['worker']?['name'] ?? '').toString().toLowerCase();
        final nb = (b['worker']?['name'] ?? '').toString().toLowerCase();
        return na.compareTo(nb);
      }
      return 0; // NEWEST keeps API generatedAt desc order
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(ref.watch(localeProvider));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final filtered = _filteredSlips();

    final statusLabel = _statusFilter == 'PAID'
        ? s.t('Paid', 'पेड')
        : (_statusFilter == 'UNPAID' ? s.t('Due', 'ड्यू') : s.t('All', 'सभी'));

    return Scaffold(
      appBar: AppBar(
        title: Text(s.salarySlips),
        actions: [
          PopupMenuButton<String>(
            tooltip: s.t('Quick Status Filter', 'भुगतान फ़िल्टर'),
            onSelected: (v) => setState(() => _statusFilter = v),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'ALL',
                child: Row(
                  children: [
                    Icon(Icons.list_alt, size: 18, color: _statusFilter == 'ALL' ? AppColors.primaryDark : muted),
                    const SizedBox(width: 8),
                    Text(s.t('All Slips', 'सभी स्लिप')),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'PAID',
                child: Row(
                  children: [
                    Icon(Icons.check_circle_outline, size: 18, color: AppColors.success),
                    const SizedBox(width: 8),
                    Text(s.t('Paid Only', 'केवल पेड')),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'UNPAID',
                child: Row(
                  children: [
                    Icon(Icons.pending_actions_outlined, size: 18, color: AppColors.amber),
                    const SizedBox(width: 8),
                    Text(s.t('Due / Unpaid Only', 'केवल ड्यू / बकाया')),
                  ],
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: (_statusFilter == 'PAID'
                          ? AppColors.success
                          : (_statusFilter == 'UNPAID' ? AppColors.amber : AppColors.primaryDark))
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _statusFilter == 'PAID'
                            ? AppColors.success
                            : (_statusFilter == 'UNPAID' ? AppColors.amber : AppColors.primaryDark),
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.arrow_drop_down, size: 18),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: s.t('More Filters', 'सभी फ़िल्टर'),
            onPressed: () => _showFilterSheet(s),
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.tune_outlined),
                if (_hasActiveFilters)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(color: AppColors.amber, shape: BoxShape.circle),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showGenerateSheet(s),
        icon: const Icon(Icons.add),
        label: Text(s.newSlip),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_hasActiveFilters)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                    decoration: BoxDecoration(
                      color: AppColors.primaryDark.withValues(alpha: 0.06),
                      border: Border(bottom: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${s.t('Showing', 'दिख रहे हैं')}: ${filtered.length} / ${_slips.length}',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: muted),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _statusFilter = 'ALL';
                              _monthFilter = null;
                              _yearFilter = null;
                              _workerFilterId = null;
                              _sortBy = 'NEWEST';
                            });
                          },
                          icon: const Icon(Icons.close, size: 15),
                          label: Text(s.t('Clear Filters', 'फ़िल्टर हटाएँ'), style: const TextStyle(fontSize: 12)),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: filtered.isEmpty
                      ? EmptyStateView(
                          icon: Icons.receipt_long_outlined,
                          title: _slips.isEmpty
                              ? s.t('No salary slips generated', 'कोई सैलरी स्लिप नहीं बनी')
                              : s.t('No matching slips', 'फ़िल्टर से कोई स्लिप नहीं मिली'),
                          subtitle: _slips.isEmpty
                              ? s.t('Tap New Slip to calculate and issue monthly payroll.', 'मासिक सैलरी स्लिप बनाने के लिए "+ नई स्लिप" दबाएँ।')
                              : s.t('Try changing or clearing your filters.', 'कृपया फ़िल्टर बदलें या हटाएँ।'),
                          action: _slips.isEmpty
                              ? FilledButton(onPressed: () => _showGenerateSheet(s), child: Text(s.newSlip))
                              : OutlinedButton(
                                  onPressed: () {
                                    setState(() {
                                      _statusFilter = 'ALL';
                                      _monthFilter = null;
                                      _yearFilter = null;
                                      _workerFilterId = null;
                                      _sortBy = 'NEWEST';
                                    });
                                  },
                                  child: Text(s.t('Reset Filters', 'फ़िल्टर रीसेट करें')),
                                ),
                        )
                      : RefreshIndicator(
                          onRefresh: () => _loadData(),
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (ctx, i) {
                              final slip = filtered[i];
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
                                            label: isPaid ? s.t('PAID', 'पेड') : s.t('DUE', 'ड्यू'),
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
                                                tooltip: s.t('Preview PDF', 'PDF देखें'),
                                                icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                                                onPressed: () async {
                                                  final messenger = ScaffoldMessenger.of(context);
                                                  try {
                                                    final bytes = await PdfGenerator.buildSalarySlipPdf(slip);
                                                    await PdfGenerator.previewAndShare(bytes, '${slip['slipNumber'] ?? 'slip'}.pdf');
                                                  } catch (e) {
                                                    messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                                                  }
                                                },
                                              ),
                                              IconButton(
                                                tooltip: s.t('Share PDF', 'PDF शेयर करें'),
                                                icon: const Icon(Icons.share_outlined, size: 20),
                                                onPressed: () async {
                                                  final messenger = ScaffoldMessenger.of(context);
                                                  try {
                                                    final bytes = await PdfGenerator.buildSalarySlipPdf(slip);
                                                    await PdfGenerator.shareDirect(bytes, '${slip['slipNumber'] ?? 'slip'}.pdf');
                                                  } catch (e) {
                                                    messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                                                  }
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
