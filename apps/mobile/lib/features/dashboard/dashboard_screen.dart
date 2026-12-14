import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/app_config.dart';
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

      final results = await Future.wait([
        api.get('/api/dashboard'),
        if (user?.isAdmin ?? true)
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

  Future<void> _showAddSiteSheet() async {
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
                Text('Add New Site', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Site Name *', hintText: 'e.g. Amrit Sugar Mill'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locCtrl,
                  decoration: const InputDecoration(labelText: 'Location', hintText: 'e.g. Mandya, Karnataka'),
                ),
                if (contracts.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: selectedContractId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Contract'),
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
                      messenger.showSnackBar(const SnackBar(content: Text('Site added successfully!')));
                    } catch (e) {
                      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                    }
                  },
                  child: const Text('Save Site'),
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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Material request $status')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final isAdmin = user?.isAdmin ?? true;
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
                          'Welcome, ${user?.name ?? "Team"}',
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
                                '${AppConfig.companyName} • Live Sync',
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
                    label: isAdmin ? 'Admin' : 'Site Mgr',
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
                    OutlinedButton(onPressed: _loadDashboard, child: const Text('Retry')),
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
                      title: "Today's Attendance",
                      value: '${_data?['presentWorkersCount'] ?? 0} / ${_data?['totalWorkersCount'] ?? 0}',
                      subtitle: 'Workers on site',
                      icon: Icons.how_to_reg_outlined,
                      accentColor: AppColors.success,
                      onTap: () => context.go('/attendance'),
                    ),
                  ),
                  SizedBox(
                    width: itemW,
                    child: KpiCard(
                      title: 'Active Sites',
                      value: '${_data?['activeSitesCount'] ?? 0}',
                      subtitle: 'Erection & piping',
                      icon: Icons.location_on_outlined,
                      accentColor: AppColors.amber,
                      onTap: () => context.go('/ops'),
                    ),
                  ),
                  if (isAdmin) ...[
                    SizedBox(
                      width: itemW,
                      child: KpiCard(
                        title: 'Monthly Revenue',
                        value: Formatters.inr((_data?['monthlySales'] ?? 0) as num),
                        subtitle: 'Current billing',
                        icon: Icons.currency_rupee,
                        accentColor: AppColors.primaryDark,
                        onTap: () => context.go('/invoices'),
                      ),
                    ),
                    SizedBox(
                      width: itemW,
                      child: KpiCard(
                        title: 'Pending Invoices',
                        value: '${_data?['pendingCount'] ?? 0}',
                        subtitle: 'Awaiting payment',
                        icon: Icons.receipt_long_outlined,
                        accentColor: AppColors.danger,
                        onTap: () => context.go('/invoices'),
                      ),
                    ),
                  ],
                ];
                return Wrap(spacing: 12, runSpacing: 12, children: kpiCards);
              },
            ),
            const SizedBox(height: 22),

            // Quick Actions
            const Text(
              'Quick Actions',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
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
                        label: 'Mark Attendance',
                        color: AppColors.success,
                        onTap: () => context.go('/attendance'),
                      ),
                    ),
                    SizedBox(
                      width: itemW,
                      child: _QuickActionTile(
                        icon: Icons.receipt_outlined,
                        label: 'Salary Slips',
                        color: AppColors.primaryDark,
                        onTap: () => context.push('/payroll'),
                      ),
                    ),
                    SizedBox(
                      width: itemW,
                      child: _QuickActionTile(
                        icon: Icons.workspace_premium_outlined,
                        label: 'Certificates',
                        color: AppColors.amber,
                        onTap: () => context.push('/certificates'),
                      ),
                    ),
                    SizedBox(
                      width: itemW,
                      child: _QuickActionTile(
                        icon: Icons.groups_outlined,
                        label: 'Employees',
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
                'Pending Approvals (${_pendingIssues.length})',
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
                              const StatusBadge(label: 'Pending', color: AppColors.amber),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text('Site: $siteName • By: ${issue['createdByName'] ?? 'Manager'}',
                              style: TextStyle(fontSize: 13, color: muted)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => _handleApproval(issue['id'], 'REJECTED'),
                                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                                  child: const Text('Reject'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton(
                                  onPressed: () => _handleApproval(issue['id'], 'APPROVED'),
                                  child: const Text('Approve'),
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

            // Active Sites Overview
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Active Sites', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Row(
                  children: [
                    if (isAdmin)
                      TextButton.icon(
                        onPressed: _showAddSiteSheet,
                        icon: const Icon(Icons.add_location_alt_outlined, size: 17),
                        label: const Text('Add Site'),
                      ),
                    TextButton(onPressed: () => context.go('/ops'), child: const Text('Site Ops')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 6),
            if ((_data?['sitesList'] is List) && (_data!['sitesList'] as List).isNotEmpty)
              ...(_data!['sitesList'] as List).map((s) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        onTap: () => context.go('/ops'),
                        leading: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.amber.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.location_on_outlined, size: 19, color: AppColors.amber),
                        ),
                        title: Text(
                          s['name']?.toString() ?? 'Site',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                        ),
                        subtitle: Text(
                          s['location']?.toString() ?? 'Engineering Site',
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                        trailing: Icon(Icons.chevron_right, color: muted),
                      ),
                    ),
                  ))
            else
              Card(
                child: ListTile(
                  leading: const Icon(Icons.location_off_outlined, color: AppColors.amber),
                  title: const Text('No sites added yet', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: Text('Tap Add Site to register your first location', style: TextStyle(fontSize: 12, color: muted)),
                  trailing: isAdmin
                      ? FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 36)),
                          onPressed: _showAddSiteSheet,
                          child: const Text('Add Site'),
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
