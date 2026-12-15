import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/constants/india_constants.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/realtime/realtime_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/industrial_widgets.dart';
import '../auth/auth_provider.dart';

class SiteDetailScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> site;

  const SiteDetailScreen({super.key, required this.site});

  @override
  ConsumerState<SiteDetailScreen> createState() => _SiteDetailScreenState();
}

class _SiteDetailScreenState extends ConsumerState<SiteDetailScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  late Map<String, dynamic> _site;
  List<dynamic> _siteWorkers = [];
  List<dynamic> _allWorkers = [];
  List<dynamic> _toolsAndMaterials = [];
  List<dynamic> _measurements = [];
  List<dynamic> _products = [];
  Map<String, dynamic> _todaySummary = {};
  double _totalMonthSalary = 0;
  bool _loading = true;
  RealtimeSyncHandle? _syncHandle;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _tabCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    _site = Map<String, dynamic>.from(widget.site);
    _loadData();
    _syncHandle = subscribeToTables(
      ['Worker', 'Attendance', 'MaterialIssue', 'Product', 'MeasurementSheet', 'Site', 'SiteAccess'],
      () {
        if (mounted) _loadData(silent: true);
      },
    );
  }

  @override
  void dispose() {
    _syncHandle?.dispose();
    _tabCtrl.dispose();
    super.dispose();
  }

  String get _siteId => (_site['id'] ?? '').toString();

  Future<void> _loadData({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final api = ref.read(apiClientProvider);
      final isAdmin = ref.read(authProvider).user?.isAdmin ?? false;
      final results = await Future.wait([
        api.get('/api/sites/$_siteId/overview'),
        api.get('/api/products').catchError((_) => []),
        if (isAdmin) api.get('/api/workers').catchError((_) => []) else Future.value([]),
      ]);
      if (!mounted) return;
      final ov = results[0] is Map ? Map<String, dynamic>.from(results[0] as Map) : <String, dynamic>{};
      setState(() {
        if (ov['site'] is Map) _site = Map<String, dynamic>.from(ov['site'] as Map);
        _siteWorkers = (ov['workers'] as List?) ?? [];
        _todaySummary = ov['todaySummary'] is Map ? Map<String, dynamic>.from(ov['todaySummary'] as Map) : {};
        _totalMonthSalary = (num.tryParse(ov['totalMonthSalary']?.toString() ?? '0') ?? 0).toDouble();
        _toolsAndMaterials = (ov['toolsAndMaterials'] as List?) ?? [];
        _measurements = (ov['measurements'] as List?) ?? [];
        _products = results[1] is List ? results[1] as List : [];
        _allWorkers = results[2] is List ? results[2] as List : [];
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  void _showAssignOrAddWorkerSheet(AppStrings s) {
    final otherWorkers = _allWorkers.where((w) => w['siteId']?.toString() != _siteId).toList();
    bool addNewMode = otherWorkers.isEmpty;
    final nameCtrl = TextEditingController();
    final desigCtrl = TextEditingController(text: 'Welder');
    final phoneCtrl = TextEditingController(text: initialIndiaPhoneText());
    final wageCtrl = TextEditingController(text: '800');
    String salaryType = 'DAILY';
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.addEmployeeToSite, style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                if (otherWorkers.isNotEmpty) ...[
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(value: false, label: Text(s.assignExistingWorker, style: const TextStyle(fontSize: 12))),
                      ButtonSegment(value: true, label: Text(s.addWorker, style: const TextStyle(fontSize: 12))),
                    ],
                    selected: {addNewMode},
                    onSelectionChanged: (sel) => setSheet(() => addNewMode = sel.first),
                  ),
                  const SizedBox(height: 14),
                ],
                if (!addNewMode) ...[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 340),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: otherWorkers.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (c, idx) {
                        final w = otherWorkers[idx] as Map<String, dynamic>;
                        final currSite = w['site']?['name']?.toString();
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                          leading: CircleAvatar(
                            backgroundColor: AppColors.primaryLight.withValues(alpha: 0.14),
                            child: Text(
                              (w['name'] ?? 'W').toString().substring(0, 1).toUpperCase(),
                              style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primaryDark),
                            ),
                          ),
                          title: Text((w['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(
                            '${w['designation'] ?? ''}${currSite != null ? ' • $currSite' : ' • ${s.unassigned}'}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 34),
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            onPressed: saving
                                ? null
                                : () async {
                                    setSheet(() => saving = true);
                                    final messenger = ScaffoldMessenger.of(context);
                                    try {
                                      await ref.read(apiClientProvider).patch('/api/workers/${w['id']}', data: {'siteId': _siteId});
                                      if (ctx.mounted) Navigator.of(ctx, rootNavigator: true).pop();
                                      _loadData(silent: true);
                                      messenger.showSnackBar(
                                        SnackBar(content: Text(s.t('Employee assigned to ${_site['name']}', '${w['name']} को ${_site['name']} पर जोड़ा गया'))),
                                      );
                                    } catch (e) {
                                      setSheet(() => saving = false);
                                      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                                    }
                                  },
                            child: Text(s.t('Assign', 'जोड़ें'), style: const TextStyle(fontSize: 12)),
                          ),
                        );
                      },
                    ),
                  ),
                ] else ...[
                  TextField(controller: nameCtrl, decoration: InputDecoration(labelText: s.fullName)),
                  const SizedBox(height: 10),
                  TextField(controller: desigCtrl, decoration: InputDecoration(labelText: s.designation)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: s.phone,
                      hintText: '+91 9876543210',
                      prefixIcon: const Icon(Icons.phone_outlined, size: 19),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: salaryType,
                          decoration: InputDecoration(labelText: s.salaryType),
                          items: const [
                            DropdownMenuItem(value: 'DAILY', child: Text('DAILY')),
                            DropdownMenuItem(value: 'MONTHLY', child: Text('MONTHLY')),
                            DropdownMenuItem(value: 'CONTRACT', child: Text('CONTRACT')),
                          ],
                          onChanged: (v) => setSheet(() => salaryType = v ?? 'DAILY'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(controller: wageCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: s.basicWage)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: saving
                        ? null
                        : () async {
                            final normalizedPhone = normalizeIndiaPhoneForSave(phoneCtrl.text);
                            if (nameCtrl.text.trim().isEmpty || normalizedPhone.isEmpty) return;
                            setSheet(() => saving = true);
                            final messenger = ScaffoldMessenger.of(context);
                            try {
                              await ref.read(apiClientProvider).post('/api/workers', data: {
                                'name': nameCtrl.text.trim(),
                                'designation': desigCtrl.text.trim(),
                                'phone': normalizedPhone,
                                'salaryType': salaryType,
                                'basicSalary': double.tryParse(wageCtrl.text) ?? 0,
                                'joiningDate': DateFormat('yyyy-MM-dd').format(DateTime.now()),
                                'status': 'ACTIVE',
                                'siteId': _siteId,
                              });
                              FocusManager.instance.primaryFocus?.unfocus();
                              if (ctx.mounted) Navigator.of(ctx, rootNavigator: true).pop();
                              _loadData(silent: true);
                            } catch (e) {
                              setSheet(() => saving = false);
                              messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                            }
                          },
                    child: Text(s.saveEmployee),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAllocateOrRequestToolSheet(AppStrings s, bool isAdmin) {
    if (_products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.t('No tools or products found in Inventory', 'इन्वेंटरी में कोई टूल या सामग्री नहीं मिली'))),
      );
      return;
    }

    String selectedProdId = _products.first['id'].toString();
    final qtyCtrl = TextEditingController(text: '1');
    final reasonCtrl = TextEditingController();
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isAdmin ? s.allocateToolMaterial : s.requestMaterial,
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: selectedProdId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: s.t('Tool / Machine / Material *', 'टूल / मशीन / सामग्री *'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  ),
                  items: _products.map((p) {
                    final stock = p['stockQty'] ?? 0;
                    final unit = p['unit'] ?? '';
                    return DropdownMenuItem<String>(
                      value: p['id'].toString(),
                      child: Text(
                        '${p['name']} (${s.t('Stock', 'स्टॉक')}: $stock $unit)',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (v) => setSheet(() => selectedProdId = v ?? selectedProdId),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: '${s.t('Quantity', 'मात्रा')} *',
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  decoration: InputDecoration(
                    labelText: s.t('Purpose / Notes (Optional)', 'उपयोग / विवरण (वैकल्पिक)'),
                    hintText: s.t('e.g. Pipeline welding work', 'उदा. पाइपलाइन वेल्डिंग कार्य'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final qty = double.tryParse(qtyCtrl.text) ?? 0;
                          if (qty <= 0) return;
                          setSheet(() => saving = true);
                          final messenger = ScaffoldMessenger.of(context);
                          final user = ref.read(authProvider).user;
                          try {
                            if (isAdmin) {
                              await ref.read(apiClientProvider).post('/api/inventory/allocate', data: {
                                'siteId': _siteId,
                                'productId': selectedProdId,
                                'qty': qty,
                                'reason': reasonCtrl.text.trim(),
                                'allocatedBy': user?.name ?? 'Admin',
                                'createdByUserId': user?.id ?? 'admin',
                              });
                            } else {
                              await ref.read(apiClientProvider).post('/api/material-issues', data: {
                                'siteId': _siteId,
                                'productId': selectedProdId,
                                'qty': qty,
                                'reason': reasonCtrl.text.trim(),
                                'createdByUserId': user?.id,
                                'createdByName': user?.name ?? 'Site Manager',
                              });
                            }
                            FocusManager.instance.primaryFocus?.unfocus();
                            if (ctx.mounted) Navigator.of(ctx, rootNavigator: true).pop();
                            _loadData(silent: true);
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  isAdmin
                                      ? s.t('Tool/material allocated to site!', 'टूल/सामग्री साइट पर भेज दी गई!')
                                      : s.t('Request sent to Admin for approval!', 'अनुरोध एडमिन की स्वीकृति के लिए भेजा गया!'),
                                ),
                              ),
                            );
                          } catch (e) {
                            setSheet(() => saving = false);
                            messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                          }
                        },
                  child: saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(isAdmin ? s.allocateToolMaterial : s.submitMaterialReq),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _returnToolToStock(Map<String, dynamic> issue, AppStrings s) async {
    final prodName = issue['product']?['name']?.toString() ?? 'Item';
    final qty = issue['qty'] ?? 0;
    final unit = issue['product']?['unit'] ?? '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.returnToStock),
        content: Text(
          s.t(
            'Return $prodName ($qty $unit) from ${_site['name']} back to Warehouse Stock?',
            'क्या आप $prodName ($qty $unit) को ${_site['name']} साइट से वापस गोदाम स्टॉक में लेना चाहते हैं?',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.returnToStock)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(apiClientProvider).post('/api/inventory/return', data: {'issueId': issue['id']});
      _loadData(silent: true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _removeFromSite(Map<String, dynamic> worker, AppStrings s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.removeFromSite),
        content: Text(
          s.t(
            'Remove ${worker['name']} from ${_site['name']}? (Their profile & salary records remain intact)',
            'क्या आप ${worker['name']} को ${_site['name']} साइट से हटाना चाहते हैं? (उनका प्रोफ़ाइल और सैलरी रिकॉर्ड सुरक्षित रहेगा)',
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
    if (ok != true) return;
    try {
      await ref.read(apiClientProvider).patch('/api/workers/${worker['id']}', data: {'siteId': null});
      _loadData(silent: true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Color _attColor(String st) {
    if (st == 'PRESENT') return AppColors.success;
    if (st == 'ABSENT') return AppColors.danger;
    if (st == 'HALF_DAY') return AppColors.amber;
    return AppColors.lightTextMuted;
  }

  String _attLabel(String st, AppStrings s) {
    if (st == 'PRESENT') return s.present;
    if (st == 'ABSENT') return s.absent;
    if (st == 'HALF_DAY') return s.halfDay;
    return s.t('Unmarked', 'बाकी');
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(ref.watch(localeProvider));
    final isAdmin = ref.watch(authProvider).user?.isAdmin ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final primary = isDark ? AppColors.primaryDark : AppColors.primaryLight;

    final contract = _site['contract'] is Map ? _site['contract'] as Map : null;
    final accesses = (_site['siteAccess'] as List?) ?? const [];
    final managers = accesses.where((a) => a is Map && a['user'] is Map).map((a) => a['user'] as Map).toList();
    final approvedTools = _toolsAndMaterials.where((t) => t['approvalStatus'] == 'APPROVED').toList();

    final presentToday = _todaySummary['present'] ?? 0;
    final totalActive = _todaySummary['totalActive'] ?? _siteWorkers.where((w) => w['status'] == 'ACTIVE').length;

    return Scaffold(
      appBar: AppBar(title: Text(_site['name']?.toString() ?? s.siteDetails)),
      floatingActionButton: _tabCtrl.index == 0 && isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => _showAssignOrAddWorkerSheet(s),
              icon: const Icon(Icons.person_add_outlined),
              label: Text(s.addEmployeeToSite),
            )
          : _tabCtrl.index == 1
              ? FloatingActionButton.extended(
                  onPressed: () => _showAllocateOrRequestToolSheet(s, isAdmin),
                  icon: Icon(isAdmin ? Icons.build_outlined : Icons.add_shopping_cart_outlined),
                  label: Text(isAdmin ? s.allocateToolMaterial : s.requestMaterial),
                )
              : null,
      body: Column(
        children: [
          // Top Site Overview KPI Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AppColors.amber.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(Icons.location_on_outlined, color: AppColors.amber, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_site['name']?.toString() ?? 'Site', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                              if (_site['location'] != null && _site['location'].toString().trim().isNotEmpty)
                                Text(_site['location'].toString(), style: TextStyle(fontSize: 12.5, color: muted)),
                            ],
                          ),
                        ),
                        StatusBadge(label: '$totalActive ${s.t('Staff', 'कर्मचारी')}', color: AppColors.success),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _MiniSiteKpi(
                          label: s.t('Today', 'आज हाज़िरी'),
                          value: '$presentToday/$totalActive',
                          color: AppColors.success,
                        ),
                        const SizedBox(width: 8),
                        _MiniSiteKpi(
                          label: s.monthEarnedLabel,
                          value: Formatters.inr(_totalMonthSalary),
                          color: primary,
                        ),
                        const SizedBox(width: 8),
                        _MiniSiteKpi(
                          label: s.t('Tools/Mat', 'टूल्स/माल'),
                          value: '${approvedTools.length}',
                          color: AppColors.amber,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          TabBar(
            controller: _tabCtrl,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: '${s.employeesAndSalary} (${_siteWorkers.length})'),
              Tab(text: '${s.toolsAndMaterials} (${_toolsAndMaterials.length})'),
              Tab(text: s.siteSummaryTab),
            ],
          ),

          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabCtrl,
                    children: [
                      // TAB 1: Employees, Today's Attendance & Live Month Earned Salary
                      RefreshIndicator(
                        onRefresh: () => _loadData(),
                        child: _siteWorkers.isEmpty
                            ? ListView(
                                children: [
                                  const SizedBox(height: 40),
                                  EmptyStateView(
                                    icon: Icons.groups_outlined,
                                    title: s.t('No employees on this site', 'इस साइट पर कोई कर्मचारी नहीं है'),
                                    subtitle: isAdmin
                                        ? s.t('Tap Add / Assign Employee below.', 'कर्मचारी जोड़ने के लिए नीचे बटन दबाएँ।')
                                        : s.t('Contact Admin to assign workers.', 'कर्मचारी असाइन करने के लिए एडमिन से संपर्क करें।'),
                                  ),
                                ],
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                                itemCount: _siteWorkers.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 10),
                                itemBuilder: (ctx, i) {
                                  final w = Map<String, dynamic>.from(_siteWorkers[i] as Map);
                                  final name = (w['name'] ?? 'Worker').toString();
                                  final todaySt = (w['todayStatus'] ?? 'UNMARKED').toString();
                                  final presentDays = (w['monthPresentDays'] ?? 0).toString();
                                  final otHrs = (w['monthOtHours'] ?? 0).toString();
                                  final monthSalary = num.tryParse(w['monthEarnedSalary']?.toString() ?? '0') ?? 0;

                                  return Card(
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(14),
                                      onTap: () async {
                                        await context.push('/worker-detail', extra: w);
                                        if (mounted) _loadData(silent: true);
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Column(
                                          children: [
                                            Row(
                                              children: [
                                                CircleAvatar(
                                                  radius: 21,
                                                  backgroundColor: AppColors.primaryLight.withValues(alpha: 0.14),
                                                  child: Text(
                                                    name.substring(0, 1).toUpperCase(),
                                                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primaryDark),
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                                                      Text(
                                                        (w['designation'] ?? 'Staff').toString(),
                                                        style: TextStyle(fontSize: 12.5, color: muted),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                StatusBadge(
                                                  label: _attLabel(todaySt, s),
                                                  color: _attColor(todaySt),
                                                ),
                                                if (isAdmin)
                                                  IconButton(
                                                    onPressed: () => _removeFromSite(w, s),
                                                    icon: const Icon(Icons.person_remove_outlined, color: AppColors.danger, size: 19),
                                                    tooltip: s.removeFromSite,
                                                    visualDensity: VisualDensity.compact,
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 10),
                                            const Divider(height: 1),
                                            const SizedBox(height: 8),
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Text(
                                                  '${s.t('Month', 'माह')}: ${presentDays}d ${s.present} • ${otHrs}h OT',
                                                  style: TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w600),
                                                ),
                                                Text(
                                                  '${s.t('Salary', 'वेतन')}: ${Formatters.inr(monthSalary)}',
                                                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: primary),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),

                      // TAB 2: Tools, Machinery & Materials Allocated/Used on Site
                      RefreshIndicator(
                        onRefresh: () => _loadData(),
                        child: _toolsAndMaterials.isEmpty
                            ? ListView(
                                children: [
                                  const SizedBox(height: 40),
                                  EmptyStateView(
                                    icon: Icons.build_circle_outlined,
                                    title: s.t('No tools or materials on site', 'इस साइट पर कोई टूल या सामग्री नहीं है'),
                                    subtitle: isAdmin
                                        ? s.t('Tap Allocate Tool / Material to send welding machines, cutters, rods, etc.', 'वेल्डिंग मशीन, कटर, रॉड आदि भेजने के लिए नीचे बटन दबाएँ।')
                                        : s.t('Tap Request Site Material if you need tools or supplies.', 'टूल या सामग्री मँगवाने के लिए नीचे बटन दबाएँ।'),
                                  ),
                                ],
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                                itemCount: _toolsAndMaterials.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 10),
                                itemBuilder: (ctx, i) {
                                  final item = Map<String, dynamic>.from(_toolsAndMaterials[i] as Map);
                                  final prod = item['product'] as Map? ?? {};
                                  final st = (item['approvalStatus'] ?? 'PENDING').toString();
                                  final stCol = st == 'APPROVED'
                                      ? AppColors.success
                                      : (st == 'REJECTED' ? AppColors.danger : AppColors.amber);
                                  final dt = item['createdAt'] != null
                                      ? DateFormat('dd MMM yyyy').format(DateTime.parse(item['createdAt'].toString()))
                                      : '';
                                  final cat = prod['category']?.toString();

                                  return Card(
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                width: 38,
                                                height: 38,
                                                decoration: BoxDecoration(
                                                  color: stCol.withValues(alpha: 0.12),
                                                  borderRadius: BorderRadius.circular(10),
                                                ),
                                                child: Icon(Icons.precision_manufacturing_outlined, color: stCol, size: 20),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      prod['name']?.toString() ?? 'Equipment / Material',
                                                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                                    ),
                                                    Text(
                                                      '${s.t('Qty', 'मात्रा')}: ${item['qty'] ?? 0} ${prod['unit'] ?? ''}${cat != null && cat.isNotEmpty ? ' • $cat' : ''}',
                                                      style: TextStyle(fontSize: 12.5, color: muted, fontWeight: FontWeight.w600),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              StatusBadge(label: st, color: stCol),
                                            ],
                                          ),
                                          if ((item['reason'] ?? '').toString().isNotEmpty || dt.isNotEmpty) ...[
                                            const SizedBox(height: 8),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    '${item['reason'] ?? ''} • $dt (${item['createdByName'] ?? 'ERP'})',
                                                    style: TextStyle(fontSize: 12, color: muted),
                                                  ),
                                                ),
                                                if (isAdmin && st == 'APPROVED')
                                                  TextButton.icon(
                                                    onPressed: () => _returnToolToStock(item, s),
                                                    icon: const Icon(Icons.assignment_return_outlined, size: 15),
                                                    label: Text(s.returnToStock, style: const TextStyle(fontSize: 11.5)),
                                                    style: TextButton.styleFrom(
                                                      visualDensity: VisualDensity.compact,
                                                      padding: const EdgeInsets.symmetric(horizontal: 8),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),

                      // TAB 3: Site Summary (Contract, Managers, BOQ)
                      ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
                        children: [
                          if (contract != null)
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(s.contract, style: TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${contract['contractNumber'] ?? ''} • ${contract['name'] ?? ''}',
                                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                                    ),
                                    if (contract['description'] != null) ...[
                                      const SizedBox(height: 4),
                                      Text(contract['description'].toString(), style: TextStyle(fontSize: 12.5, color: muted)),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(height: 12),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s.siteManager, style: TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 8),
                                  if (managers.isEmpty)
                                    Text(
                                      s.t('No site manager assigned yet', 'अभी कोई साइट मैनेजर असाइन नहीं है'),
                                      style: TextStyle(fontSize: 13, color: muted),
                                    )
                                  else
                                    ...managers.map((m) => Padding(
                                          padding: const EdgeInsets.only(bottom: 6),
                                          child: Row(
                                            children: [
                                              CircleAvatar(
                                                radius: 16,
                                                backgroundColor: primary.withValues(alpha: 0.14),
                                                child: Text(
                                                  (m['name'] ?? 'M').toString().substring(0, 1).toUpperCase(),
                                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: primary),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text((m['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                                                    Text(
                                                      '${m['email'] ?? ''}${(m['phone'] ?? '').toString().isNotEmpty ? ' • ${m['phone']}' : ''}',
                                                      style: TextStyle(fontSize: 12, color: muted),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        )),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Card(
                            child: ListTile(
                              leading: const Icon(Icons.straighten_outlined, color: AppColors.amber),
                              title: Text(s.tabMeasurements, style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text(
                                '${_measurements.length} ${s.t('BOQ entries logged on this site', 'BOQ माप प्रविष्टियाँ')}',
                                style: TextStyle(fontSize: 12.5, color: muted),
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => context.go('/ops'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _MiniSiteKpi extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MiniSiteKpi({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.22)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: color), overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: color)),
            ),
          ],
        ),
      ),
    );
  }
}
