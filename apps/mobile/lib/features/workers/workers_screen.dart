import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/realtime/realtime_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/industrial_widgets.dart';
import '../auth/auth_provider.dart';

class WorkersScreen extends ConsumerStatefulWidget {
  const WorkersScreen({super.key});

  @override
  ConsumerState<WorkersScreen> createState() => _WorkersScreenState();
}

class _WorkersScreenState extends ConsumerState<WorkersScreen> {
  List<dynamic> _workers = [];
  String _search = '';
  bool _loading = true;
  RealtimeSyncHandle? _syncHandle;

  @override
  void initState() {
    super.initState();
    _loadWorkers();
    _syncHandle = subscribeToTables(['Worker'], () {
      if (mounted) _loadWorkers(silent: true);
    });
  }

  @override
  void dispose() {
    _syncHandle?.dispose();
    super.dispose();
  }

  Future<void> _loadWorkers({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final api = ref.read(apiClientProvider);
      final res = await api.get('/api/workers');
      if (mounted) {
        setState(() {
          _workers = res is List ? res : [];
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

  void _showAddWorkerSheet(AppStrings s) {
    final nameCtrl = TextEditingController();
    final desigCtrl = TextEditingController(text: 'Welder');
    final phoneCtrl = TextEditingController();
    final wageCtrl = TextEditingController(text: '800');
    String salaryType = 'DAILY';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.addEmployee, style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 14),
                TextField(controller: nameCtrl, decoration: InputDecoration(labelText: s.fullName)),
                const SizedBox(height: 10),
                TextField(controller: desigCtrl, decoration: InputDecoration(labelText: s.designation)),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(labelText: s.phone),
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
                        onChanged: (v) => setModalState(() => salaryType = v ?? 'DAILY'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: wageCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: s.basicWage),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty || phoneCtrl.text.trim().isEmpty) return;
                    try {
                      final api = ref.read(apiClientProvider);
                      await api.post('/api/workers', data: {
                        'name': nameCtrl.text.trim(),
                        'designation': desigCtrl.text.trim(),
                        'phone': phoneCtrl.text.trim(),
                        'salaryType': salaryType,
                        'basicSalary': double.tryParse(wageCtrl.text) ?? 0,
                        'joiningDate': DateFormat('yyyy-MM-dd').format(DateTime.now()),
                        'status': 'ACTIVE',
                      });
                      if (ctx.mounted) Navigator.pop(ctx);
                      _loadWorkers(silent: true);
                    } catch (e) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
                      }
                    }
                  },
                  child: Text(s.saveEmployee),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _removeWorker(Map<String, dynamic> w) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Worker?'),
        content: Text('Remove ${w['name']} from active workforce?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(apiClientProvider).delete('/api/workers/${w['id']}');
      _loadWorkers(silent: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${w['name']} removed')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(ref.watch(localeProvider));
    final isAdmin = ref.watch(authProvider).user?.isAdmin ?? true;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    final filtered = _workers.where((w) {
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      return (w['name']?.toString().toLowerCase().contains(q) ?? false) ||
          (w['designation']?.toString().toLowerCase().contains(q) ?? false);
    }).toList();

    return Scaffold(
      appBar: AppBar(title: Text(s.employeesDirectory)),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => _showAddWorkerSheet(s),
              icon: const Icon(Icons.person_add_outlined),
              label: Text(s.addWorker),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                isDense: true,
                hintText: s.searchEmployees,
                prefixIcon: const Icon(Icons.search, size: 18),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? const EmptyStateView(
                        icon: Icons.groups_outlined,
                        title: 'No employees found',
                        subtitle: 'Tap Add Worker to register a new employee.',
                      )
                    : RefreshIndicator(
                        onRefresh: () => _loadWorkers(),
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (ctx, i) {
                            final w = filtered[i];
                            final active = w['status'] == 'ACTIVE';
                            return Card(
                              child: ListTile(
                                onTap: () => context.push('/worker-detail', extra: w),
                                leading: CircleAvatar(
                                  backgroundColor: AppColors.primaryLight.withValues(alpha: 0.12),
                                  child: Text(
                                    (w['name']?.toString() ?? 'W').substring(0, 1).toUpperCase(),
                                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primaryDark),
                                  ),
                                ),
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        w['name']?.toString() ?? 'Worker',
                                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                                      ),
                                    ),
                                    StatusBadge(
                                      label: w['status']?.toString() ?? 'ACTIVE',
                                      color: active ? AppColors.success : AppColors.amber,
                                    ),
                                  ],
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    '${w['designation'] ?? 'Staff'} • ${Formatters.inr(num.tryParse(w['basicSalary']?.toString() ?? '0') ?? 0)}/${w['salaryType'] ?? 'DAILY'}\nTap to view earned salary & edit',
                                    style: TextStyle(fontSize: 12.5, color: muted),
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (isAdmin)
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, color: AppColors.danger, size: 20),
                                        tooltip: 'Remove Worker',
                                        onPressed: () => _removeWorker(w as Map<String, dynamic>),
                                      ),
                                    Icon(Icons.chevron_right, color: muted),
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
