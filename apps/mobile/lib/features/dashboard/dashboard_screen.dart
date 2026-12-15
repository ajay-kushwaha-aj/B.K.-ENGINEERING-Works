import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/realtime/realtime_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/industrial_widgets.dart';
import '../auth/auth_provider.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  Map<String, dynamic>? _data;
  List<dynamic> _pendingIssues = [];
  bool _loading = true;
  String? _error;
  RealtimeSyncHandle? _syncHandle;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    _syncHandle = subscribeToTables(
      ['Attendance', 'MaterialIssue', 'Invoice', 'Payment', 'Site', 'Worker'],
      () {
        if (mounted) _loadDashboard(silent: true);
      },
    );
  }

  @override
  void dispose() {
    _syncHandle?.dispose();
    super.dispose();
  }

  Future<void> _loadDashboard({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final api = ref.read(apiClientProvider);
      final user = ref.read(authProvider).user;
      final isAdmin = user?.isAdmin ?? false;

      final results = await Future.wait([
        api.get('/api/dashboard'),
        if (isAdmin)
          api.get('/api/material-issues', query: {'status': 'PENDING'}).catchError((_) => [])
        else
          Future.value([]),
      ]);

      if (!mounted) return;
      setState(() {
        _data = results[0] is Map<String, dynamic> ? results[0] as Map<String, dynamic> : null;
        _pendingIssues = results[1] is List ? results[1] as List : [];
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _showAddSiteSheet(AppStrings s) async {
    List<dynamic> contracts = [];
    try {
      final res = await ref.read(apiClientProvider).get('/api/contracts');
      if (res is List) contracts = res;
    } catch (_) {}

    if (!mounted) return;
    final nameCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    String selectedContractId = contracts.isNotEmpty ? contracts.first['id'].toString() : '';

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
                Text(s.addNewSite, style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(labelText: s.siteName, hintText: 'e.g. Amrit Sugar Mill'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locCtrl,
                  decoration: InputDecoration(labelText: s.location, hintText: 'e.g. Mandya, Karnataka'),
                ),
                if (contracts.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: selectedContractId,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: s.contract),
                    items: contracts
                        .map((c) => DropdownMenuItem(
                              value: c['id'].toString(),
                              child: Text('${c['contractNumber']} • ${c['name']}', overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (v) => setModal(() => selectedContractId = v ?? ''),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty) return;
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      await ref.read(apiClientProvider).post('/api/sites', data: {
                        'name': nameCtrl.text.trim(),
                        'location': locCtrl.text.trim(),
                        if (selectedContractId.isNotEmpty) 'contractId': selectedContractId,
                      });
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _loadDashboard(silent: true);
                      messenger.showSnackBar(SnackBar(content: Text(s.t('Site added successfully!', 'साइट सफलतापूर्वक जुड़ गई!'))));
                    } catch (e) {
                      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                    }
                  },
                  child: Text(s.saveSite),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleApproval(String id, String status) async {
    HapticFeedback.mediumImpact();
    try {
      await ref.read(apiClientProvider).patch('/api/material-issues', data: {
        'id': id,
        'approvalStatus': status,
      });
      await _loadDashboard(silent: true);
      if (mounted) {
        final label = status == 'APPROVED' ? 'मंज़ूर' : 'रद्द';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings(ref.read(localeProvider)).t('Material request $status', 'सामान की माँग $label हो गई'))),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final s = AppStrings(ref.watch(localeProvider));
    final isAdmin = user?.isAdmin ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return RefreshIndicator(
      onRefresh: () => _loadDashboard(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Executive Welcome Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                    ),
                    child: ClipOval(
                      child: Image.asset('assets/logo.png', fit: BoxFit.contain),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${s.welcome}, ${user?.name ?? "Team"}',
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${s.appTitle} • ${s.liveSync}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12.5, color: muted),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  StatusBadge(
                    label: isAdmin ? s.admin : s.siteManager,
                    color: isAdmin ? AppColors.primaryDark : AppColors.amber,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(Icons.cloud_off_outlined, color: AppColors.danger, size: 32),
                    const SizedBox(height: 8),
                    Text(_error!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: _loadDashboard, child: Text(s.retry)),
                  ],
                ),
              ),
            )
          else ...[
            // 2x2 Responsive KPI Grid (adapts height to any screen width / font scale)
            LayoutBuilder(
              builder: (ctx, constraints) {
                final itemW = (constraints.maxWidth - 12) / 2;
                final kpiCards = <Widget>[
                  SizedBox(
                    width: itemW,
                    child: KpiCard(
                      title: s.todaysAttendance,
                      value: '${_data?['presentWorkersCount'] ?? 0} / ${_data?['totalWorkersCount'] ?? 0}',
                      subtitle: s.workersOnSite,
                      icon: Icons.how_to_reg_outlined,
                      accentColor: AppColors.success,
                      onTap: () => context.go('/attendance'),
                    ),
                  ),
                  SizedBox(
                    width: itemW,
                    child: KpiCard(
                      title: s.activeSites,
                      value: '${_data?['activeSitesCount'] ?? 0}',
                      subtitle: s.erectionPiping,
                      icon: Icons.location_on_outlined,
                      accentColor: AppColors.amber,
                      onTap: () => context.go('/ops'),
                    ),
                  ),
                  if (isAdmin) ...[
                    SizedBox(
                      width: itemW,
                      child: KpiCard(
                        title: s.monthlyRevenue,
                        value: Formatters.inr((_data?['monthlySales'] ?? 0) as num),
                        subtitle: s.currentBilling,
                        icon: Icons.currency_rupee,
                        accentColor: AppColors.primaryDark,
                        onTap: () => context.go('/invoices'),
                      ),
                    ),
                    SizedBox(
                      width: itemW,
                      child: KpiCard(
                        title: s.pendingInvoices,
                        value: '${_data?['pendingCount'] ?? 0}',
                        subtitle: s.awaitingPayment,
                        icon: Icons.receipt_long_outlined,
                        accentColor: AppColors.danger,
                        onTap: () => context.go('/invoices'),
                      ),
                    ),
                  ] else ...[
                    SizedBox(
                      width: itemW,
                      child: KpiCard(
                        title: s.pendingMaterialReqs,
                        value: '${_data?['pendingMaterialCount'] ?? 0}',
                        subtitle: s.awaitingApproval,
                        icon: Icons.inventory_2_outlined,
                        accentColor: AppColors.primaryDark,
                        onTap: () => context.go('/ops'),
                      ),
                    ),
                    SizedBox(
                      width: itemW,
                      child: KpiCard(
                        title: s.todaySiteSpend,
                        value: Formatters.inr(((_data?['todaySiteExpenses'] ?? 0) as num) + ((_data?['todaySiteAdvances'] ?? 0) as num)),
                        subtitle: s.expensesAndKharchi,
                        icon: Icons.account_balance_wallet_outlined,
                        accentColor: AppColors.danger,
                        onTap: () => context.go('/ops'),
                      ),
                    ),
                  ],
                ];
                return Wrap(spacing: 12, runSpacing: 12, children: kpiCards);
              },
            ),
            const SizedBox(height: 22),

            // Quick Actions
            Text(
              s.quickActions,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (ctx, constraints) {
                final itemW = (constraints.maxWidth - 10) / 2;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SizedBox(
                      width: itemW,
                      child: _QuickActionTile(
                        icon: Icons.fact_check_outlined,
                        label: s.markAttendance,
                        color: AppColors.success,
                        onTap: () => context.go('/attendance'),
                      ),
                    ),
                    if (isAdmin) ...[
                      SizedBox(
                        width: itemW,
                        child: _QuickActionTile(
                          icon: Icons.receipt_outlined,
                          label: s.salarySlips,
                          color: AppColors.primaryDark,
                          onTap: () => context.push('/payroll'),
                        ),
                      ),
                      SizedBox(
                        width: itemW,
                        child: _QuickActionTile(
                          icon: Icons.workspace_premium_outlined,
                          label: s.certificates,
                          color: AppColors.amber,
                          onTap: () => context.push('/certificates'),
                        ),
                      ),
                    ] else ...[
                      SizedBox(
                        width: itemW,
                        child: _QuickActionTile(
                          icon: Icons.payments_outlined,
                          label: s.tabAdvances,
                          color: AppColors.primaryDark,
                          onTap: () => context.go('/ops'),
                        ),
                      ),
                      SizedBox(
                        width: itemW,
                        child: _QuickActionTile(
                          icon: Icons.add_a_photo_outlined,
                          label: s.addProgressPhoto,
                          color: AppColors.amber,
                          onTap: () => context.go('/ops'),
                        ),
                      ),
                    ],
                    SizedBox(
                      width: itemW,
                      child: _QuickActionTile(
                        icon: Icons.groups_outlined,
                        label: s.employees,
                        color: Colors.indigo,
                        onTap: () => context.push('/workers'),
                      ),
                    ),
                  ],
                );
              },
            ),

            // Pending Material Approvals (Admin)
            if (isAdmin && _pendingIssues.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text(
                '${s.pendingApprovals} (${_pendingIssues.length})',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              ..._pendingIssues.map((issue) {
                final siteName = issue['site']?['name'] ?? 'Site';
                final prodName = issue['product']?['name'] ?? 'Material';
                final qty = issue['qty'] ?? 0;
                final unit = issue['product']?['unit'] ?? '';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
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
                                  '$prodName ($qty $unit)',
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                ),
                              ),
                              StatusBadge(label: s.t('Pending', 'लंबित'), color: AppColors.amber),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text('${s.t('Site', 'साइट')}: $siteName • ${issue['createdByName'] ?? 'Manager'}',
                              style: TextStyle(fontSize: 13, color: muted)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => _handleApproval(issue['id'], 'REJECTED'),
                                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                                  child: Text(s.reject),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton(
                                  onPressed: () => _handleApproval(issue['id'], 'APPROVED'),
                                  child: Text(s.approve),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],

            // Active Sites Overview (Admin: All Sites w/ counts; Site Manager: My Assigned Site Details)
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    isAdmin ? s.activeSites : s.mySiteDetails,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isAdmin)
                      TextButton.icon(
                        onPressed: () => _showAddSiteSheet(s),
                        icon: const Icon(Icons.add_location_alt_outlined, size: 17),
                        label: Text(s.addSite),
                      ),
                    TextButton(onPressed: () => context.go('/ops'), child: Text(s.navOps)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 6),
            if ((_data?['sitesList'] is List) && (_data!['sitesList'] as List).isNotEmpty)
              ...(_data!['sitesList'] as List).map((st) {
                final siteMap = Map<String, dynamic>.from(st as Map);
                final empCount = siteMap['employeeCount'] ?? 0;
                final toolsCount = siteMap['toolsCount'] ?? 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      onTap: () async {
                        await context.push('/site-detail', extra: siteMap);
                        if (mounted) _loadDashboard(silent: true);
                      },
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.amber.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.location_on_outlined, size: 20, color: AppColors.amber),
                      ),
                      title: Text(
                        siteMap['name']?.toString() ?? 'Site',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                      ),
                      subtitle: Text(
                        '${siteMap['location'] ?? s.erectionPiping} • $toolsCount ${s.t('Tools/Mat', 'टूल्स/माल')}',
                        style: TextStyle(fontSize: 12, color: muted),
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatusBadge(
                            label: '$empCount ${s.t('Staff', 'कर्मचारी')}',
                            color: AppColors.primaryDark,
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.chevron_right, color: muted),
                        ],
                      ),
                    ),
                  ),
                );
              })
            else
              Card(
                child: ListTile(
                  leading: const Icon(Icons.location_off_outlined, color: AppColors.amber),
                  title: Text(
                    isAdmin
                        ? s.noSitesAdded
                        : s.t('No site assigned yet', 'अभी कोई साइट असाइन नहीं है'),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    isAdmin
                        ? s.tapAddSite
                        : s.t('Contact Admin to assign you to a site.', 'साइट असाइन करने के लिए एडमिन से संपर्क करें।'),
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  trailing: isAdmin
                      ? FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 36)),
                          onPressed: () => _showAddSiteSheet(s),
                          child: Text(s.addSite),
                        )
                      : null,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
