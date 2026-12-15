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

class WorkersScreen extends ConsumerStatefulWidget {
  const WorkersScreen({super.key});

  @override
  ConsumerState<WorkersScreen> createState() => _WorkersScreenState();
}

class _WorkersScreenState extends ConsumerState<WorkersScreen> {
  List<dynamic> _workers = [];
  List<dynamic> _sites = [];
  String _selectedSiteFilter = 'ALL'; // ALL | UNASSIGNED | <siteId>
  String _search = '';
  bool _loading = true;
  RealtimeSyncHandle? _syncHandle;

  @override
  void initState() {
    super.initState();
    _loadWorkers();
    _syncHandle = subscribeToTables(['Worker', 'Site'], () {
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
      final user = ref.read(authProvider).user;
      final isAdmin = user?.isAdmin ?? false;
      final allowedSiteIds = user?.allowedSiteIds ?? const <String>[];

      if (!isAdmin && allowedSiteIds.isEmpty) {
        if (mounted) {
          setState(() {
            _workers = [];
            _sites = [];
            _loading = false;
          });
        }
        return;
      }

      final results = await Future.wait([
        api.get('/api/workers'),
        api.get('/api/sites'),
      ]);
      if (mounted) {
        setState(() {
          _workers = results[0] is List ? results[0] as List : [];
          _sites = results[1] is List ? results[1] as List : [];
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
    final phoneCtrl = TextEditingController(text: initialIndiaPhoneText());
    final wageCtrl = TextEditingController(text: '800');
    String salaryType = 'DAILY';
    String? selectedSiteId = _selectedSiteFilter != 'ALL' && _selectedSiteFilter != 'UNASSIGNED'
        ? _selectedSiteFilter
        : (_sites.isNotEmpty ? _sites.first['id'].toString() : null);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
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
                  decoration: InputDecoration(
                    labelText: s.phone,
                    hintText: '+91 9876543210',
                    prefixIcon: const Icon(Icons.phone_outlined, size: 19),
                  ),
                ),
                if (_sites.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String?>(
                    initialValue: selectedSiteId,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: s.t('Assign Site', 'साइट चुनें')),
                    items: [
                      DropdownMenuItem<String?>(value: null, child: Text(s.unassigned)),
                      ..._sites.map((st) => DropdownMenuItem<String?>(
                            value: st['id'].toString(),
                            child: Text(st['name']?.toString() ?? 'Site', overflow: TextOverflow.ellipsis),
                          )),
                    ],
                    onChanged: (v) => setModalState(() => selectedSiteId = v),
                  ),
                ],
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
                    final normalizedPhone = normalizeIndiaPhoneForSave(phoneCtrl.text);
                    if (nameCtrl.text.trim().isEmpty || normalizedPhone.isEmpty) return;
                    try {
                      final api = ref.read(apiClientProvider);
                      await api.post('/api/workers', data: {
                        'name': nameCtrl.text.trim(),
                        'designation': desigCtrl.text.trim(),
                        'phone': normalizedPhone,
                        'salaryType': salaryType,
                        'basicSalary': double.tryParse(wageCtrl.text) ?? 0,
                        'joiningDate': DateFormat('yyyy-MM-dd').format(DateTime.now()),
                        'status': 'ACTIVE',
                        if (selectedSiteId != null) 'siteId': selectedSiteId,
                      });
                      FocusManager.instance.primaryFocus?.unfocus();
                      if (ctx.mounted) Navigator.of(ctx, rootNavigator: true).pop();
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

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(ref.watch(localeProvider));
    final isAdmin = ref.watch(authProvider).user?.isAdmin ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    final filtered = _workers.where((w) {
      final sid = w['siteId']?.toString();
      if (_selectedSiteFilter == 'UNASSIGNED' && (sid != null && sid.isNotEmpty)) return false;
      if (_selectedSiteFilter != 'ALL' && _selectedSiteFilter != 'UNASSIGNED' && sid != _selectedSiteFilter) {
        return false;
      }
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      return (w['name']?.toString().toLowerCase().contains(q) ?? false) ||
          (w['designation']?.toString().toLowerCase().contains(q) ?? false);
    }).toList();

    final unassignedCount = _workers.where((w) => w['siteId'] == null || w['siteId'].toString().isEmpty).length;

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
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                isDense: true,
                hintText: s.searchEmployees,
                prefixIcon: const Icon(Icons.search, size: 18),
              ),
            ),
          ),
          if (_sites.isNotEmpty) ...[
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  ChoiceChip(
                    label: Text('${s.allSitesLabel} (${_workers.length})', style: const TextStyle(fontSize: 12)),
                    selected: _selectedSiteFilter == 'ALL',
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _selectedSiteFilter = 'ALL'),
                  ),
                  const SizedBox(width: 8),
                  ..._sites.map((st) {
                    final sid = st['id'].toString();
                    final cnt = _workers.where((w) => w['siteId']?.toString() == sid).length;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('${st['name']} ($cnt)', style: const TextStyle(fontSize: 12)),
                        selected: _selectedSiteFilter == sid,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _selectedSiteFilter = sid),
                      ),
                    );
                  }),
                  if (isAdmin && unassignedCount > 0)
                    ChoiceChip(
                      label: Text('${s.unassigned} ($unassignedCount)', style: const TextStyle(fontSize: 12)),
                      selected: _selectedSiteFilter == 'UNASSIGNED',
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _selectedSiteFilter = 'UNASSIGNED'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                      ? EmptyStateView(
                          icon: Icons.groups_outlined,
                          title: s.t('No employees found', 'कोई कर्मचारी नहीं मिला'),
                          subtitle: s.t('Tap Add Worker to register a new employee.', 'नया कर्मचारी जोड़ने के लिए "कर्मचारी जोड़ें" दबाएँ।'),
                        )
                      : RefreshIndicator(
                          onRefresh: () => _loadWorkers(),
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (ctx, i) {
                              final w = filtered[i];
                              final active = w['status'] == 'ACTIVE';
                              final name = (w['name']?.toString() ?? 'Worker').trim();
                              final photoUrl = (w['photo'] ?? w['avatar'] ?? '').toString().trim();

                              return Card(
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                  onTap: () async {
                                    await context.push('/worker-detail', extra: w);
                                    if (mounted) _loadWorkers(silent: true);
                                  },
                                  leading: CircleAvatar(
                                    radius: 22,
                                    backgroundColor: AppColors.primaryLight.withValues(alpha: 0.14),
                                    backgroundImage: photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
                                    child: photoUrl.isEmpty
                                        ? Text(
                                            (name.isNotEmpty ? name[0] : 'W').toUpperCase(),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 16,
                                              color: AppColors.primaryDark,
                                            ),
                                          )
                                        : null,
                                  ),
                                  title: Text(
                                    name,
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          (w['designation']?.toString() ?? 'Staff'),
                                          style: TextStyle(fontSize: 13, color: muted),
                                        ),
                                        if (w['site']?['name'] != null)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: AppColors.amber.withValues(alpha: 0.14),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              w['site']['name'].toString(),
                                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.amber),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      StatusBadge(
                                        label: active ? s.activeStatus : s.inactiveStatus,
                                        color: active ? AppColors.success : AppColors.danger,
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(Icons.chevron_right, color: muted, size: 20),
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
