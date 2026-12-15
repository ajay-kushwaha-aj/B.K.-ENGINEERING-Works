import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/india_constants.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/realtime/realtime_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/industrial_widgets.dart';
import '../auth/auth_provider.dart';

class WorkerDetailScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> worker;

  const WorkerDetailScreen({super.key, required this.worker});

  @override
  ConsumerState<WorkerDetailScreen> createState() => _WorkerDetailScreenState();
}

class _WorkerDetailScreenState extends ConsumerState<WorkerDetailScreen> {
  late Map<String, dynamic> _worker;
  List<dynamic> _attendance = [];
  List<dynamic> _unsettledAdvances = [];
  List<dynamic> _sites = [];
  int _month = DateTime.now().month;
  int _year = DateTime.now().year;
  bool _loading = true;
  RealtimeSyncHandle? _syncHandle;

  @override
  void initState() {
    super.initState();
    _worker = Map<String, dynamic>.from(widget.worker);
    _loadAttendance();
    _syncHandle = subscribeToTables(['Attendance', 'Worker', 'WorkerAdvance'], () {
      if (mounted) _loadAttendance(silent: true);
    });
  }

  @override
  void dispose() {
    _syncHandle?.dispose();
    super.dispose();
  }

  Future<void> _loadAttendance({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final api = ref.read(apiClientProvider);
      final results = await Future.wait([
        api.get(
          '/api/workers/${_worker['id']}/attendance',
          query: {'month': _month, 'year': _year},
        ),
        api.get('/api/sites').catchError((_) => []),
        api.get(
          '/api/advances',
          query: {'workerId': _worker['id'], 'unsettledOnly': true},
        ).catchError((_) => []),
      ]);
      if (mounted) {
        setState(() {
          _attendance = results[0] is List ? results[0] as List : [];
          _sites = results[1] is List ? results[1] as List : [];
          _unsettledAdvances = results[2] is List ? results[2] as List : [];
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

  _SalaryStats _calculateLiveSalary() {
    double present = 0;
    int absent = 0;
    int leave = 0;
    double otHours = 0;

    for (final rec in _attendance) {
      final status = rec['status']?.toString() ?? '';
      if (status == 'PRESENT') {
        present += 1.0;
      } else if (status == 'HALF_DAY') {
        present += 0.5;
      } else if (status == 'ABSENT') {
        absent += 1;
      } else if (status == 'LEAVE') {
        leave += 1;
      }
      otHours += (num.tryParse(rec['overtimeHours']?.toString() ?? '0') ?? 0).toDouble();
    }

    final salaryType = _worker['salaryType']?.toString() ?? 'DAILY';
    final basic = (num.tryParse(_worker['basicSalary']?.toString() ?? '0') ?? 0).toDouble();
    final daysInMonth = DateTime(_year, _month + 1, 0).day;

    double dailyRate = basic;
    double earnedBase = 0;
    if (salaryType == 'DAILY') {
      dailyRate = basic;
      earnedBase = present * dailyRate;
    } else if (salaryType == 'MONTHLY') {
      dailyRate = daysInMonth > 0 ? (basic / daysInMonth) : 0;
      earnedBase = present * dailyRate;
    } else {
      // CONTRACT
      dailyRate = daysInMonth > 0 ? (basic / daysInMonth) : 0;
      earnedBase = present > 0 ? (present * dailyRate) : 0;
    }

    final hourlyOtRate = dailyRate / 8.0;
    final earnedOt = otHours * hourlyOtRate;
    final totalEarned = earnedBase + earnedOt;

    return _SalaryStats(
      presentDays: present,
      absentDays: absent,
      leaveDays: leave,
      otHours: otHours,
      dailyRate: dailyRate,
      earnedBase: earnedBase,
      earnedOt: earnedOt,
      totalEarned: totalEarned,
    );
  }

  String _cleanStr(dynamic v) {
    final s = (v ?? '').toString().trim();
    return s.isEmpty ? '—' : s;
  }

  String _bankSummary() {
    final bank = (_worker['bankName'] ?? '').toString().trim();
    final acc = (_worker['bankAccount'] ?? '').toString().trim();
    final upi = (_worker['upiId'] ?? '').toString().trim();
    final parts = <String>[];
    if (bank.isNotEmpty) parts.add(bank);
    if (acc.isNotEmpty) parts.add('A/C: $acc');
    if (upi.isNotEmpty) parts.add('UPI: $upi');
    return parts.isEmpty ? '—' : parts.join(' • ');
  }

  Future<void> _callWorker(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return;
    final uri = Uri.parse('tel:$cleaned');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  double get _totalUnsettledAdvance {
    double sum = 0;
    for (final a in _unsettledAdvances) {
      sum += (num.tryParse(a['amount']?.toString() ?? '0') ?? 0).toDouble();
    }
    return sum;
  }

  Future<void> _showTransferSiteSheet(AppStrings s) async {
    if (_sites.isEmpty) return;
    String? targetSiteId = _worker['siteId']?.toString();
    if (targetSiteId != null && targetSiteId.isEmpty) targetSiteId = null;

    await showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.transferSite, style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: targetSiteId,
                isExpanded: true,
                decoration: InputDecoration(labelText: s.t('Select Destination Site', 'नई साइट चुनें')),
                items: [
                  DropdownMenuItem<String?>(value: null, child: Text(s.unassigned)),
                  ..._sites.map((st) => DropdownMenuItem<String?>(
                        value: st['id'].toString(),
                        child: Text(st['name']?.toString() ?? 'Site', overflow: TextOverflow.ellipsis),
                      )),
                ],
                onChanged: (v) => setSheet(() => targetSiteId = v),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  try {
                    final updated = await ref.read(apiClientProvider).patch(
                      '/api/workers/${_worker['id']}/transfer',
                      data: {'siteId': targetSiteId},
                    );
                    if (ctx.mounted) Navigator.of(ctx, rootNavigator: true).pop();
                    if (updated is Map && mounted) {
                      setState(() => _worker = Map<String, dynamic>.from(updated));
                    }
                    messenger.showSnackBar(SnackBar(content: Text(s.transferSuccess)));
                  } catch (e) {
                    messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                },
                child: Text(s.save),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _generateSlipNow(_SalaryStats stats) async {
    try {
      final advSum = _totalUnsettledAdvance;
      final advIds = _unsettledAdvances.map((a) => a['id'].toString()).toList();
      final netPay = (stats.totalEarned - advSum).clamp(0, double.infinity);
      await ref.read(apiClientProvider).post('/api/salary-slips', data: {
        'workerId': _worker['id'],
        'month': _month,
        'year': _year,
        'daysPresent': stats.presentDays,
        'daysAbsent': stats.absentDays,
        'overtimeHours': stats.otHours,
        'basicSalary': double.parse(stats.earnedBase.toStringAsFixed(2)),
        'overtimeAmount': double.parse(stats.earnedOt.toStringAsFixed(2)),
        'allowances': 0,
        'bonus': 0,
        'deductions': double.parse(advSum.toStringAsFixed(2)),
        if (advSum > 0) 'deductionNotes': 'Kharchi/Advance: ${Formatters.inr(advSum)}',
        if (advIds.isNotEmpty) 'settledAdvanceIds': advIds,
        'netPay': double.parse(netPay.toStringAsFixed(2)),
        'paymentStatus': 'UNPAID',
      });
      await _loadAttendance(silent: true);
      if (mounted) {
        final s = AppStrings(ref.read(localeProvider));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.t('Salary slip generated in Payroll tab!', 'सैलरी स्लिप बन गई!'))),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  void _showEditWorkerSheet() {
    final nameCtrl = TextEditingController(text: _worker['name']?.toString() ?? '');
    final fatherCtrl = TextEditingController(text: _worker['fatherName']?.toString() ?? '');
    final desigCtrl = TextEditingController(text: _worker['designation']?.toString() ?? '');
    final deptCtrl = TextEditingController(text: _worker['department']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: initialIndiaPhoneText(_worker['phone']?.toString()));
    final addressCtrl = TextEditingController(text: _worker['address']?.toString() ?? '');
    final aadharCtrl = TextEditingController(text: _worker['aadharNumber']?.toString() ?? '');
    final panCtrl = TextEditingController(text: _worker['panNumber']?.toString() ?? '');
    final wageCtrl = TextEditingController(text: _worker['basicSalary']?.toString() ?? '0');
    final bankCtrl = TextEditingController(text: _worker['bankName']?.toString() ?? '');
    final accCtrl = TextEditingController(text: _worker['bankAccount']?.toString() ?? '');
    final ifscCtrl = TextEditingController(text: _worker['ifsc']?.toString() ?? '');
    final upiCtrl = TextEditingController(text: _worker['upiId']?.toString() ?? '');

    String salaryType = _worker['salaryType']?.toString() ?? 'DAILY';
    String status = _worker['status']?.toString() ?? 'ACTIVE';
    String? selectedSiteId = _worker['siteId']?.toString();
    if (selectedSiteId != null && selectedSiteId.isEmpty) selectedSiteId = null;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          builder: (ctx, scrollCtrl) => Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: ListView(
              controller: scrollCtrl,
              children: [
                Text('Edit Worker Details', style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 16),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
                const SizedBox(height: 10),
                TextField(controller: fatherCtrl, decoration: const InputDecoration(labelText: "Father's Name")),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: desigCtrl, decoration: const InputDecoration(labelText: 'Designation'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(controller: deptCtrl, decoration: const InputDecoration(labelText: 'Department'))),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone',
                    hintText: '+91 9876543210',
                    prefixIcon: Icon(Icons.phone_outlined, size: 19),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: 'Address')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: salaryType,
                        decoration: const InputDecoration(labelText: 'Salary Type'),
                        items: const [
                          DropdownMenuItem(value: 'DAILY', child: Text('DAILY')),
                          DropdownMenuItem(value: 'MONTHLY', child: Text('MONTHLY')),
                          DropdownMenuItem(value: 'CONTRACT', child: Text('CONTRACT')),
                        ],
                        onChanged: (v) => setModal(() => salaryType = v ?? 'DAILY'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: wageCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Basic Wage (₹)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: const [
                    DropdownMenuItem(value: 'ACTIVE', child: Text('ACTIVE')),
                    DropdownMenuItem(value: 'ON_LEAVE', child: Text('ON_LEAVE')),
                    DropdownMenuItem(value: 'INACTIVE', child: Text('INACTIVE')),
                    DropdownMenuItem(value: 'TERMINATED', child: Text('TERMINATED')),
                  ],
                  onChanged: (v) => setModal(() => status = v ?? 'ACTIVE'),
                ),
                if (_sites.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String?>(
                    initialValue: _sites.any((e) => e['id'].toString() == selectedSiteId) ? selectedSiteId : null,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Assigned Site'),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('Unassigned')),
                      ..._sites.map((st) => DropdownMenuItem<String?>(
                            value: st['id'].toString(),
                            child: Text(st['name']?.toString() ?? 'Site', overflow: TextOverflow.ellipsis),
                          )),
                    ],
                    onChanged: (v) => setModal(() => selectedSiteId = v),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: aadharCtrl, decoration: const InputDecoration(labelText: 'Aadhar No'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(controller: panCtrl, decoration: const InputDecoration(labelText: 'PAN No'))),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: bankCtrl, decoration: const InputDecoration(labelText: 'Bank Name')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: accCtrl, decoration: const InputDecoration(labelText: 'Account No'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(controller: ifscCtrl, decoration: const InputDecoration(labelText: 'IFSC'))),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: upiCtrl, decoration: const InputDecoration(labelText: 'UPI ID')),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      final updated = await ref.read(apiClientProvider).patch(
                        '/api/workers/${_worker['id']}',
                        data: {
                          'name': nameCtrl.text.trim(),
                          'fatherName': fatherCtrl.text.trim(),
                          'designation': desigCtrl.text.trim(),
                          'department': deptCtrl.text.trim(),
                          'phone': normalizeIndiaPhoneForSave(phoneCtrl.text),
                          'address': addressCtrl.text.trim(),
                          'aadharNumber': aadharCtrl.text.trim(),
                          'panNumber': panCtrl.text.trim(),
                          'salaryType': salaryType,
                          'basicSalary': double.tryParse(wageCtrl.text) ?? 0,
                          'status': status,
                          'siteId': selectedSiteId,
                          'bankName': bankCtrl.text.trim(),
                          'bankAccount': accCtrl.text.trim(),
                          'ifsc': ifscCtrl.text.trim(),
                          'upiId': upiCtrl.text.trim(),
                        },
                      );
                      if (updated is Map<String, dynamic> && mounted) {
                        setState(() {
                          _worker = {
                            ...updated,
                            if (selectedSiteId != null && _sites.any((e) => e['id'].toString() == selectedSiteId))
                              'site': _sites.firstWhere((e) => e['id'].toString() == selectedSiteId),
                          };
                        });
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                      messenger.showSnackBar(const SnackBar(content: Text('Worker details updated')));
                    } catch (e) {
                      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                    }
                  },
                  child: const Text('Save Worker Details'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmRemoveWorker(AppStrings s) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('Remove Employee?', 'कर्मचारी हटाएँ?')),
        content: Text(
          s.t(
            'Are you sure you want to remove ${_worker['name']}? If they have salary slips or certificates, they will be marked TERMINATED.',
            'क्या आप वाकई ${_worker['name']} को हटाना चाहते हैं? यदि सैलरी स्लिप या सर्टिफिकेट मौजूद हैं, तो स्थिति TERMINATED हो जाएगी।',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.remove),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ref.read(apiClientProvider).delete('/api/workers/${_worker['id']}');
      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.t('${_worker['name']} removed', '${_worker['name']} को हटा दिया गया'))),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(ref.watch(localeProvider));
    final isAdmin = ref.watch(authProvider).user?.isAdmin ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final primary = isDark ? AppColors.primaryDark : AppColors.primaryLight;
    final stats = _calculateLiveSalary();
    final periodLabel = DateFormat('MMMM yyyy').format(DateTime(_year, _month));

    return Scaffold(
      appBar: AppBar(
        title: Text(_worker['name']?.toString() ?? 'Worker Profile'),
        actions: [
          IconButton(
            onPressed: _showEditWorkerSheet,
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit Worker',
          ),
          if (isAdmin)
            IconButton(
              onPressed: () => _confirmRemoveWorker(s),
              icon: const Icon(Icons.delete_outline, color: AppColors.danger),
              tooltip: s.remove,
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadAttendance(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Month Switcher
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      onPressed: () {
                        setState(() {
                          if (_month == 1) {
                            _month = 12;
                            _year -= 1;
                          } else {
                            _month -= 1;
                          }
                        });
                        _loadAttendance();
                      },
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text(periodLabel, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          if (_month == 12) {
                            _month = 1;
                            _year += 1;
                          } else {
                            _month += 1;
                          }
                        });
                        _loadAttendance();
                      },
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // LIVE EARNED SALARY CARD
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          s.earnedSalaryToday,
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: muted),
                        ),
                        StatusBadge(
                          label: _worker['salaryType']?.toString() ?? 'DAILY',
                          color: primary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _loading
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: LinearProgressIndicator(),
                          )
                        : Text(
                            Formatters.inr(stats.totalEarned),
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: AppColors.success,
                            ),
                          ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _MiniStat(label: s.present, val: '${stats.presentDays} d', color: AppColors.success),
                        const SizedBox(width: 8),
                        _MiniStat(label: s.absent, val: '${stats.absentDays} d', color: AppColors.danger),
                        const SizedBox(width: 8),
                        _MiniStat(label: s.overtime, val: '${stats.otHours.toStringAsFixed(1)} h', color: AppColors.amber),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Divider(height: 1),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${s.baseWageEarned} (${Formatters.inr(stats.dailyRate)}/d)', style: TextStyle(fontSize: 12.5, color: muted)),
                        Text(Formatters.inr(stats.earnedBase), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(s.overtimePay, style: TextStyle(fontSize: 12.5, color: muted)),
                        Text(Formatters.inr(stats.earnedOt), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                      ],
                    ),
                    if (_totalUnsettledAdvance > 0) ...[
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(s.unsettledAdvances, style: const TextStyle(fontSize: 12.5, color: AppColors.danger, fontWeight: FontWeight.w600)),
                          Text('- ${Formatters.inr(_totalUnsettledAdvance)}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.danger)),
                        ],
                      ),
                    ],
                    if (isAdmin) ...[
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () => _generateSlipNow(stats),
                        icon: const Icon(Icons.receipt_long_outlined, size: 18),
                        label: Text(s.generateSlipMonth),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // COMPLETE WORKER PROFILE DETAILS (Clean & User-Friendly)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(s.employeeDetails, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                TextButton.icon(
                  onPressed: _showEditWorkerSheet,
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: Text(s.edit),
                ),
              ],
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Profile Summary Header inside Card
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: primary.withValues(alpha: 0.14),
                          child: Text(
                            (_worker['name']?.toString().trim().isNotEmpty == true
                                    ? _worker['name'].toString().trim()[0]
                                    : 'W')
                                .toUpperCase(),
                            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: primary),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _cleanStr(_worker['name']),
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 3),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    _cleanStr(_worker['designation']),
                                    style: TextStyle(fontSize: 12.5, color: muted, fontWeight: FontWeight.w600),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.amber.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      _worker['site']?['name']?.toString() ?? s.unassigned,
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.amber),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if ((_worker['phone'] ?? '').toString().trim().isNotEmpty)
                          IconButton(
                            onPressed: () => _callWorker(_worker['phone'].toString()),
                            tooltip: s.callWorker,
                            style: IconButton.styleFrom(
                              backgroundColor: isDark ? const Color(0xFF064E3B) : const Color(0xFFECFDF5),
                              foregroundColor: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857),
                              side: BorderSide(
                                color: isDark ? const Color(0xFF10B981) : const Color(0xFFA7F3D0),
                              ),
                            ),
                            icon: const Icon(Icons.call_outlined, size: 19),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Divider(height: 1),
                    const SizedBox(height: 10),

                    // Work & Personal Info
                    _DetailRow(
                      icon: Icons.badge_outlined,
                      label: s.t('Department', 'विभाग'),
                      value: _cleanStr(_worker['department']),
                    ),
                    _DetailRow(
                      icon: Icons.person_outline,
                      label: s.t("Father's Name", 'पिता का नाम'),
                      value: _cleanStr(_worker['fatherName']),
                    ),
                    _DetailRow(
                      icon: Icons.phone_outlined,
                      label: s.phone,
                      value: _cleanStr(_worker['phone']),
                    ),
                    _DetailRow(
                      icon: Icons.currency_rupee,
                      label: s.t('Basic Rate', 'मूल वेतन'),
                      value: '${Formatters.inr(num.tryParse(_worker['basicSalary']?.toString() ?? '0') ?? 0)} (${_cleanStr(_worker['salaryType'])})',
                    ),
                    _DetailRow(
                      icon: Icons.home_outlined,
                      label: s.t('Address', 'पता'),
                      value: _cleanStr(_worker['address']),
                    ),

                    const SizedBox(height: 8),
                    const Divider(height: 1),
                    const SizedBox(height: 10),
                    Text(
                      s.t('Identity & Banking', 'पहचान और बैंक'),
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: muted, letterSpacing: 0.4),
                    ),
                    const SizedBox(height: 6),
                    _DetailRow(
                      icon: Icons.credit_card_outlined,
                      label: s.t('Aadhar No.', 'आधार नं.'),
                      value: _cleanStr(_worker['aadharNumber']),
                    ),
                    _DetailRow(
                      icon: Icons.assignment_ind_outlined,
                      label: s.t('PAN No.', 'पैन नं.'),
                      value: _cleanStr(_worker['panNumber']),
                    ),
                    _DetailRow(
                      icon: Icons.account_balance_outlined,
                      label: s.t('Bank / UPI', 'बैंक / UPI'),
                      value: _bankSummary(),
                    ),

                    const SizedBox(height: 16),
                    if (isAdmin)
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _showTransferSiteSheet(s),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 46),
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.swap_horiz_outlined, size: 18),
                                    const SizedBox(width: 6),
                                    Text(
                                      s.transferSite,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _confirmRemoveWorker(s),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 46),
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                side: BorderSide(color: AppColors.danger.withValues(alpha: 0.45)),
                                foregroundColor: AppColors.danger,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.delete_outline, size: 18, color: AppColors.danger),
                                    const SizedBox(width: 6),
                                    Text(
                                      s.remove,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.danger),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _showEditWorkerSheet,
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: Text(s.edit, maxLines: 1, softWrap: false),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 46),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // WORK LOG / ATTENDANCE HISTORY
            Text('${s.workAttendanceLog} ($periodLabel)', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (_attendance.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('No attendance entries for this month yet.', textAlign: TextAlign.center),
                ),
              )
            else
              ..._attendance.map((rec) {
                final st = rec['status']?.toString() ?? '';
                final col = st == 'PRESENT'
                    ? AppColors.success
                    : (st == 'ABSENT' ? AppColors.danger : AppColors.amber);
                final dt = rec['date'] != null
                    ? DateFormat('EEE, dd MMM').format(DateTime.parse(rec['date'].toString()))
                    : '';
                final ot = (num.tryParse(rec['overtimeHours']?.toString() ?? '0') ?? 0).toDouble();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      title: Text(dt, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      subtitle: Text(
                        '${rec['site']?['name'] ?? 'General Site'}${ot > 0 ? ' • +${ot.toStringAsFixed(1)}h OT' : ''}',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                      trailing: StatusBadge(label: st, color: col),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _SalaryStats {
  final double presentDays;
  final int absentDays;
  final int leaveDays;
  final double otHours;
  final double dailyRate;
  final double earnedBase;
  final double earnedOt;
  final double totalEarned;

  _SalaryStats({
    required this.presentDays,
    required this.absentDays,
    required this.leaveDays,
    required this.otHours,
    required this.dailyRate,
    required this.earnedBase,
    required this.earnedOt,
    required this.totalEarned,
  });
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String val;
  final Color color;

  const _MiniStat({required this.label, required this.val, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(val, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: color)),
            Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData? icon;
  final String label;
  final String value;

  const _DetailRow({this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 1, right: 8),
              child: Icon(icon, size: 16, color: muted),
            ),
          ],
          SizedBox(width: 96, child: Text(label, style: TextStyle(fontSize: 13, color: muted))),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}
