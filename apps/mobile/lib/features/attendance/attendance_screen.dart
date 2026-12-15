import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/realtime/realtime_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/industrial_widgets.dart';
import '../auth/auth_provider.dart';

class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  DateTime _selectedDate = DateTime.now();
  String _selectedSiteId = '';
  String _search = '';
  List<dynamic> _sites = [];
  List<dynamic> _workers = [];
  Map<String, Map<String, dynamic>> _records = {};
  int _pendingOfflineCount = 0;
  bool _loading = true;
  bool _saving = false;
  RealtimeSyncHandle? _syncHandle;

  @override
  void initState() {
    super.initState();
    _loadSites();
    _loadSheet();
    _checkOfflineQueue();
    _syncHandle = subscribeToTables(['Attendance', 'Worker'], () {
      if (mounted) _loadSheet(silent: true);
    });
  }

  @override
  void dispose() {
    _syncHandle?.dispose();
    super.dispose();
  }

  String get _dateKey => DateFormat('yyyy-MM-dd').format(_selectedDate);

  List<DateTime> get _weekDates {
    final anchor = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
    return List.generate(7, (i) => anchor.subtract(Duration(days: 5 - i)));
  }

  Future<void> _loadSites() async {
    try {
      final api = ref.read(apiClientProvider);
      final res = await api.get('/api/sites');
      if (res is List && mounted) {
        setState(() => _sites = res);
      }
    } catch (_) {}
  }

  Future<void> _loadSheet({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final api = ref.read(apiClientProvider);
      final results = await Future.wait([
        api.get('/api/workers', query: {'status': 'ACTIVE'}),
        api.get('/api/attendance', query: {
          'date': _dateKey,
          if (_selectedSiteId.isNotEmpty) 'siteId': _selectedSiteId,
        }),
      ]);

      final workersRes = results[0];
      final attRes = results[1];

      final Map<String, Map<String, dynamic>> map = {};
      if (attRes is List) {
        for (final rec in attRes) {
          final wId = rec['workerId']?.toString();
          if (wId != null) {
            map[wId] = {
              'status': rec['status'] ?? 'PRESENT',
              'overtimeHours': (rec['overtimeHours'] ?? 0).toDouble(),
              'notes': rec['notes'] ?? '',
            };
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _workers = workersRes is List ? workersRes : [];
        _records = map;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _checkOfflineQueue() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('bk_offline_attendance') ?? [];
    if (mounted) setState(() => _pendingOfflineCount = raw.length);
  }

  Future<void> _flushOfflineQueue() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('bk_offline_attendance') ?? [];
    if (raw.isEmpty) return;

    final api = ref.read(apiClientProvider);
    final remaining = <String>[];
    String? lastError;
    for (final item in raw) {
      try {
        final decoded = Map<String, dynamic>.from(jsonDecode(item) as Map);
        if (decoded['siteId'] != null && decoded['siteId'].toString().trim().isEmpty) {
          decoded.remove('siteId');
        }
        await api.post('/api/attendance', data: decoded);
      } catch (e) {
        lastError = e.toString();
        remaining.add(item);
      }
    }
    await prefs.setStringList('bk_offline_attendance', remaining);
    if (mounted) {
      setState(() => _pendingOfflineCount = remaining.length);
      if (remaining.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('All offline attendance synced!')),
        );
        _loadSheet(silent: true);
      } else if (lastError != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sync failed: $lastError')),
        );
      }
    }
  }

  Future<void> _discardOfflineQueue() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('bk_offline_attendance');
    if (mounted) {
      setState(() => _pendingOfflineCount = 0);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pending offline queue cleared')),
      );
    }
  }

  Future<void> _clearWorkerAttendance(String workerId) async {
    HapticFeedback.lightImpact();
    setState(() {
      _records.remove(workerId);
    });
    try {
      await ref.read(apiClientProvider).delete('/api/attendance', query: {
        'workerId': workerId,
        'date': _dateKey,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Attendance cleared')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
        _loadSheet(silent: true);
      }
    }
  }

  Future<void> _markWorker(String workerId, String status, {double? overtime}) async {
    HapticFeedback.lightImpact();
    final current = _records[workerId] ?? {'status': 'PRESENT', 'overtimeHours': 0.0, 'notes': ''};
    final ot = overtime ?? (current['overtimeHours'] as num?)?.toDouble() ?? 0.0;

    setState(() {
      _records[workerId] = {'status': status, 'overtimeHours': ot, 'notes': current['notes'] ?? ''};
    });

    final user = ref.read(authProvider).user;
    final payload = {
      'workerId': workerId,
      'date': _dateKey,
      'status': status,
      'overtimeHours': ot,
      if (_selectedSiteId.isNotEmpty) 'siteId': _selectedSiteId,
      'createdByUserId': user?.id,
      'createdByName': user?.name,
    };

    try {
      await ref.read(apiClientProvider).post('/api/attendance', data: payload);
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList('bk_offline_attendance') ?? [];
      raw.add(jsonEncode(payload));
      await prefs.setStringList('bk_offline_attendance', raw);
      if (mounted) setState(() => _pendingOfflineCount = raw.length);
    }
  }

  Future<void> _markAllPresent() async {
    HapticFeedback.mediumImpact();
    setState(() => _saving = true);
    try {
      await ref.read(apiClientProvider).post('/api/attendance/bulk', data: {'date': _dateKey});
      await _loadSheet(silent: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('All workers marked Present')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(ref.watch(localeProvider));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final primary = isDark ? AppColors.primaryDark : AppColors.primaryLight;

    final filteredWorkers = _workers.where((w) {
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      return (w['name']?.toString().toLowerCase().contains(q) ?? false) ||
          (w['designation']?.toString().toLowerCase().contains(q) ?? false);
    }).toList();

    final presentCount = _records.values.where((r) => r['status'] == 'PRESENT').length;
    final absentCount = _records.values.where((r) => r['status'] == 'ABSENT').length;
    final halfDayCount = _records.values.where((r) => r['status'] == 'HALF_DAY').length;

    return Column(
      children: [
        // Modern Date Strip & Controls
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color,
            border: Border(bottom: BorderSide(color: border)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Month Header + Calendar Jump + All Present
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate,
                        firstDate: DateTime(2024),
                        lastDate: DateTime.now().add(const Duration(days: 30)),
                      );
                      if (picked != null) {
                        setState(() => _selectedDate = picked);
                        _loadSheet();
                      }
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_month_outlined, size: 20, color: primary),
                          const SizedBox(width: 8),
                          Text(
                            DateFormat('MMMM yyyy').format(_selectedDate),
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.keyboard_arrow_down, size: 18, color: muted),
                        ],
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _saving ? null : _markAllPresent,
                    icon: _saving
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.done_all, size: 17),
                    label: Text(s.allPresent, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.success,
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 7-Day Horizontal Date Pills
              SizedBox(
                height: 64,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _weekDates.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (ctx, i) {
                    final d = _weekDates[i];
                    final isSelected = d.year == _selectedDate.year &&
                        d.month == _selectedDate.month &&
                        d.day == _selectedDate.day;
                    return InkWell(
                      onTap: () {
                        setState(() => _selectedDate = d);
                        _loadSheet();
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 52,
                        decoration: BoxDecoration(
                          color: isSelected ? primary : (isDark ? AppColors.darkBg : AppColors.lightMuted),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected ? primary : border,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              DateFormat('E').format(d),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: isSelected ? Colors.white.withValues(alpha: 0.85) : muted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${d.day}',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              VisualHelpBanner(
                imagePath: 'assets/images/onboarding_attendance.jpg',
                title: s.guideAttendanceTitle,
                description: s.guideAttendanceDesc,
                accentColor: AppColors.success,
                prefKey: 'attendance',
                showGuideLabel: s.showGuide,
              ),
              const SizedBox(height: 10),

              // Site Filter & Search
              Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedSiteId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        hintText: 'All Sites',
                      ),
                      items: [
                        DropdownMenuItem(value: '', child: Text(s.allSites, overflow: TextOverflow.ellipsis)),
                        ..._sites.map((st) => DropdownMenuItem(
                              value: st['id'].toString(),
                              child: Text(st['name']?.toString() ?? 'Site', overflow: TextOverflow.ellipsis),
                            )),
                      ],
                      onChanged: (v) {
                        setState(() => _selectedSiteId = v ?? '');
                        _loadSheet();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 6,
                    child: TextField(
                      onChanged: (v) => setState(() => _search = v),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        hintText: s.searchName,
                        prefixIcon: const Icon(Icons.search, size: 18),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Summary Pills
              Row(
                children: [
                  _SummaryCountPill(label: s.present, count: presentCount, color: AppColors.success),
                  const SizedBox(width: 8),
                  _SummaryCountPill(label: s.absent, count: absentCount, color: AppColors.danger),
                  const SizedBox(width: 8),
                  _SummaryCountPill(label: s.halfDay, count: halfDayCount, color: AppColors.amber),
                ],
              ),
            ],
          ),
        ),

        if (_pendingOfflineCount > 0)
          Container(
            width: double.infinity,
            color: AppColors.amber.withValues(alpha: 0.14),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Row(
              children: [
                const Icon(Icons.cloud_upload_outlined, size: 18, color: AppColors.amber),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$_pendingOfflineCount ${s.offlinePending}',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.amber),
                  ),
                ),
                TextButton(onPressed: _flushOfflineQueue, child: Text(s.syncNow)),
                TextButton(
                  onPressed: _discardOfflineQueue,
                  style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                  child: Text(s.clear),
                ),
              ],
            ),
          ),

        // Worker Attendance Cards
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : filteredWorkers.isEmpty
                  ? EmptyStateView(
                      icon: Icons.engineering_outlined,
                      title: s.noActiveWorkers,
                      subtitle: s.addWorkersPrompt,
                    )
                  : RefreshIndicator(
                      onRefresh: () => _loadSheet(),
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filteredWorkers.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (ctx, i) {
                          final w = filteredWorkers[i];
                          final id = w['id'].toString();
                          final rec = _records[id];
                          final status = rec?['status']?.toString() ?? 'UNMARKED';
                          final ot = (rec?['overtimeHours'] as num?)?.toDouble() ?? 0.0;

                          return RepaintBoundary(
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Worker Name & Role
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 22,
                                          backgroundColor: primary.withValues(alpha: 0.12),
                                          child: Text(
                                            (w['name']?.toString() ?? 'W').substring(0, 1).toUpperCase(),
                                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: primary),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                w['name']?.toString() ?? 'Worker',
                                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${w['designation'] ?? 'Staff'} • ${w['salaryType'] ?? 'DAILY'}',
                                                style: TextStyle(fontSize: 13.5, color: muted, fontWeight: FontWeight.w500),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (status != 'UNMARKED')
                                          TextButton.icon(
                                            onPressed: () => _clearWorkerAttendance(id),
                                            icon: const Icon(Icons.clear, size: 15),
                                            label: Text(s.clear, style: const TextStyle(fontSize: 12)),
                                            style: TextButton.styleFrom(
                                              foregroundColor: muted,
                                              visualDensity: VisualDensity.compact,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),

                                    // Ultra-Clear Full-Word Status Buttons
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _ActionButton(
                                            icon: Icons.check_circle_outline,
                                            label: s.present,
                                            selected: status == 'PRESENT',
                                            color: AppColors.success,
                                            onTap: () => _markWorker(id, 'PRESENT'),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: _ActionButton(
                                            icon: Icons.cancel_outlined,
                                            label: s.absent,
                                            selected: status == 'ABSENT',
                                            color: AppColors.danger,
                                            onTap: () => _markWorker(id, 'ABSENT'),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: _ActionButton(
                                            icon: Icons.timelapse_outlined,
                                            label: s.halfDay,
                                            selected: status == 'HALF_DAY',
                                            color: AppColors.amber,
                                            onTap: () => _markWorker(id, 'HALF_DAY'),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),

                                    // Overtime Control Bar
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: isDark ? AppColors.darkBg : AppColors.lightMuted,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: border),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(Icons.access_time, size: 17, color: muted),
                                              const SizedBox(width: 8),
                                              Text(
                                                s.overtimeHours,
                                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                              ),
                                            ],
                                          ),
                                          Row(
                                            children: [
                                              _OtStepBtn(
                                                icon: Icons.remove,
                                                onTap: ot > 0
                                                    ? () => _markWorker(
                                                          id,
                                                          status == 'UNMARKED' ? 'PRESENT' : status,
                                                          overtime: (ot - 0.5).clamp(0, 12),
                                                        )
                                                    : null,
                                              ),
                                              Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                                child: Text(
                                                  '${ot.toStringAsFixed(1)} hrs',
                                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                                                ),
                                              ),
                                              _OtStepBtn(
                                                icon: Icons.add,
                                                onTap: () => _markWorker(
                                                  id,
                                                  status == 'UNMARKED' ? 'PRESENT' : status,
                                                  overtime: (ot + 0.5).clamp(0, 12),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}

class _SummaryCountPill extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _SummaryCountPill({required this.label, required this.count, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$count',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? color : color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? color : color.withValues(alpha: 0.28), width: 1.2),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: selected ? Colors.white : color),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OtStepBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _OtStepBtn({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 34,
        height: 32,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        child: Icon(icon, size: 18, color: onTap == null ? Colors.grey : null),
      ),
    );
  }
}
