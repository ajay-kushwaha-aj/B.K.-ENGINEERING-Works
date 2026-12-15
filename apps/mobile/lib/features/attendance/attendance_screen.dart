import 'dart:async';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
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
  String _selectedShift = 'DAY'; // DAY | NIGHT
  String _statusFilter = 'ALL'; // ALL | PRESENT | ABSENT | HALF_DAY | UNMARKED
  String _search = '';
  List<dynamic> _sites = [];
  List<dynamic> _workers = [];
  Map<String, Map<String, dynamic>> _records = {};
  final Map<String, Map<String, dynamic>> _pendingUpserts = {};
  final Set<String> _pendingDeletes = {};
  int _pendingOfflineCount = 0;
  bool _isOffline = false;
  bool _loading = true;
  bool _saving = false;
  RealtimeSyncHandle? _syncHandle;
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  bool get _hasUnsavedChanges => _pendingUpserts.isNotEmpty || _pendingDeletes.isNotEmpty;
  int get _unsavedCount => _pendingUpserts.length + _pendingDeletes.length;

  @override
  void initState() {
    super.initState();
    _initConnectivity();
    _loadSitesAndSheet();
    _checkOfflineQueue();
    _syncHandle = subscribeToTables(['Attendance', 'Worker'], () {
      if (mounted) _loadSheet(silent: true);
    });
  }

  @override
  void dispose() {
    _connSub?.cancel();
    _syncHandle?.dispose();
    super.dispose();
  }

  Future<void> _initConnectivity() async {
    try {
      final initial = await Connectivity().checkConnectivity();
      if (mounted) {
        setState(() {
          _isOffline = initial.isEmpty || initial.every((r) => r == ConnectivityResult.none);
        });
      }
      _connSub = Connectivity().onConnectivityChanged.listen((results) {
        final offline = results.isEmpty || results.every((r) => r == ConnectivityResult.none);
        if (mounted) setState(() => _isOffline = offline);
        if (!offline && _pendingOfflineCount > 0) {
          _flushOfflineQueue(silentIfEmpty: true);
        }
      });
    } catch (_) {}
  }

  String get _dateKey => DateFormat('yyyy-MM-dd').format(_selectedDate);

  List<DateTime> get _weekDates {
    final anchor = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
    return List.generate(7, (i) => anchor.subtract(Duration(days: 5 - i)));
  }

  String _selectedSiteName(AppStrings s) {
    if (_selectedSiteId.isEmpty) return s.allSites;
    for (final st in _sites) {
      if (st['id']?.toString() == _selectedSiteId) {
        return st['name']?.toString() ?? 'Site';
      }
    }
    return 'Site';
  }

  Future<void> _loadSitesAndSheet() async {
    await _loadSites();
    await _loadSheet();
  }

  Future<void> _loadSites() async {
    try {
      final api = ref.read(apiClientProvider);
      final res = await api.get('/api/sites');
      if (res is List && mounted) {
        setState(() {
          _sites = res;
          if (_selectedSiteId.isEmpty && _sites.isNotEmpty) {
            _selectedSiteId = _sites.first['id'].toString();
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _loadSheet({bool silent = false}) async {
    if (silent && _hasUnsavedChanges) return;
    if (!silent) {
      _pendingUpserts.clear();
      _pendingDeletes.clear();
      setState(() => _loading = true);
    }
    try {
      final api = ref.read(apiClientProvider);
      final user = ref.read(authProvider).user;
      final isAdmin = user?.isAdmin ?? false;
      final allowedSiteIds = user?.allowedSiteIds ?? const <String>[];

      if (!isAdmin && allowedSiteIds.isEmpty) {
        if (mounted) {
          setState(() {
            _workers = [];
            _records = {};
            _loading = false;
          });
        }
        return;
      }

      final workerQuery = <String, dynamic>{
        'status': 'ACTIVE',
        if (_selectedSiteId.isNotEmpty) 'siteId': _selectedSiteId,
      };
      final attQuery = <String, dynamic>{
        'date': _dateKey,
        'shift': _selectedShift,
        if (_selectedSiteId.isNotEmpty) 'siteId': _selectedSiteId,
      };

      final results = await Future.wait([
        api.get('/api/workers', query: workerQuery),
        api.get('/api/attendance', query: attQuery),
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
              'shift': rec['shift'] ?? _selectedShift,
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

  Future<void> _flushOfflineQueue({bool silentIfEmpty = false}) async {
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
      final s = AppStrings(ref.read(localeProvider));
      setState(() => _pendingOfflineCount = remaining.length);
      if (remaining.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.t('All offline attendance synced!', 'ऑफ़लाइन हाज़िरी सिंक हो गई!'))),
        );
        _loadSheet(silent: true);
      } else if (!silentIfEmpty && lastError != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.t('Sync failed: $lastError', 'सिंक विफल: $lastError'))),
        );
      }
    }
  }

  Future<void> _discardOfflineQueue() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('bk_offline_attendance');
    if (mounted) {
      final s = AppStrings(ref.read(localeProvider));
      setState(() => _pendingOfflineCount = 0);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.t('Pending offline queue cleared', 'ऑफ़लाइन कतार साफ़ की गई'))),
      );
    }
  }

  void _clearWorkerAttendance(String workerId) {
    HapticFeedback.lightImpact();
    setState(() {
      _records.remove(workerId);
      _pendingUpserts.remove(workerId);
      _pendingDeletes.add(workerId);
    });
  }

  void _markWorker(String workerId, String status, {double? overtime, String? workerSiteId}) {
    HapticFeedback.lightImpact();
    final current = _records[workerId] ?? {'status': 'PRESENT', 'overtimeHours': 0.0, 'notes': ''};
    final ot = overtime ?? (current['overtimeHours'] as num?)?.toDouble() ?? 0.0;
    final user = ref.read(authProvider).user;
    final effSiteId = _selectedSiteId.isNotEmpty ? _selectedSiteId : (workerSiteId ?? '');

    setState(() {
      _records[workerId] = {
        'status': status,
        'overtimeHours': ot,
        'notes': current['notes'] ?? '',
        'shift': _selectedShift,
      };
      _pendingDeletes.remove(workerId);
      _pendingUpserts[workerId] = {
        'workerId': workerId,
        'date': _dateKey,
        'status': status,
        'shift': _selectedShift,
        'overtimeHours': ot,
        if (effSiteId.isNotEmpty) 'siteId': effSiteId,
        'createdByUserId': user?.id,
        'createdByName': user?.name,
      };
    });
  }

  Future<void> _confirmAndMarkAllPresent(AppStrings s) async {
    if (_selectedSiteId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.selectSitePrompt)));
      return;
    }

    final siteWorkers = _workers.where((w) => w['siteId']?.toString() == _selectedSiteId).toList();
    if (siteWorkers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.noActiveWorkers)));
      return;
    }

    final siteName = _selectedSiteName(s);
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        title: Text(s.allPresent),
        content: Text(
          s.confirmBulkTitle(siteName, siteWorkers.length),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.success),
            onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(true),
            child: Text(s.allPresent),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    HapticFeedback.mediumImpact();
    final user = ref.read(authProvider).user;

    setState(() {
      for (final w in siteWorkers) {
        final wId = w['id'].toString();
        _records[wId] = {
          'status': 'PRESENT',
          'overtimeHours': 0.0,
          'notes': 'Bulk marked present',
          'shift': _selectedShift,
        };
        _pendingDeletes.remove(wId);
        _pendingUpserts[wId] = {
          'workerId': wId,
          'date': _dateKey,
          'status': 'PRESENT',
          'shift': _selectedShift,
          'overtimeHours': 0.0,
          'siteId': _selectedSiteId,
          'createdByUserId': user?.id,
          'createdByName': user?.name,
        };
      }
    });
  }

  Future<void> _saveAllAttendance(AppStrings s) async {
    if (!_hasUnsavedChanges || _saving) return;
    HapticFeedback.mediumImpact();
    setState(() => _saving = true);

    final api = ref.read(apiClientProvider);
    final upserts = Map<String, Map<String, dynamic>>.from(_pendingUpserts);
    final deletes = Set<String>.from(_pendingDeletes);
    int offlineQueued = 0;

    try {
      for (final wId in deletes) {
        try {
          await api.delete('/api/attendance', query: {
            'workerId': wId,
            'date': _dateKey,
            'shift': _selectedShift,
          });
        } catch (_) {}
      }

      for (final entry in upserts.entries) {
        try {
          await api.post('/api/attendance', data: entry.value);
        } catch (_) {
          final prefs = await SharedPreferences.getInstance();
          final raw = prefs.getStringList('bk_offline_attendance') ?? [];
          raw.add(jsonEncode(entry.value));
          await prefs.setStringList('bk_offline_attendance', raw);
          offlineQueued++;
        }
      }

      _pendingUpserts.clear();
      _pendingDeletes.clear();
      await _checkOfflineQueue();
      await _loadSheet(silent: true);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              offlineQueued > 0
                  ? s.t('Saved offline ($offlineQueued pending sync)', 'ऑफ़लाइन सहेजा गया ($offlineQueued सिंक बाकी)')
                  : s.t('Attendance saved successfully!', 'हाज़िरी सफलतापूर्वक सेव हो गई!'),
            ),
          ),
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

  Future<void> _callWorker(String phone, AppStrings s) async {
    final cleaned = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.t('Phone number not available', 'फ़ोन नंबर उपलब्ध नहीं है'))),
      );
      return;
    }
    final uri = Uri.parse('tel:$cleaned');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _shareWhatsAppSummary(AppStrings s, List<dynamic> workers) async {
    final siteName = _selectedSiteName(s);
    final shiftText = _selectedShift == 'DAY' ? s.shiftDay : s.shiftNight;
    final dateLabel = DateFormat('dd MMM yyyy').format(_selectedDate);
    int p = 0;
    int a = 0;
    int h = 0;
    double totalOt = 0;

    for (final w in workers) {
      final rec = _records[w['id'].toString()];
      final st = rec?['status']?.toString();
      if (st == 'PRESENT') p++;
      if (st == 'ABSENT') a++;
      if (st == 'HALF_DAY') h++;
      totalOt += (rec?['overtimeHours'] as num?)?.toDouble() ?? 0.0;
    }

    final text = '*B.K. Engineering Works — हाज़िरी रिपोर्ट*\n'
        '📍 साइट: $siteName\n'
        '📅 दिनांक: $dateLabel | शिफ्ट: $shiftText\n'
        '✅ हाज़िर (Present): $p\n'
        '❌ गैरहाज़िर (Absent): $a\n'
        '🌗 आधा दिन (Half Day): $h\n'
        '⏱️ कुल ओवरटाइम: ${totalOt.toStringAsFixed(1)} घंटे\n'
        '👷 कुल वर्कर: ${workers.length}';

    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.t('Could not open WhatsApp', 'WhatsApp नहीं खुल सका'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(ref.watch(localeProvider));
    final isAdmin = ref.watch(authProvider).user?.isAdmin ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final primary = isDark ? AppColors.primaryDark : AppColors.primaryLight;

    final siteWorkers = _workers.where((w) {
      if (_selectedSiteId.isNotEmpty && w['siteId']?.toString() != _selectedSiteId) {
        return false;
      }
      return true;
    }).toList();

    final presentCount = siteWorkers.where((w) => _records[w['id'].toString()]?['status'] == 'PRESENT').length;
    final absentCount = siteWorkers.where((w) => _records[w['id'].toString()]?['status'] == 'ABSENT').length;
    final halfDayCount = siteWorkers.where((w) => _records[w['id'].toString()]?['status'] == 'HALF_DAY').length;

    // Assign #1, #2, ... serial numbers to Present workers for instant physical headcount check
    final Map<String, int> presentSerialMap = {};
    int pSeq = 1;
    for (final w in siteWorkers) {
      final wid = w['id'].toString();
      if (_records[wid]?['status'] == 'PRESENT') {
        presentSerialMap[wid] = pSeq++;
      }
    }

    final filteredWorkers = siteWorkers.where((w) {
      final wid = w['id'].toString();
      final st = _records[wid]?['status']?.toString() ?? 'UNMARKED';
      if (_statusFilter != 'ALL' && st != _statusFilter) {
        return false;
      }
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      return (w['name']?.toString().toLowerCase().contains(q) ?? false) ||
          (w['designation']?.toString().toLowerCase().contains(q) ?? false);
    }).toList();

    final siteDropdownValue = _sites.any((e) => e['id'].toString() == _selectedSiteId)
        ? _selectedSiteId
        : (isAdmin ? '' : (_sites.isNotEmpty ? _sites.first['id'].toString() : ''));
    final lockSiteDropdown = !isAdmin && _sites.length <= 1;

    return Column(
      children: [
        // Sticky Top Controls
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color,
            border: Border(bottom: BorderSide(color: border)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Sticky Site Pill + Shift Toggle
              Row(
                children: [
                  Expanded(
                    flex: 6,
                    child: DropdownButtonFormField<String>(
                      initialValue: siteDropdownValue,
                      isExpanded: true,
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        prefixIcon: Icon(Icons.location_on_outlined, size: 18, color: primary),
                      ),
                      items: [
                        if (isAdmin)
                          DropdownMenuItem(value: '', child: Text(s.allSites, overflow: TextOverflow.ellipsis)),
                        ..._sites.map((st) => DropdownMenuItem(
                              value: st['id'].toString(),
                              child: Text(st['name']?.toString() ?? 'Site', overflow: TextOverflow.ellipsis),
                            )),
                      ],
                      onChanged: lockSiteDropdown
                          ? null
                          : (v) {
                              setState(() => _selectedSiteId = v ?? '');
                              _loadSheet();
                            },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 5,
                    child: SegmentedButton<String>(
                      showSelectedIcon: false,
                      style: ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6)),
                      ),
                      segments: [
                        ButtonSegment(value: 'DAY', label: Text(s.shiftDay, style: const TextStyle(fontSize: 11.5), overflow: TextOverflow.ellipsis)),
                        ButtonSegment(value: 'NIGHT', label: Text(s.shiftNight, style: const TextStyle(fontSize: 11.5), overflow: TextOverflow.ellipsis)),
                      ],
                      selected: {_selectedShift},
                      onSelectionChanged: (sel) {
                        if (sel.isNotEmpty) {
                          setState(() => _selectedShift = sel.first);
                          _loadSheet();
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Date Picker + WhatsApp + Bulk Present
              Row(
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
                          Icon(Icons.calendar_month_outlined, size: 19, color: primary),
                          const SizedBox(width: 6),
                          Text(
                            DateFormat('dd MMM').format(_selectedDate),
                            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                          ),
                          Icon(Icons.keyboard_arrow_down, size: 18, color: muted),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton.outlined(
                    onPressed: () => _shareWhatsAppSummary(s, filteredWorkers),
                    icon: const Icon(Icons.share_outlined, size: 18, color: AppColors.success),
                    tooltip: s.whatsappSummary,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(42, 40),
                      side: BorderSide(color: AppColors.success.withValues(alpha: 0.45)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  FilledButton.icon(
                    onPressed: _saving ? null : () => _confirmAndMarkAllPresent(s),
                    icon: const Icon(Icons.done_all, size: 17),
                    label: Text(s.allPresent, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.success,
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // 7-Day Horizontal Date Pills
              SizedBox(
                height: 58,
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
                        width: 50,
                        decoration: BoxDecoration(
                          color: isSelected ? primary : (isDark ? AppColors.darkBg : AppColors.lightMuted),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: isSelected ? primary : border),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              DateFormat('E').format(d),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: isSelected ? Colors.white.withValues(alpha: 0.85) : muted,
                              ),
                            ),
                            Text(
                              '${d.day}',
                              style: TextStyle(
                                fontSize: 16.5,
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

              // Search & Summary Pills
              TextField(
                onChanged: (v) => setState(() => _search = v),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  hintText: s.searchName,
                  prefixIcon: const Icon(Icons.search, size: 18),
                ),
              ),
              const SizedBox(height: 10),
              // Live Present Headcount Banner + Tappable Filter Pills
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.success.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.groups_outlined, size: 18, color: AppColors.success),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.t(
                          'Present Count: $presentCount / ${siteWorkers.length}',
                          'कुल हाज़िर: $presentCount / ${siteWorkers.length} लोग',
                        ),
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.success),
                      ),
                    ),
                    if (_statusFilter != 'ALL')
                      InkWell(
                        onTap: () => setState(() => _statusFilter = 'ALL'),
                        child: Text(
                          s.t('Show All', 'सभी दिखाएँ'),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryDark),
                        ),
                      )
                    else if (presentCount > 0)
                      InkWell(
                        onTap: () => setState(() => _statusFilter = 'PRESENT'),
                        child: Text(
                          s.t('Verify List', 'गिनती देखें'),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.success),
                        ),
                      ),
                  ],
                ),
              ),
              Row(
                children: [
                  _SummaryCountPill(
                    label: s.present,
                    count: presentCount,
                    color: AppColors.success,
                    selected: _statusFilter == 'PRESENT',
                    onTap: () => setState(() => _statusFilter = _statusFilter == 'PRESENT' ? 'ALL' : 'PRESENT'),
                  ),
                  const SizedBox(width: 8),
                  _SummaryCountPill(
                    label: s.absent,
                    count: absentCount,
                    color: AppColors.danger,
                    selected: _statusFilter == 'ABSENT',
                    onTap: () => setState(() => _statusFilter = _statusFilter == 'ABSENT' ? 'ALL' : 'ABSENT'),
                  ),
                  const SizedBox(width: 8),
                  _SummaryCountPill(
                    label: s.halfDay,
                    count: halfDayCount,
                    color: AppColors.amber,
                    selected: _statusFilter == 'HALF_DAY',
                    onTap: () => setState(() => _statusFilter = _statusFilter == 'HALF_DAY' ? 'ALL' : 'HALF_DAY'),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Auto-Sync Offline Status Banner
        if (_isOffline || _pendingOfflineCount > 0)
          Container(
            width: double.infinity,
            color: AppColors.amber.withValues(alpha: 0.16),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Row(
              children: [
                Icon(
                  _isOffline ? Icons.wifi_off_rounded : Icons.cloud_upload_outlined,
                  size: 18,
                  color: AppColors.amber,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _isOffline
                        ? '${s.offlineModeBanner} — $_pendingOfflineCount ${s.offlinePending}'
                        : '$_pendingOfflineCount ${s.offlinePending}',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.amber),
                  ),
                ),
                if (!_isOffline && _pendingOfflineCount > 0) ...[
                  TextButton(onPressed: () => _flushOfflineQueue(), child: Text(s.syncNow)),
                  TextButton(
                    onPressed: _discardOfflineQueue,
                    style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                    child: Text(s.clear),
                  ),
                ],
              ],
            ),
          ),

        // Worker Cards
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
                          final wSiteId = w['siteId']?.toString();
                          final phone = (w['phone'] ?? '').toString().trim();
                          final rec = _records[id];
                          final status = rec?['status']?.toString() ?? 'UNMARKED';
                          final presentSerial = presentSerialMap[id];
                          final ot = (rec?['overtimeHours'] as num?)?.toDouble() ?? 0.0;

                          return RepaintBoundary(
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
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
                                              Row(
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      w['name']?.toString() ?? 'Worker',
                                                      style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700),
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  if (presentSerial != null) ...[
                                                    const SizedBox(width: 8),
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: AppColors.success,
                                                        borderRadius: BorderRadius.circular(8),
                                                      ),
                                                      child: Text(
                                                        '#$presentSerial',
                                                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Colors.white),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${w['designation'] ?? 'Staff'} • ${w['site']?['name'] ?? ''}',
                                                style: TextStyle(fontSize: 13.5, color: muted, fontWeight: FontWeight.w500),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (phone.isNotEmpty)
                                          IconButton(
                                            onPressed: () => _callWorker(phone, s),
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
                                        if (status != 'UNMARKED')
                                          IconButton(
                                            onPressed: () => _clearWorkerAttendance(id),
                                            icon: Icon(Icons.close, size: 18, color: muted),
                                            tooltip: s.clear,
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),

                                    // Rural-First 50dp High-Contrast Status Buttons
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _ActionButton(
                                            icon: Icons.check_circle_outline,
                                            label: s.present,
                                            selected: status == 'PRESENT',
                                            color: AppColors.success,
                                            onTap: () => _markWorker(id, 'PRESENT', workerSiteId: wSiteId),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: _ActionButton(
                                            icon: Icons.cancel_outlined,
                                            label: s.absent,
                                            selected: status == 'ABSENT',
                                            color: AppColors.danger,
                                            onTap: () => _markWorker(id, 'ABSENT', workerSiteId: wSiteId),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: _ActionButton(
                                            icon: Icons.timelapse_outlined,
                                            label: s.halfDay,
                                            selected: status == 'HALF_DAY',
                                            color: AppColors.amber,
                                            onTap: () => _markWorker(id, 'HALF_DAY', workerSiteId: wSiteId),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),

                                    // Overtime Stepper + Quick Chips (+2h, +4h, Double)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: isDark ? AppColors.darkBg : AppColors.lightMuted,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: border),
                                      ),
                                      child: Column(
                                        children: [
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Row(
                                                children: [
                                                  Icon(Icons.access_time, size: 17, color: muted),
                                                  const SizedBox(width: 6),
                                                  Text(s.overtimeHours, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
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
                                                              workerSiteId: wSiteId,
                                                            )
                                                        : null,
                                                  ),
                                                  Padding(
                                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                                    child: Text(
                                                      '${ot.toStringAsFixed(1)} ${s.t('hrs', 'घंटे')}',
                                                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                                                    ),
                                                  ),
                                                  _OtStepBtn(
                                                    icon: Icons.add,
                                                    onTap: () => _markWorker(
                                                      id,
                                                      status == 'UNMARKED' ? 'PRESENT' : status,
                                                      overtime: (ot + 0.5).clamp(0, 12),
                                                      workerSiteId: wSiteId,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Row(
                                            children: [
                                              _OtQuickChip(
                                                label: '+2h',
                                                selected: ot == 2.0,
                                                onTap: () => _markWorker(
                                                  id,
                                                  status == 'UNMARKED' ? 'PRESENT' : status,
                                                  overtime: 2.0,
                                                  workerSiteId: wSiteId,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              _OtQuickChip(
                                                label: '+4h',
                                                selected: ot == 4.0,
                                                onTap: () => _markWorker(
                                                  id,
                                                  status == 'UNMARKED' ? 'PRESENT' : status,
                                                  overtime: 4.0,
                                                  workerSiteId: wSiteId,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              _OtQuickChip(
                                                label: s.t('Double (8h)', 'डबल (8h)'),
                                                selected: ot == 8.0,
                                                onTap: () => _markWorker(
                                                  id,
                                                  status == 'UNMARKED' ? 'PRESENT' : status,
                                                  overtime: 8.0,
                                                  workerSiteId: wSiteId,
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

        if (_workers.isNotEmpty)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            decoration: BoxDecoration(
              color: Theme.of(context).cardTheme.color,
              border: Border(top: BorderSide(color: border)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 10,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _hasUnsavedChanges
                            ? s.t(
                                'Present: $presentCount/${siteWorkers.length} • $_unsavedCount unsaved',
                                'हाज़िर: $presentCount/${siteWorkers.length} • $_unsavedCount सेव बाकी',
                              )
                            : s.t(
                                'Present: $presentCount/${siteWorkers.length} • Saved',
                                'हाज़िर: $presentCount/${siteWorkers.length} • सेव है',
                              ),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _hasUnsavedChanges ? AppColors.amber : AppColors.success,
                        ),
                      ),
                      if (_hasUnsavedChanges)
                        Text(
                          s.t('Tap Save to confirm count', 'काउंट पक्का करने के लिए सेव दबाएँ'),
                          style: TextStyle(fontSize: 11.5, color: muted),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton.icon(
                  onPressed: (_hasUnsavedChanges && !_saving) ? () => _saveAllAttendance(s) : null,
                  icon: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.save_outlined, size: 18),
                  label: Text(
                    s.t('Save Attendance', 'फाइनल सेव करें'),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: _hasUnsavedChanges ? AppColors.primaryDark : muted,
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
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
  final bool selected;
  final VoidCallback? onTap;

  const _SummaryCountPill({
    required this.label,
    required this.count,
    required this.color,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? color : color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: selected ? color : color.withValues(alpha: 0.28), width: selected ? 1.5 : 1),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$count',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: selected ? Colors.white : color),
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: selected ? Colors.white : color),
                ),
              ],
            ),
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
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? color : color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? color : color.withValues(alpha: 0.32), width: 1.4),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: selected ? Colors.white : color),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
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
        width: 38,
        height: 36,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        child: Icon(icon, size: 19, color: onTap == null ? Colors.grey : null),
      ),
    );
  }
}

class _OtQuickChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _OtQuickChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primaryDark
                : (isDark ? AppColors.darkCard : Colors.white),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? AppColors.primaryDark
                  : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : null,
            ),
          ),
        ),
      ),
    );
  }
}
