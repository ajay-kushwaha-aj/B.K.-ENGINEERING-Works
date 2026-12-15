import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/auth/auth_provider.dart';
import '../config/app_config.dart';

class ErpAuthContext {
  final String userId;
  final String userName;
  final bool isAdmin;
  final List<String> allowedSiteIds;

  const ErpAuthContext({
    required this.userId,
    required this.userName,
    required this.isAdmin,
    required this.allowedSiteIds,
  });
}

final apiBaseUrlProvider = StateNotifierProvider<ApiBaseUrlNotifier, String>((ref) {
  return ApiBaseUrlNotifier();
});

class ApiBaseUrlNotifier extends StateNotifier<String> {
  ApiBaseUrlNotifier() : super(AppConfig.supabaseUrl) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('bk_api_base_url');
    if (saved != null && saved.isNotEmpty) {
      state = saved;
    }
  }

  Future<void> setUrl(String url) async {
    final clean = url.trim().replaceAll(RegExp(r'/+$'), '');
    state = clean;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('bk_api_base_url', clean);
  }
}

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    readAuth: () {
      final u = ref.read(authProvider).user;
      if (u == null) return null;
      return ErpAuthContext(
        userId: u.id,
        userName: u.name,
        isAdmin: u.isAdmin,
        allowedSiteIds: u.allowedSiteIds,
      );
    },
  );
});

/// Standalone Supabase-backed API Client.
/// Works anywhere over HTTPS without requiring `npm run dev` on a PC,
/// while reading/writing the exact same PostgreSQL tables as the Web ERP.
class ApiClient {
  final ErpAuthContext? Function()? _readAuth;

  ApiClient({ErpAuthContext? Function()? readAuth}) : _readAuth = readAuth;

  SupabaseClient get _sb => Supabase.instance.client;

  ErpAuthContext get _auth =>
      _readAuth?.call() ??
      const ErpAuthContext(userId: '', userName: 'Mobile User', isAdmin: false, allowedSiteIds: <String>[]);

  static String _newId() {
    final r = Random.secure();
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final randPart = List.generate(16, (_) => chars[r.nextInt(chars.length)]).join();
    return 'mob_${DateTime.now().millisecondsSinceEpoch}_$randPart';
  }

  Future<String> uploadSitePhoto(Uint8List bytes, String folder, String filename) async {
    final safeName = filename.trim().replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final storagePath = '$folder/${DateTime.now().millisecondsSinceEpoch}_$safeName';
    try {
      await _sb.storage.from('site-uploads').uploadBinary(
            storagePath,
            bytes,
            fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true),
          );
      return _sb.storage.from('site-uploads').getPublicUrl(storagePath);
    } catch (_) {
      return 'data:image/jpeg;base64,${base64Encode(bytes)}';
    }
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    try {
      if (path == '/api/users/profile') {
        final email = (query?['email'] ?? '').toString().trim().toLowerCase();
        if (email.isEmpty) throw ApiException('Email is required');
        final res = await _sb
            .from('User')
            .select('*, siteAccess:SiteAccess(*, contract:Contract(*, sites:Site(id, name, location)), site:Site(*))')
            .ilike('email', email)
            .maybeSingle();
        if (res == null) throw ApiException('User profile not found in ERP', 404);
        return res;
      }

      final auth = _auth;
      final isAdmin = auth.isAdmin;
      final allowedSiteIds = auth.allowedSiteIds;

      if (path == '/api/dashboard') {
        final now = DateTime.now();
        final dayStart = DateTime(now.year, now.month, now.day).toIso8601String();
        final dayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59).toIso8601String();
        final monthStart = DateTime(now.year, now.month, 1).toIso8601String();

        if (!isAdmin && allowedSiteIds.isEmpty) {
          return {
            'presentWorkersCount': 0,
            'totalWorkersCount': 0,
            'activeSitesCount': 0,
            'pendingMaterialCount': 0,
            'todaySiteExpenses': 0,
            'todaySiteAdvances': 0,
            'sitesList': <dynamic>[],
          };
        }

        if (!isAdmin) {
          // Strict Site Manager dashboard: NO Invoice / company revenue queries
          final results = await Future.wait([
            _sb.from('Worker').select('id, siteId').eq('status', 'ACTIVE').inFilter('siteId', allowedSiteIds),
            _sb.from('Attendance').select('id, status, siteId, workerId').gte('date', dayStart).lte('date', dayEnd).inFilter('siteId', allowedSiteIds),
            _sb
                .from('Site')
                .select('*, contract:Contract(*), siteAccess:SiteAccess(user:User(id, name, phone, email, role))')
                .inFilter('id', allowedSiteIds)
                .order('name'),
            _sb.from('MaterialIssue').select('id, siteId, approvalStatus').inFilter('siteId', allowedSiteIds),
            _sb.from('Expense').select('id, amount, siteId').gte('date', dayStart).lte('date', dayEnd).inFilter('siteId', allowedSiteIds),
            _sb.from('WorkerAdvance').select('id, amount, siteId').gte('date', dayStart).lte('date', dayEnd).inFilter('siteId', allowedSiteIds),
          ]);

          final workers = List<Map<String, dynamic>>.from((results[0] as List).map((e) => Map<String, dynamic>.from(e as Map)));
          final att = List<Map<String, dynamic>>.from((results[1] as List).map((e) => Map<String, dynamic>.from(e as Map)));
          final sites = List<Map<String, dynamic>>.from((results[2] as List).map((e) => Map<String, dynamic>.from(e as Map)));
          final issues = List<Map<String, dynamic>>.from((results[3] as List).map((e) => Map<String, dynamic>.from(e as Map)));
          final expenses = List<Map<String, dynamic>>.from((results[4] as List).map((e) => Map<String, dynamic>.from(e as Map)));
          final advances = List<Map<String, dynamic>>.from((results[5] as List).map((e) => Map<String, dynamic>.from(e as Map)));

          final Map<String, int> siteWorkerCounts = {};
          for (final w in workers) {
            final sid = w['siteId']?.toString();
            if (sid != null && sid.isNotEmpty) siteWorkerCounts[sid] = (siteWorkerCounts[sid] ?? 0) + 1;
          }
          final Map<String, int> siteToolCounts = {};
          for (final mi in issues.where((i) => i['approvalStatus'] == 'APPROVED')) {
            final sid = mi['siteId']?.toString();
            if (sid != null && sid.isNotEmpty) siteToolCounts[sid] = (siteToolCounts[sid] ?? 0) + 1;
          }
          final scopedSites = sites.map((st) => {
                ...st,
                'employeeCount': siteWorkerCounts[st['id']?.toString() ?? ''] ?? 0,
                'toolsCount': siteToolCounts[st['id']?.toString() ?? ''] ?? 0,
              }).toList();

          final presentWorkers = <String>{};
          for (final a in att) {
            if (a['status'] == 'PRESENT' || a['status'] == 'HALF_DAY') {
              presentWorkers.add(a['workerId']?.toString() ?? a['id'].toString());
            }
          }
          final pendingMatCount = issues.where((i) => i['approvalStatus'] == 'PENDING').length;
          double todayExp = 0;
          for (final ex in expenses) {
            todayExp += (num.tryParse(ex['amount']?.toString() ?? '0') ?? 0).toDouble();
          }
          double todayAdv = 0;
          for (final ad in advances) {
            todayAdv += (num.tryParse(ad['amount']?.toString() ?? '0') ?? 0).toDouble();
          }

          return {
            'presentWorkersCount': presentWorkers.length,
            'totalWorkersCount': workers.length,
            'activeSitesCount': scopedSites.length,
            'pendingMaterialCount': pendingMatCount,
            'todaySiteExpenses': todayExp,
            'todaySiteAdvances': todayAdv,
            'sitesList': scopedSites,
          };
        }

        // Full Admin dashboard
        final results = await Future.wait([
          _sb.from('Worker').select('id, siteId').eq('status', 'ACTIVE'),
          _sb.from('Attendance').select('id, status, siteId, workerId').gte('date', dayStart).lte('date', dayEnd),
          _sb
              .from('Site')
              .select('*, contract:Contract(*), siteAccess:SiteAccess(user:User(id, name, phone, email, role))')
              .order('name'),
          _sb.from('Invoice').select('id, invoiceNumber, grandTotal, paymentStatus, invoiceDate, status, customer:Customer(name)').order('invoiceDate', ascending: false),
          _sb.from('MaterialIssue').select('id, siteId, approvalStatus'),
          _sb.from('Expense').select('id, amount').gte('date', dayStart).lte('date', dayEnd),
          _sb.from('WorkerAdvance').select('id, amount').gte('date', dayStart).lte('date', dayEnd),
        ]);

        final allWorkers = List<Map<String, dynamic>>.from((results[0] as List).map((e) => Map<String, dynamic>.from(e as Map)));
        final allAtt = List<Map<String, dynamic>>.from((results[1] as List).map((e) => Map<String, dynamic>.from(e as Map)));
        final allSites = List<Map<String, dynamic>>.from((results[2] as List).map((e) => Map<String, dynamic>.from(e as Map)));
        final invoices = results[3] as List;
        final allIssues = List<Map<String, dynamic>>.from((results[4] as List).map((e) => Map<String, dynamic>.from(e as Map)));
        final todayExpenses = List<Map<String, dynamic>>.from((results[5] as List).map((e) => Map<String, dynamic>.from(e as Map)));
        final todayAdvances = List<Map<String, dynamic>>.from((results[6] as List).map((e) => Map<String, dynamic>.from(e as Map)));

        final Map<String, int> siteWorkerCounts = {};
        for (final w in allWorkers) {
          final sid = w['siteId']?.toString();
          if (sid != null && sid.isNotEmpty) {
            siteWorkerCounts[sid] = (siteWorkerCounts[sid] ?? 0) + 1;
          }
        }
        final Map<String, int> siteToolCounts = {};
        for (final mi in allIssues.where((i) => i['approvalStatus'] == 'APPROVED')) {
          final sid = mi['siteId']?.toString();
          if (sid != null && sid.isNotEmpty) {
            siteToolCounts[sid] = (siteToolCounts[sid] ?? 0) + 1;
          }
        }

        final scopedSites = allSites
            .map((st) => {
                  ...st,
                  'employeeCount': siteWorkerCounts[st['id']?.toString() ?? ''] ?? 0,
                  'toolsCount': siteToolCounts[st['id']?.toString() ?? ''] ?? 0,
                })
            .toList();

        final presentWorkers = <String>{};
        for (final a in allAtt) {
          if (a['status'] == 'PRESENT' || a['status'] == 'HALF_DAY') {
            presentWorkers.add(a['workerId']?.toString() ?? a['id'].toString());
          }
        }
        final pendingCount = invoices
            .where((i) => i['status'] != 'CANCELLED' && i['paymentStatus'] != 'PAID')
            .length;
        num monthlySales = 0;
        for (final inv in invoices) {
          if (inv['status'] != 'CANCELLED' &&
              inv['invoiceDate'] != null &&
              inv['invoiceDate'].toString().compareTo(monthStart) >= 0) {
            monthlySales += num.tryParse(inv['grandTotal']?.toString() ?? '0') ?? 0;
          }
        }
        double todayExp = 0;
        for (final ex in todayExpenses) {
          todayExp += (num.tryParse(ex['amount']?.toString() ?? '0') ?? 0).toDouble();
        }
        double todayAdv = 0;
        for (final ad in todayAdvances) {
          todayAdv += (num.tryParse(ad['amount']?.toString() ?? '0') ?? 0).toDouble();
        }

        return {
          'presentWorkersCount': presentWorkers.length,
          'totalWorkersCount': allWorkers.length,
          'activeSitesCount': scopedSites.length,
          'monthlySales': monthlySales,
          'pendingCount': pendingCount,
          'pendingMaterialCount': allIssues.where((i) => i['approvalStatus'] == 'PENDING').length,
          'todaySiteExpenses': todayExp,
          'todaySiteAdvances': todayAdv,
          'sitesList': scopedSites,
          'recentInvoices': invoices.take(4).toList(),
        };
      }

      if (path == '/api/contracts') {
        return await _sb.from('Contract').select('*').order('createdAt', ascending: false);
      }

      if (path.startsWith('/api/sites/') && path.endsWith('/overview')) {
        final siteId = path.split('/')[3];
        if (!isAdmin && !allowedSiteIds.contains(siteId)) {
          throw ApiException('Unauthorized access to this site', 403);
        }
        final now = DateTime.now();
        final todayKey = DateFormat('yyyy-MM-dd').format(now);
        final monthStart = DateTime(now.year, now.month, 1).toIso8601String();
        final monthEnd = DateTime(now.year, now.month + 1, 0, 23, 59, 59).toIso8601String();
        final daysInMonth = DateTime(now.year, now.month + 1, 0).day;

        final results = await Future.wait([
          _sb
              .from('Site')
              .select('*, contract:Contract(*), siteAccess:SiteAccess(*, user:User(id, name, email, phone, role))')
              .eq('id', siteId)
              .maybeSingle(),
          _sb.from('Worker').select('*').eq('siteId', siteId).order('name'),
          _sb.from('Attendance').select('*').gte('date', monthStart).lte('date', monthEnd),
          _sb.from('MaterialIssue').select('*, product:Product(*)').eq('siteId', siteId).order('createdAt', ascending: false),
          _sb.from('MeasurementSheet').select('*').eq('siteId', siteId).order('createdAt', ascending: false),
          _sb.from('WorkerAdvance').select('*').eq('siteId', siteId).gte('date', monthStart).lte('date', monthEnd),
        ]);

        final site = results[0] is Map ? Map<String, dynamic>.from(results[0] as Map) : <String, dynamic>{'id': siteId};
        final workers = List<Map<String, dynamic>>.from((results[1] as List).map((e) => Map<String, dynamic>.from(e as Map)));
        final monthAtt = List<Map<String, dynamic>>.from((results[2] as List).map((e) => Map<String, dynamic>.from(e as Map)));
        final issues = List<Map<String, dynamic>>.from((results[3] as List).map((e) => Map<String, dynamic>.from(e as Map)));
        final measurements = List<Map<String, dynamic>>.from((results[4] as List).map((e) => Map<String, dynamic>.from(e as Map)));
        final advances = List<Map<String, dynamic>>.from((results[5] as List).map((e) => Map<String, dynamic>.from(e as Map)));

        int todayPresent = 0;
        int todayAbsent = 0;
        int todayHalfDay = 0;
        double totalMonthSalary = 0;

        final enrichedWorkers = workers.map((w) {
          final wid = w['id'].toString();
          final wAtt = monthAtt.where((a) => a['workerId']?.toString() == wid).toList();
          String todayStatus = 'UNMARKED';
          double presentDays = 0;
          double otHours = 0;

          for (final a in wAtt) {
            final st = a['status']?.toString() ?? '';
            final dt = (a['date'] ?? '').toString();
            if (dt.startsWith(todayKey)) {
              todayStatus = st;
            }
            if (st == 'PRESENT') {
              presentDays += 1.0;
            } else if (st == 'HALF_DAY') {
              presentDays += 0.5;
            }
            otHours += (num.tryParse(a['overtimeHours']?.toString() ?? '0') ?? 0).toDouble();
          }

          double unsettledAdv = 0;
          for (final adv in advances.where((ad) => ad['workerId']?.toString() == wid && ad['settledInSlipId'] == null)) {
            unsettledAdv += (num.tryParse(adv['amount']?.toString() ?? '0') ?? 0).toDouble();
          }

          if (w['status'] == 'ACTIVE') {
            if (todayStatus == 'PRESENT') todayPresent++;
            if (todayStatus == 'ABSENT') todayAbsent++;
            if (todayStatus == 'HALF_DAY') todayHalfDay++;
          }

          final salaryType = w['salaryType']?.toString() ?? 'DAILY';
          final basic = (num.tryParse(w['basicSalary']?.toString() ?? '0') ?? 0).toDouble();
          final dailyRate = salaryType == 'DAILY' ? basic : (daysInMonth > 0 ? basic / daysInMonth : 0.0);
          final earned = (presentDays * dailyRate) + (otHours * (dailyRate / 8.0));
          totalMonthSalary += earned;

          return {
            ...w,
            'todayStatus': todayStatus,
            'monthPresentDays': presentDays,
            'monthOtHours': otHours,
            'monthEarnedSalary': double.parse(earned.toStringAsFixed(2)),
            'unsettledAdvance': double.parse(unsettledAdv.toStringAsFixed(2)),
          };
        }).toList();

        return {
          'site': site,
          'workers': enrichedWorkers,
          'todaySummary': {
            'present': todayPresent,
            'absent': todayAbsent,
            'halfDay': todayHalfDay,
            'totalActive': workers.where((w) => w['status'] == 'ACTIVE').length,
          },
          'totalMonthSalary': double.parse(totalMonthSalary.toStringAsFixed(2)),
          'toolsAndMaterials': issues,
          'measurements': measurements,
        };
      }

      if (path == '/api/sites') {
        if (!isAdmin && allowedSiteIds.isEmpty) return <dynamic>[];
        var req = _sb
            .from('Site')
            .select('*, contract:Contract(*), workers:Worker(id, status), materialIssues:MaterialIssue(id, approvalStatus), siteAccess:SiteAccess(*, user:User(id, name, email, phone, role))');
        if (!isAdmin) {
          req = req.inFilter('id', allowedSiteIds);
        }
        final rawSites = await req.order('name');
        final list = List<Map<String, dynamic>>.from((rawSites as List).map((e) {
          final m = Map<String, dynamic>.from(e as Map);
          final ws = (m['workers'] as List?) ?? const [];
          final mis = (m['materialIssues'] as List?) ?? const [];
          m['employeeCount'] = ws.where((w) => w['status'] == 'ACTIVE').length;
          m['toolsCount'] = mis.where((mi) => mi['approvalStatus'] == 'APPROVED').length;
          return m;
        }));
        return list;
      }

      if (path == '/api/products') {
        return await _sb.from('Product').select('*').order('name');
      }

      if (path.startsWith('/api/workers/') && path.endsWith('/attendance')) {
        final parts = path.split('/');
        final workerId = parts[3];
        final month = int.tryParse(query?['month']?.toString() ?? '') ?? DateTime.now().month;
        final year = int.tryParse(query?['year']?.toString() ?? '') ?? DateTime.now().year;
        final start = DateTime(year, month, 1).toIso8601String();
        final end = DateTime(year, month + 1, 0, 23, 59, 59).toIso8601String();
        return await _sb
            .from('Attendance')
            .select('*, site:Site(name)')
            .eq('workerId', workerId)
            .gte('date', start)
            .lte('date', end)
            .order('date', ascending: false);
      }

      if (path == '/api/workers') {
        if (!isAdmin && allowedSiteIds.isEmpty) return <dynamic>[];
        var req = _sb.from('Worker').select('*, site:Site(id, name, location)');
        if (query?['status'] != null && query!['status'].toString().isNotEmpty) {
          req = req.eq('status', query['status'].toString());
        }
        if (query?['siteId'] != null && query!['siteId'].toString().isNotEmpty) {
          final reqSid = query['siteId'].toString();
          if (!isAdmin && !allowedSiteIds.contains(reqSid)) return <dynamic>[];
          req = req.eq('siteId', reqSid);
        } else if (!isAdmin) {
          req = req.inFilter('siteId', allowedSiteIds);
        }
        return await req.order('createdAt', ascending: false);
      }

      if (path == '/api/attendance') {
        if (!isAdmin && allowedSiteIds.isEmpty) return <dynamic>[];
        final dateStr = (query?['date'] ?? DateFormat('yyyy-MM-dd').format(DateTime.now())).toString();
        final d = DateTime.parse(dateStr);
        final dayStart = DateTime(d.year, d.month, d.day).toIso8601String();
        final dayEnd = DateTime(d.year, d.month, d.day, 23, 59, 59).toIso8601String();

        var req = _sb.from('Attendance').select('*').gte('date', dayStart).lte('date', dayEnd);
        if (query?['shift'] != null && query!['shift'].toString().isNotEmpty) {
          req = req.eq('shift', query['shift'].toString());
        }
        if (query?['siteId'] != null && query!['siteId'].toString().isNotEmpty) {
          final reqSid = query['siteId'].toString();
          if (!isAdmin && !allowedSiteIds.contains(reqSid)) return <dynamic>[];
          req = req.eq('siteId', reqSid);
        } else if (!isAdmin) {
          req = req.inFilter('siteId', allowedSiteIds);
        }
        return await req;
      }

      if (path == '/api/salary-slips') {
        return await _sb
            .from('SalarySlip')
            .select('*, worker:Worker(*)')
            .order('generatedAt', ascending: false);
      }

      if (path == '/api/certificates') {
        if (query?['action'] == 'next-serial') {
          final year = DateTime.now().year;
          final prefix = 'BK/$year/';
          final latest = await _sb
              .from('ExperienceCertificate')
              .select('certificateNo')
              .ilike('certificateNo', '$prefix%')
              .order('certificateNo', ascending: false)
              .limit(1)
              .maybeSingle();
          int nextSeq = 1;
          if (latest != null && latest['certificateNo'] != null) {
            final parts = latest['certificateNo'].toString().split('/');
            final lastNum = int.tryParse(parts.last);
            if (lastNum != null) nextSeq = lastNum + 1;
          }
          return {'nextSerial': '$prefix${nextSeq.toString().padLeft(4, '0')}'};
        }
        return await _sb
            .from('ExperienceCertificate')
            .select('*, worker:Worker(*)')
            .order('issuedDate', ascending: false);
      }

      if (path == '/api/material-issues') {
        if (!isAdmin && allowedSiteIds.isEmpty) return <dynamic>[];
        var req = _sb.from('MaterialIssue').select('*, site:Site(*), product:Product(*)');
        if (query?['status'] != null && query!['status'].toString().isNotEmpty) {
          req = req.eq('approvalStatus', query['status'].toString());
        }
        if (query?['siteId'] != null && query!['siteId'].toString().isNotEmpty) {
          final reqSid = query['siteId'].toString();
          if (!isAdmin && !allowedSiteIds.contains(reqSid)) return <dynamic>[];
          req = req.eq('siteId', reqSid);
        } else if (!isAdmin) {
          req = req.inFilter('siteId', allowedSiteIds);
        }
        return await req.order('createdAt', ascending: false);
      }

      if (path == '/api/measurement-sheets') {
        if (!isAdmin && allowedSiteIds.isEmpty) return <dynamic>[];
        var req = _sb.from('MeasurementSheet').select('*, site:Site(*)');
        if (query?['siteId'] != null && query!['siteId'].toString().isNotEmpty) {
          final reqSid = query['siteId'].toString();
          if (!isAdmin && !allowedSiteIds.contains(reqSid)) return <dynamic>[];
          req = req.eq('siteId', reqSid);
        } else if (!isAdmin) {
          req = req.inFilter('siteId', allowedSiteIds);
        }
        return await req.order('createdAt', ascending: false);
      }

      if (path == '/api/expenses') {
        if (!isAdmin && allowedSiteIds.isEmpty) return <dynamic>[];
        var req = _sb.from('Expense').select('*, site:Site(id, name)');
        if (query?['siteId'] != null && query!['siteId'].toString().isNotEmpty) {
          final reqSid = query['siteId'].toString();
          if (!isAdmin && !allowedSiteIds.contains(reqSid)) return <dynamic>[];
          req = req.eq('siteId', reqSid);
        } else if (!isAdmin) {
          req = req.inFilter('siteId', allowedSiteIds);
        }
        return await req.order('date', ascending: false);
      }

      if (path == '/api/advances') {
        if (!isAdmin && allowedSiteIds.isEmpty) return <dynamic>[];
        var req = _sb.from('WorkerAdvance').select('*, worker:Worker(id, name, designation, siteId), site:Site(id, name)');
        if (query?['workerId'] != null && query!['workerId'].toString().isNotEmpty) {
          req = req.eq('workerId', query['workerId'].toString());
        }
        if (query?['siteId'] != null && query!['siteId'].toString().isNotEmpty) {
          final reqSid = query['siteId'].toString();
          if (!isAdmin && !allowedSiteIds.contains(reqSid)) return <dynamic>[];
          req = req.eq('siteId', reqSid);
        } else if (!isAdmin) {
          req = req.inFilter('siteId', allowedSiteIds);
        }
        if (query?['month'] != null && query?['year'] != null) {
          final m = int.tryParse(query!['month'].toString());
          final y = int.tryParse(query['year'].toString());
          if (m != null && y != null) {
            final start = DateTime(y, m, 1).toIso8601String();
            final end = DateTime(y, m + 1, 0, 23, 59, 59).toIso8601String();
            req = req.gte('date', start).lte('date', end);
          }
        }
        if (query?['unsettledOnly'] == true) {
          req = req.isFilter('settledInSlipId', null);
        }
        return await req.order('date', ascending: false);
      }

      if (path == '/api/site-progress') {
        if (!isAdmin && allowedSiteIds.isEmpty) return <dynamic>[];
        var req = _sb.from('SiteProgressLog').select('*, site:Site(id, name)');
        if (query?['siteId'] != null && query!['siteId'].toString().isNotEmpty) {
          final reqSid = query['siteId'].toString();
          if (!isAdmin && !allowedSiteIds.contains(reqSid)) return <dynamic>[];
          req = req.eq('siteId', reqSid);
        } else if (!isAdmin) {
          req = req.inFilter('siteId', allowedSiteIds);
        }
        return await req.order('date', ascending: false);
      }

      if (path == '/api/customers') {
        return await _sb.from('Customer').select('*').order('name');
      }

      if (path == '/api/users') {
        return await _sb
            .from('User')
            .select('*, siteAccess:SiteAccess(*, contract:Contract(*), site:Site(*))')
            .order('createdAt', ascending: false);
      }

      if (path == '/api/invoices') {
        return await _sb
            .from('Invoice')
            .select('*, customer:Customer(*), items:InvoiceItem(*)')
            .order('invoiceDate', ascending: false);
      }

      throw ApiException('Unsupported GET route: $path');
    } on PostgrestException catch (e) {
      throw ApiException(e.message);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(e.toString());
    }
  }

  Future<dynamic> post(String path, {dynamic data}) async {
    try {
      final body = Map<String, dynamic>.from((data as Map?) ?? {});
      final nowIso = DateTime.now().toIso8601String();

      if (path == '/api/users') {
        final email = (body['email'] ?? '').toString().trim().toLowerCase();
        final name = (body['name'] ?? '').toString().trim();
        final password = (body['password'] ?? '').toString();
        final phone = body['phone']?.toString().trim() ?? '';
        final role = body['role']?.toString() == 'ADMIN' ? 'ADMIN' : 'SITE_MANAGER';

        if (email.isEmpty || !email.contains('@')) {
          throw ApiException('Valid email is required');
        }
        if (name.isEmpty) {
          throw ApiException('Name is required');
        }
        if (password.length < 6) {
          throw ApiException('Password must be at least 6 characters');
        }

        final res = await _sb.rpc('erp_admin_upsert_user', params: {
          'p_email': email,
          'p_password': password,
          'p_name': name,
          'p_phone': phone,
          'p_role': role,
        });
        final userMap = Map<String, dynamic>.from(res as Map);
        final userId = userMap['id']?.toString() ?? '';
        if (userId.isNotEmpty && body['siteIds'] is List) {
          final siteIds = (body['siteIds'] as List).map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
          await _sb.rpc('erp_admin_set_user_site_access', params: {
            'p_user_id': userId,
            'p_site_ids': role == 'SITE_MANAGER' ? siteIds : <String>[],
          });
        }
        return userMap;
      }

      if (path == '/api/sites') {
        String? contractId = body['contractId']?.toString();
        if (contractId == null || contractId.isEmpty) {
          final existing = await _sb.from('Contract').select('id').limit(1).maybeSingle();
          if (existing != null) {
            contractId = existing['id'].toString();
          } else {
            final newContractId = _newId();
            await _sb.from('Contract').insert({
              'id': newContractId,
              'contractNumber': 'CNT-${DateTime.now().year}-001',
              'name': 'General Engineering Contract',
              'createdAt': nowIso,
              'updatedAt': nowIso,
            });
            contractId = newContractId;
          }
        }
        return await _sb.from('Site').insert({
          'id': _newId(),
          'contractId': contractId,
          'name': body['name']?.toString().trim() ?? 'New Site',
          if (body['location'] != null && body['location'].toString().trim().isNotEmpty)
            'location': body['location'].toString().trim(),
          'createdAt': nowIso,
          'updatedAt': nowIso,
        }).select().single();
      }

      if (path == '/api/workers') {
        body['id'] ??= _newId();
        body['createdAt'] ??= nowIso;
        body['updatedAt'] = nowIso;
        if (body['joiningDate'] != null && !body['joiningDate'].toString().contains('T')) {
          body['joiningDate'] = '${body['joiningDate']}T00:00:00.000Z';
        }
        return await _sb.from('Worker').insert(body).select().single();
      }

      final auth = _auth;
      final isAdmin = auth.isAdmin;
      final allowedSiteIds = auth.allowedSiteIds;

      if (path == '/api/attendance') {
        final workerId = body['workerId'].toString();
        final dateStr = body['date'].toString();
        final shift = (body['shift']?.toString() ?? 'DAY').toUpperCase();
        String? siteId = body['siteId']?.toString().trim();
        if (siteId == null || siteId.isEmpty) {
          final wRow = await _sb.from('Worker').select('siteId').eq('id', workerId).maybeSingle();
          siteId = wRow?['siteId']?.toString();
        }
        if (!isAdmin && (siteId == null || !allowedSiteIds.contains(siteId))) {
          throw ApiException('Unauthorized to mark attendance for this site', 403);
        }

        final d = DateTime.parse(dateStr);
        final dayStart = DateTime(d.year, d.month, d.day).toIso8601String();
        final dayEnd = DateTime(d.year, d.month, d.day, 23, 59, 59).toIso8601String();

        final existingList = await _sb
            .from('Attendance')
            .select('id')
            .eq('workerId', workerId)
            .eq('shift', shift)
            .gte('date', dayStart)
            .lte('date', dayEnd)
            .order('createdAt', ascending: false) as List;

        if (existingList.isNotEmpty) {
          final primaryId = existingList.first['id'].toString();
          if (existingList.length > 1) {
            for (final dup in existingList.skip(1)) {
              await _sb.from('Attendance').delete().eq('id', dup['id'].toString());
            }
          }
          await _sb.from('Attendance').update({
            'status': body['status'],
            'overtimeHours': body['overtimeHours'] ?? 0,
            'shift': shift,
            if (siteId != null && siteId.isNotEmpty) 'siteId': siteId,
            if (body['notes'] != null) 'notes': body['notes'],
            if ((body['createdByUserId'] ?? auth.userId).toString().isNotEmpty)
              'createdByUserId': body['createdByUserId'] ?? auth.userId,
            if ((body['createdByName'] ?? auth.userName).toString().isNotEmpty)
              'createdByName': body['createdByName'] ?? auth.userName,
          }).eq('id', primaryId);
          return {'id': primaryId, 'status': body['status'], 'shift': shift, 'overtimeHours': body['overtimeHours'] ?? 0};
        } else {
          final insertPayload = <String, dynamic>{
            'id': _newId(),
            'workerId': workerId,
            'date': '${dateStr.substring(0, 10)}T09:00:00.000Z',
            'status': body['status'],
            'shift': shift,
            'overtimeHours': body['overtimeHours'] ?? 0,
            if (siteId != null && siteId.isNotEmpty) 'siteId': siteId,
            if (body['notes'] != null) 'notes': body['notes'],
            'createdByUserId': body['createdByUserId'] ?? auth.userId,
            'createdByName': body['createdByName'] ?? auth.userName,
            'createdAt': nowIso,
          };
          await _sb.from('Attendance').insert(insertPayload);
          return {'id': insertPayload['id'], 'status': body['status'], 'shift': shift, 'overtimeHours': body['overtimeHours'] ?? 0};
        }
      }

      if (path == '/api/attendance/bulk') {
        final siteId = (body['siteId'] ?? '').toString().trim();
        if (siteId.isEmpty) {
          throw ApiException('Please select a site before marking all present.');
        }
        if (!isAdmin && !allowedSiteIds.contains(siteId)) {
          throw ApiException('Unauthorized to bulk mark attendance for this site', 403);
        }

        final dateStr = body['date'].toString();
        final shift = (body['shift']?.toString() ?? 'DAY').toUpperCase();
        final d = DateTime.parse(dateStr);
        final dayStart = DateTime(d.year, d.month, d.day).toIso8601String();
        final dayEnd = DateTime(d.year, d.month, d.day, 23, 59, 59).toIso8601String();

        final siteWorkers = await _sb
            .from('Worker')
            .select('id')
            .eq('status', 'ACTIVE')
            .eq('siteId', siteId) as List;
        if (siteWorkers.isEmpty) {
          return {'success': true, 'count': 0};
        }

        final existingRows = await _sb
            .from('Attendance')
            .select('id, workerId')
            .eq('siteId', siteId)
            .eq('shift', shift)
            .gte('date', dayStart)
            .lte('date', dayEnd) as List;
        final existingByWorker = {for (final r in existingRows) r['workerId'].toString(): r['id'].toString()};

        for (final w in siteWorkers) {
          final wId = w['id'].toString();
          if (existingByWorker.containsKey(wId)) {
            await _sb.from('Attendance').update({
              'status': 'PRESENT',
              'shift': shift,
              'overtimeHours': 0,
              'siteId': siteId,
              'notes': 'Bulk marked present',
              'createdByUserId': body['createdByUserId'] ?? auth.userId,
              'createdByName': body['createdByName'] ?? auth.userName,
            }).eq('id', existingByWorker[wId]!);
          } else {
            await _sb.from('Attendance').insert({
              'id': _newId(),
              'workerId': wId,
              'siteId': siteId,
              'date': '${dateStr.substring(0, 10)}T09:00:00.000Z',
              'status': 'PRESENT',
              'shift': shift,
              'overtimeHours': 0,
              'notes': 'Bulk marked present',
              'createdByUserId': body['createdByUserId'] ?? auth.userId,
              'createdByName': body['createdByName'] ?? auth.userName,
              'createdAt': nowIso,
            });
          }
        }
        return {'success': true, 'count': siteWorkers.length};
      }

      if (path == '/api/salary-slips') {
        final settledAdvanceIds = body.remove('settledAdvanceIds');
        final month = int.parse(body['month'].toString());
        final year = int.parse(body['year'].toString());
        final prefix = 'BK-SAL-$year-${month.toString().padLeft(2, '0')}-';
        final latest = await _sb
            .from('SalarySlip')
            .select('slipNumber')
            .ilike('slipNumber', '$prefix%')
            .order('slipNumber', ascending: false)
            .limit(1)
            .maybeSingle();

        int seq = 1;
        if (latest != null && latest['slipNumber'] != null) {
          final parts = latest['slipNumber'].toString().split('-');
          final lastSeq = int.tryParse(parts.last);
          if (lastSeq != null) seq = lastSeq + 1;
        }
        final slipId = _newId();
        body['id'] = slipId;
        body['slipNumber'] = '$prefix${seq.toString().padLeft(4, '0')}';
        body['generatedAt'] = nowIso;
        final createdSlip = await _sb.from('SalarySlip').insert(body).select().single();

        if (settledAdvanceIds is List && settledAdvanceIds.isNotEmpty) {
          final advIds = settledAdvanceIds.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
          if (advIds.isNotEmpty) {
            await _sb.from('WorkerAdvance').update({'settledInSlipId': slipId}).inFilter('id', advIds);
          }
        }
        return createdSlip;
      }

      if (path == '/api/certificates') {
        body['id'] = _newId();
        body['issuedDate'] = nowIso;
        body['createdAt'] = nowIso;
        body['updatedAt'] = nowIso;
        if (body['joiningDate'] != null && !body['joiningDate'].toString().contains('T')) {
          body['joiningDate'] = '${body['joiningDate']}T00:00:00.000Z';
        }
        if (body['relievingDate'] != null && !body['relievingDate'].toString().contains('T')) {
          body['relievingDate'] = '${body['relievingDate']}T00:00:00.000Z';
        }
        return await _sb.from('ExperienceCertificate').insert(body).select().single();
      }

      if (path == '/api/material-issues') {
        body['id'] = _newId();
        body['approvalStatus'] ??= 'PENDING';
        body['createdAt'] = nowIso;
        body['updatedAt'] = nowIso;
        return await _sb.from('MaterialIssue').insert(body).select().single();
      }

      if (path == '/api/inventory/allocate') {
        final siteId = body['siteId']?.toString() ?? '';
        final productId = body['productId']?.toString() ?? '';
        final qty = (num.tryParse(body['qty']?.toString() ?? '0') ?? 0).toDouble();
        final reason = body['reason']?.toString().trim() ?? '';
        final allocatedBy = body['allocatedBy']?.toString() ?? 'Admin';
        if (siteId.isEmpty || productId.isEmpty || qty <= 0) {
          throw ApiException('Site, item, and positive quantity are required');
        }

        final prod = await _sb.from('Product').select('id, name, stockQty').eq('id', productId).single();
        final currStock = (num.tryParse(prod['stockQty']?.toString() ?? '0') ?? 0).toDouble();
        final newStock = (currStock - qty).clamp(0, double.infinity);

        final createdIssue = await _sb.from('MaterialIssue').insert({
          'id': _newId(),
          'siteId': siteId,
          'productId': productId,
          'qty': qty,
          'reason': reason.isNotEmpty ? reason : 'Allocated to site',
          'approvalStatus': 'APPROVED',
          'createdByUserId': body['createdByUserId']?.toString() ?? 'admin',
          'createdByName': allocatedBy,
          'createdAt': nowIso,
          'updatedAt': nowIso,
        }).select('*, product:Product(*), site:Site(*)').single();

        await _sb.from('StockMovement').insert({
          'id': _newId(),
          'productId': productId,
          'type': 'OUT',
          'qty': qty,
          'reason': 'Allocated to site${reason.isNotEmpty ? ': $reason' : ''}',
          'createdAt': nowIso,
        });

        await _sb.from('Product').update({'stockQty': newStock, 'updatedAt': nowIso}).eq('id', productId);
        return createdIssue;
      }

      if (path == '/api/inventory/return') {
        final issueId = body['issueId']?.toString() ?? '';
        if (issueId.isEmpty) throw ApiException('issueId is required');
        final issue = await _sb.from('MaterialIssue').select('*, product:Product(id, stockQty)').eq('id', issueId).maybeSingle();
        if (issue == null) throw ApiException('Allocation not found');

        final productId = issue['productId'].toString();
        final qty = (num.tryParse(issue['qty']?.toString() ?? '0') ?? 0).toDouble();
        final currStock = (num.tryParse(issue['product']?['stockQty']?.toString() ?? '0') ?? 0).toDouble();

        await _sb.from('MaterialIssue').delete().eq('id', issueId);
        await _sb.from('StockMovement').insert({
          'id': _newId(),
          'productId': productId,
          'type': 'IN',
          'qty': qty,
          'reason': 'Returned from site to warehouse',
          'createdAt': nowIso,
        });
        await _sb.from('Product').update({'stockQty': currStock + qty, 'updatedAt': nowIso}).eq('id', productId);
        return {'success': true};
      }

      if (path == '/api/expenses') {
        final siteId = body['siteId']?.toString().trim();
        if (!isAdmin && (siteId == null || siteId.isEmpty || !allowedSiteIds.contains(siteId))) {
          throw ApiException('Site Manager must log expenses under an assigned site', 403);
        }
        body['id'] = _newId();
        body['createdAt'] = nowIso;
        body['createdByUserId'] ??= auth.userId;
        body['createdByName'] ??= auth.userName;
        if (siteId == null || siteId.isEmpty) body.remove('siteId');
        if (body['date'] != null && !body['date'].toString().contains('T')) {
          body['date'] = '${body['date']}T00:00:00.000Z';
        }
        return await _sb.from('Expense').insert(body).select('*, site:Site(id, name)').single();
      }

      if (path == '/api/advances') {
        final workerId = (body['workerId'] ?? '').toString().trim();
        final amount = num.tryParse(body['amount']?.toString() ?? '0') ?? 0;
        if (workerId.isEmpty || amount <= 0) {
          throw ApiException('Worker and positive amount are required');
        }
        String? siteId = body['siteId']?.toString().trim();
        if (siteId == null || siteId.isEmpty) {
          final wRow = await _sb.from('Worker').select('siteId').eq('id', workerId).maybeSingle();
          siteId = wRow?['siteId']?.toString();
        }
        if (!isAdmin && (siteId == null || !allowedSiteIds.contains(siteId))) {
          throw ApiException('Unauthorized to record advance for this site', 403);
        }
        final dateVal = body['date']?.toString() ?? DateFormat('yyyy-MM-dd').format(DateTime.now());
        final insertMap = <String, dynamic>{
          'id': _newId(),
          'workerId': workerId,
          if (siteId != null && siteId.isNotEmpty) 'siteId': siteId,
          'amount': amount,
          'date': dateVal.contains('T') ? dateVal : '${dateVal}T09:00:00.000Z',
          'mode': (body['mode']?.toString() ?? 'CASH').toUpperCase(),
          if (body['notes'] != null && body['notes'].toString().trim().isNotEmpty)
            'notes': body['notes'].toString().trim(),
          'createdByUserId': body['createdByUserId'] ?? auth.userId,
          'createdByName': body['createdByName'] ?? auth.userName,
          'createdAt': nowIso,
        };
        return await _sb
            .from('WorkerAdvance')
            .insert(insertMap)
            .select('*, worker:Worker(id, name, designation, siteId), site:Site(id, name)')
            .single();
      }

      if (path == '/api/measurement-sheets') {
        final siteId = (body['siteId'] ?? '').toString().trim();
        final boqItem = (body['boqItem'] ?? '').toString().trim();
        final qty = (num.tryParse(body['qty']?.toString() ?? '0') ?? 0).toDouble();
        final rate = (num.tryParse(body['rate']?.toString() ?? '0') ?? 0).toDouble();
        if (siteId.isEmpty || boqItem.isEmpty || qty <= 0) {
          throw ApiException('Site, BOQ item, and positive quantity are required');
        }
        if (!isAdmin && !allowedSiteIds.contains(siteId)) {
          throw ApiException('Unauthorized access to this site', 403);
        }
        return await _sb.from('MeasurementSheet').insert({
          'id': _newId(),
          'siteId': siteId,
          'boqItem': boqItem,
          if (body['description'] != null) 'description': body['description'].toString().trim(),
          'qty': qty,
          'rate': rate,
          'amount': body['amount'] ?? (qty * rate),
          'createdByUserId': auth.userId,
          'createdByName': auth.userName,
          'createdAt': nowIso,
          'updatedAt': nowIso,
        }).select('*, site:Site(*)').single();
      }

      if (path == '/api/site-progress') {
        final siteId = (body['siteId'] ?? '').toString().trim();
        final workSummary = (body['workSummary'] ?? '').toString().trim();
        if (siteId.isEmpty || workSummary.isEmpty) {
          throw ApiException('Site and work summary are required');
        }
        if (!isAdmin && !allowedSiteIds.contains(siteId)) {
          throw ApiException('Unauthorized access to this site', 403);
        }
        final dateVal = body['date']?.toString() ?? DateFormat('yyyy-MM-dd').format(DateTime.now());
        return await _sb.from('SiteProgressLog').insert({
          'id': _newId(),
          'siteId': siteId,
          'date': dateVal.contains('T') ? dateVal : '${dateVal}T09:00:00.000Z',
          'workSummary': workSummary,
          if (body['photoUrl'] != null && body['photoUrl'].toString().isNotEmpty) 'photoUrl': body['photoUrl'],
          if (body['workersCount'] != null) 'workersCount': int.tryParse(body['workersCount'].toString()),
          'createdByUserId': auth.userId.isNotEmpty ? auth.userId : 'mobile_user',
          'createdByName': auth.userName.isNotEmpty ? auth.userName : 'Site Manager',
          'createdAt': nowIso,
        }).select('*, site:Site(id, name)').single();
      }

      if (path == '/api/customers') {
        body['id'] ??= _newId();
        body['status'] ??= 'ACTIVE';
        body['createdAt'] ??= nowIso;
        body['updatedAt'] = nowIso;
        return await _sb.from('Customer').insert(body).select().single();
      }

      if (path == '/api/invoices') {
        final year = DateTime.now().year;
        final prefix = 'BK-$year-';
        final latest = await _sb
            .from('Invoice')
            .select('invoiceNumber')
            .ilike('invoiceNumber', '$prefix%')
            .order('invoiceNumber', ascending: false)
            .limit(1)
            .maybeSingle();

        int seq = 1;
        if (latest != null && latest['invoiceNumber'] != null) {
          final parts = latest['invoiceNumber'].toString().split('-');
          final lastSeq = int.tryParse(parts.last);
          if (lastSeq != null) seq = lastSeq + 1;
        }

        final invoiceId = _newId();
        final items = List<Map<String, dynamic>>.from((body.remove('items') as List?) ?? []);
        final invDate = body['invoiceDate']?.toString() ?? DateFormat('yyyy-MM-dd').format(DateTime.now());
        final dueDate = body['dueDate']?.toString();

        final invoiceRow = {
          'id': invoiceId,
          'invoiceNumber': '$prefix${seq.toString().padLeft(6, '0')}',
          'customerId': body['customerId'],
          'invoiceDate': invDate.contains('T') ? invDate : '${invDate}T00:00:00.000Z',
          if (dueDate != null && dueDate.isNotEmpty)
            'dueDate': dueDate.contains('T') ? dueDate : '${dueDate}T00:00:00.000Z',
          'subTotal': body['subTotal'] ?? 0,
          'discountTotal': body['discountTotal'] ?? 0,
          'cgstTotal': body['cgstTotal'] ?? 0,
          'sgstTotal': body['sgstTotal'] ?? 0,
          'igstTotal': body['igstTotal'] ?? 0,
          'grandTotal': body['grandTotal'] ?? 0,
          'amountInWords': body['amountInWords'] ?? '',
          'notes': body['notes'] ?? '',
          'terms': body['terms'] ?? '',
          'status': body['status'] ?? 'FINAL',
          'paymentStatus': 'UNPAID',
          'createdAt': nowIso,
          'updatedAt': nowIso,
        };

        final createdInv = await _sb.from('Invoice').insert(invoiceRow).select().single();

        if (items.isNotEmpty) {
          final itemRows = items.map((it) => {
                'id': _newId(),
                'invoiceId': invoiceId,
                if (it['productId'] != null) 'productId': it['productId'],
                'description': it['description'] ?? 'Item',
                'qty': it['qty'] ?? 1,
                'unit': it['unit'] ?? 'Nos',
                'rate': it['rate'] ?? 0,
                'discount': it['discount'] ?? 0,
                'gstPercent': it['gstPercent'] ?? 18,
                'cgst': it['cgst'] ?? 0,
                'sgst': it['sgst'] ?? 0,
                'igst': it['igst'] ?? 0,
                'amount': it['amount'] ?? 0,
              }).toList();
          await _sb.from('InvoiceItem').insert(itemRows);
        }

        return createdInv;
      }

      if (path == '/api/payments') {
        body['id'] = _newId();
        body['createdAt'] = nowIso;
        if (body['paymentDate'] != null && !body['paymentDate'].toString().contains('T')) {
          body['paymentDate'] = '${body['paymentDate']}T00:00:00.000Z';
        }
        final created = await _sb.from('Payment').insert(body).select().single();

        // Update invoice paymentStatus
        final invId = body['invoiceId'].toString();
        final inv = await _sb.from('Invoice').select('grandTotal').eq('id', invId).maybeSingle();
        final payments = await _sb.from('Payment').select('amount').eq('invoiceId', invId) as List;
        num totalPaid = 0;
        for (final p in payments) {
          totalPaid += num.tryParse(p['amount']?.toString() ?? '0') ?? 0;
        }
        final grandTotal = num.tryParse(inv?['grandTotal']?.toString() ?? '0') ?? 0;
        final newStatus = totalPaid >= grandTotal ? 'PAID' : (totalPaid > 0 ? 'PARTIAL' : 'UNPAID');
        await _sb.from('Invoice').update({'paymentStatus': newStatus, 'updatedAt': nowIso}).eq('id', invId);

        return created;
      }

      throw ApiException('Unsupported POST route: $path');
    } on PostgrestException catch (e) {
      throw ApiException(e.message);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(e.toString());
    }
  }

  Future<dynamic> patch(String path, {dynamic data}) async {
    try {
      final body = Map<String, dynamic>.from((data as Map?) ?? {});
      final nowIso = DateTime.now().toIso8601String();

      if (path == '/api/material-issues') {
        final id = body['id'].toString();
        return await _sb
            .from('MaterialIssue')
            .update({'approvalStatus': body['approvalStatus'], 'updatedAt': nowIso})
            .eq('id', id)
            .select()
            .single();
      }

      if (path.startsWith('/api/workers/') && path.endsWith('/transfer')) {
        if (!_auth.isAdmin) {
          throw ApiException('Only Admin can transfer workers between sites', 403);
        }
        final parts = path.split('/');
        final id = parts[3];
        final targetSiteId = body['siteId']?.toString().trim();
        return await _sb
            .from('Worker')
            .update({
              'siteId': (targetSiteId != null && targetSiteId.isNotEmpty) ? targetSiteId : null,
              'updatedAt': nowIso,
            })
            .eq('id', id)
            .select('*, site:Site(id, name, location)')
            .single();
      }

      if (path.startsWith('/api/workers/')) {
        final id = path.split('/').last;
        body['updatedAt'] = nowIso;
        if (body['joiningDate'] != null && !body['joiningDate'].toString().contains('T')) {
          body['joiningDate'] = '${body['joiningDate']}T00:00:00.000Z';
        }
        return await _sb.from('Worker').update(body).eq('id', id).select().single();
      }

      if (path.startsWith('/api/users/')) {
        final id = path.split('/').last;
        if (body['status'] != null) {
          await _sb.rpc('erp_admin_set_user_status', params: {
            'p_user_id': id,
            'p_status': body['status'].toString(),
          });
        }
        body.remove('status');
        if (body.containsKey('siteIds')) {
          final raw = body.remove('siteIds');
          final siteIds = raw is List ? raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList() : <String>[];
          await _sb.rpc('erp_admin_set_user_site_access', params: {
            'p_user_id': id,
            'p_site_ids': siteIds,
          });
        }
        if (body.isEmpty) return {'id': id, 'success': true};
        body['updatedAt'] = nowIso;
        return await _sb.from('User').update(body).eq('id', id).select().single();
      }

      if (path.startsWith('/api/salary-slips/')) {
        final id = path.split('/').last;
        if (body['paymentDate'] != null && !body['paymentDate'].toString().contains('T')) {
          body['paymentDate'] = '${body['paymentDate']}T00:00:00.000Z';
        }
        return await _sb.from('SalarySlip').update(body).eq('id', id).select().single();
      }

      throw ApiException('Unsupported PATCH route: $path');
    } on PostgrestException catch (e) {
      throw ApiException(e.message);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(e.toString());
    }
  }

  Future<dynamic> put(String path, {dynamic data}) async => patch(path, data: data);

  Future<dynamic> delete(String path, {Map<String, dynamic>? query}) async {
    try {
      if (path == '/api/attendance') {
        final workerId = query?['workerId']?.toString();
        final dateStr = query?['date']?.toString() ?? DateFormat('yyyy-MM-dd').format(DateTime.now());
        final d = DateTime.parse(dateStr);
        final dayStart = DateTime(d.year, d.month, d.day).toIso8601String();
        final dayEnd = DateTime(d.year, d.month, d.day, 23, 59, 59).toIso8601String();

        var req = _sb.from('Attendance').delete().gte('date', dayStart).lte('date', dayEnd);
        if (workerId != null && workerId.isNotEmpty) {
          req = req.eq('workerId', workerId);
        }
        if (query?['shift'] != null && query!['shift'].toString().isNotEmpty) {
          req = req.eq('shift', query['shift'].toString().toUpperCase());
        }
        await req;
        return {'success': true};
      }
      if (path.startsWith('/api/invoices/')) {
        final invoiceId = path.split('/').last;
        await _sb.from('Payment').delete().eq('invoiceId', invoiceId);
        await _sb.from('InvoiceItem').delete().eq('invoiceId', invoiceId);
        await _sb.from('Invoice').delete().eq('id', invoiceId);
        return {'success': true, 'deleted': true};
      }
      if (path.startsWith('/api/users/')) {
        final userId = path.split('/').last;
        try {
          await _sb.from('SiteAccess').delete().eq('userId', userId);
          await _sb.from('User').delete().eq('id', userId);
          return {'success': true, 'deleted': true};
        } on PostgrestException {
          await _sb
              .from('User')
              .update({'status': 'INACTIVE', 'updatedAt': DateTime.now().toIso8601String()})
              .eq('id', userId);
          return {'success': true, 'deactivated': true};
        }
      }

      if (path.startsWith('/api/workers/')) {
        final workerId = path.split('/').last;
        // Remove attendance/deployments first, then try deleting worker;
        // if financial slips/certificates exist, archive as TERMINATED cleanly.
        try {
          await _sb.from('WorkerAdvance').delete().eq('workerId', workerId);
          await _sb.from('Attendance').delete().eq('workerId', workerId);
          await _sb.from('LaborDeployment').delete().eq('workerId', workerId);
          await _sb.from('Worker').delete().eq('id', workerId);
          return {'success': true, 'deleted': true};
        } on PostgrestException {
          await _sb
              .from('Worker')
              .update({'status': 'TERMINATED', 'updatedAt': DateTime.now().toIso8601String()})
              .eq('id', workerId);
          return {'success': true, 'archived': true};
        }
      }
      throw ApiException('Unsupported DELETE route: $path');
    } on PostgrestException catch (e) {
      throw ApiException(e.message);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(e.toString());
    }
  }
}

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}
