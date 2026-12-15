import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/realtime/realtime_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/industrial_widgets.dart';
import '../auth/auth_provider.dart';

class OpsScreen extends ConsumerStatefulWidget {
  const OpsScreen({super.key});

  @override
  ConsumerState<OpsScreen> createState() => _OpsScreenState();
}

class _OpsScreenState extends ConsumerState<OpsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  List<dynamic> _issues = [];
  List<dynamic> _measurements = [];
  List<dynamic> _expenses = [];
  List<dynamic> _sites = [];
  List<dynamic> _products = [];
  bool _loading = true;
  RealtimeSyncHandle? _syncHandle;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _loadAll();
    _syncHandle = subscribeToTables(['MaterialIssue', 'MeasurementSheet', 'Expense'], () {
      if (mounted) _loadAll(silent: true);
    });
  }

  @override
  void dispose() {
    _syncHandle?.dispose();
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final api = ref.read(apiClientProvider);
      final results = await Future.wait([
        api.get('/api/material-issues').catchError((_) => []),
        api.get('/api/measurement-sheets').catchError((_) => []),
        api.get('/api/expenses').catchError((_) => []),
        api.get('/api/sites').catchError((_) => []),
        api.get('/api/products').catchError((_) => []),
      ]);
      if (!mounted) return;
      setState(() {
        _issues = results[0] is List ? results[0] as List : [];
        _measurements = results[1] is List ? results[1] as List : [];
        _expenses = results[2] is List ? results[2] as List : [];
        _sites = results[3] is List ? results[3] as List : [];
        _products = results[4] is List ? results[4] as List : [];
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showNewMaterialSheet() {
    if (_sites.isEmpty || _products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sites and products required')));
      return;
    }
    String siteId = _sites.first['id'].toString();
    String prodId = _products.first['id'].toString();
    final qtyCtrl = TextEditingController(text: '10');
    final reasonCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Request Site Material', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: siteId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Site'),
              items: _sites.map((s) => DropdownMenuItem(value: s['id'].toString(), child: Text(s['name']?.toString() ?? 'Site', overflow: TextOverflow.ellipsis))).toList(),
              onChanged: (v) => siteId = v ?? siteId,
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: prodId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Material / Product'),
              items: _products.map((p) => DropdownMenuItem(value: p['id'].toString(), child: Text(p['name']?.toString() ?? 'Item', overflow: TextOverflow.ellipsis))).toList(),
              onChanged: (v) => prodId = v ?? prodId,
            ),
            const SizedBox(height: 10),
            TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Quantity')),
            const SizedBox(height: 10),
            TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Purpose / Notes')),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                final user = ref.read(authProvider).user;
                try {
                  await ref.read(apiClientProvider).post('/api/material-issues', data: {
                    'siteId': siteId,
                    'productId': prodId,
                    'qty': double.tryParse(qtyCtrl.text) ?? 1,
                    'reason': reasonCtrl.text.trim(),
                    'createdByUserId': user?.id,
                    'createdByName': user?.name ?? 'Mobile User',
                  });
                  if (ctx.mounted) Navigator.pop(ctx);
                  _loadAll(silent: true);
                } catch (e) {
                  if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
                }
              },
              child: const Text('Submit Material Request'),
            ),
          ],
        ),
      ),
    );
  }

  void _showNewExpenseSheet() {
    final catCtrl = TextEditingController(text: 'Site Travel & Fuel');
    final amtCtrl = TextEditingController();
    final notesCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Log Expense', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            TextField(controller: catCtrl, decoration: const InputDecoration(labelText: 'Category')),
            const SizedBox(height: 10),
            TextField(controller: amtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount (₹)')),
            const SizedBox(height: 10),
            TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'Notes')),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                try {
                  await ref.read(apiClientProvider).post('/api/expenses', data: {
                    'category': catCtrl.text.trim(),
                    'amount': double.tryParse(amtCtrl.text) ?? 0,
                    'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
                    'notes': notesCtrl.text.trim(),
                  });
                  if (ctx.mounted) Navigator.pop(ctx);
                  _loadAll(silent: true);
                } catch (e) {
                  if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
                }
              },
              child: const Text('Save Expense'),
            ),
          ],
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
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          if (_tabCtrl.index == 0) {
            _showNewMaterialSheet();
          } else if (_tabCtrl.index == 2) {
            _showNewExpenseSheet();
          }
        },
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          TabBar(
            controller: _tabCtrl,
            tabs: [
              Tab(text: s.tabMaterials),
              Tab(text: s.tabMeasurements),
              Tab(text: s.tabExpenses),
            ],
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabCtrl,
                    children: [
                      // Materials Tab
                      _issues.isEmpty
                          ? const EmptyStateView(
                              icon: Icons.inventory_2_outlined,
                              title: 'No material requests',
                              subtitle: 'Tap + to request materials for a site.',
                            )
                          : RefreshIndicator(
                              onRefresh: () => _loadAll(),
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                                itemCount: _issues.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 10),
                                itemBuilder: (ctx, i) {
                                  final item = _issues[i];
                                  final status = item['approvalStatus']?.toString() ?? 'PENDING';
                                  final color = status == 'APPROVED'
                                      ? AppColors.success
                                      : (status == 'REJECTED' ? AppColors.danger : AppColors.amber);
                                  return Card(
                                    child: ListTile(
                                      title: Text('${item['product']?['name'] ?? 'Material'} • ${item['qty'] ?? 0}',
                                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                                      subtitle: Text('${item['site']?['name'] ?? 'Site'} • ${item['reason'] ?? ''}',
                                          style: TextStyle(fontSize: 12, color: muted)),
                                      trailing: StatusBadge(label: status, color: color),
                                    ),
                                  );
                                },
                              ),
                            ),

                      // Measurements Tab
                      _measurements.isEmpty
                          ? const EmptyStateView(
                              icon: Icons.straighten_outlined,
                              title: 'No BOQ measurements',
                              subtitle: 'Measurement sheets logged from site appear here.',
                            )
                          : RefreshIndicator(
                              onRefresh: () => _loadAll(),
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                                itemCount: _measurements.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 10),
                                itemBuilder: (ctx, i) {
                                  final m = _measurements[i];
                                  return Card(
                                    child: ListTile(
                                      title: Text(m['boqItem']?.toString() ?? 'BOQ Item',
                                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                                      subtitle: Text('${m['site']?['name'] ?? 'Site'} • Qty: ${m['qty'] ?? 0}',
                                          style: TextStyle(fontSize: 12, color: muted)),
                                      trailing: Text(
                                        Formatters.inr(num.tryParse(m['amount']?.toString() ?? '0') ?? 0),
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),

                      // Expenses Tab
                      _expenses.isEmpty
                          ? const EmptyStateView(
                              icon: Icons.account_balance_wallet_outlined,
                              title: 'No expenses logged',
                              subtitle: 'Tap + to record travel, fuel, or site expenses.',
                            )
                          : RefreshIndicator(
                              onRefresh: () => _loadAll(),
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                                itemCount: _expenses.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 10),
                                itemBuilder: (ctx, i) {
                                  final e = _expenses[i];
                                  return Card(
                                    child: ListTile(
                                      title: Text(e['category']?.toString() ?? 'Expense',
                                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                                      subtitle: Text(e['notes']?.toString() ?? '',
                                          style: TextStyle(fontSize: 12, color: muted)),
                                      trailing: Text(
                                        Formatters.inr(num.tryParse(e['amount']?.toString() ?? '0') ?? 0),
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
