import 'dart:math';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_config.dart';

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
  return ApiClient();
});

/// Standalone Supabase-backed API Client.
/// Works anywhere over HTTPS without requiring `npm run dev` on a PC,
/// while reading/writing the exact same PostgreSQL tables as the Web ERP.
class ApiClient {
  SupabaseClient get _sb => Supabase.instance.client;

  static String _newId() {
    final r = Random.secure();
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final randPart = List.generate(16, (_) => chars[r.nextInt(chars.length)]).join();
    return 'mob_${DateTime.now().millisecondsSinceEpoch}_$randPart';
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    try {
      if (path == '/api/users/profile') {
        final email = (query?['email'] ?? '').toString().trim().toLowerCase();
        if (email.isEmpty) throw ApiException('Email is required');
        final res = await _sb
            .from('User')
            .select('*, siteAccess:SiteAccess(*, contract:Contract(*), site:Site(*))')
            .ilike('email', email)
            .maybeSingle();
        if (res == null) throw ApiException('User profile not found in ERP', 404);
        return res;
      }

      if (path == '/api/dashboard') {
        final now = DateTime.now();
        final dayStart = DateTime(now.year, now.month, now.day).toIso8601String();
        final dayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59).toIso8601String();
        final monthStart = DateTime(now.year, now.month, 1).toIso8601String();

        final results = await Future.wait([
          _sb.from('Worker').select('id').eq('status', 'ACTIVE'),
          _sb.from('Attendance').select('id, status').gte('date', dayStart).lte('date', dayEnd),
          _sb.from('Site').select('id, name, location').limit(5),
          _sb.from('Invoice').select('id, invoiceNumber, grandTotal, paymentStatus, invoiceDate, status, customer:Customer(name)').order('invoiceDate', ascending: false),
        ]);

        final workers = results[0] as List;
        final todayAtt = results[1] as List;
        final sites = results[2] as List;
        final invoices = results[3] as List;

        final presentCount = todayAtt
            .where((a) => a['status'] == 'PRESENT' || a['status'] == 'HALF_DAY')
            .length;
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

        return {
          'presentWorkersCount': presentCount,
          'totalWorkersCount': workers.length,
          'activeSitesCount': sites.length,
          'monthlySales': monthlySales,
          'pendingCount': pendingCount,
          'sitesList': sites,
          'recentInvoices': invoices.take(4).toList(),
        };
      }

      if (path == '/api/contracts') {
        return await _sb.from('Contract').select('*').order('createdAt', ascending: false);
      }

      if (path == '/api/sites') {
        return await _sb.from('Site').select('*, contract:Contract(*)').order('name');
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
        var req = _sb.from('Worker').select('*');
        if (query?['status'] != null && query!['status'].toString().isNotEmpty) {
          req = req.eq('status', query['status'].toString());
        }
        return await req.order('createdAt', ascending: false);
      }

      if (path == '/api/attendance') {
        final dateStr = (query?['date'] ?? DateFormat('yyyy-MM-dd').format(DateTime.now())).toString();
        final d = DateTime.parse(dateStr);
        final dayStart = DateTime(d.year, d.month, d.day).toIso8601String();
        final dayEnd = DateTime(d.year, d.month, d.day, 23, 59, 59).toIso8601String();

        var req = _sb.from('Attendance').select('*').gte('date', dayStart).lte('date', dayEnd);
        if (query?['siteId'] != null && query!['siteId'].toString().isNotEmpty) {
          req = req.eq('siteId', query['siteId'].toString());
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
        var req = _sb.from('MaterialIssue').select('*, site:Site(*), product:Product(*)');
        if (query?['status'] != null && query!['status'].toString().isNotEmpty) {
          req = req.eq('approvalStatus', query['status'].toString());
        }
        return await req.order('createdAt', ascending: false);
      }

      if (path == '/api/measurement-sheets') {
        return await _sb
            .from('MeasurementSheet')
            .select('*, site:Site(*)')
            .order('createdAt', ascending: false);
      }

      if (path == '/api/expenses') {
        return await _sb.from('Expense').select('*').order('date', ascending: false);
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
        final phone = body['phone']?.toString().trim();
        final role = body['role']?.toString() == 'ADMIN' ? 'ADMIN' : 'SITE_MANAGER';
        final createdById = body['createdById']?.toString();

        if (email.isEmpty || !email.contains('@')) {
          throw ApiException('Valid email is required');
        }
        if (name.isEmpty) {
          throw ApiException('Name is required');
        }
        if (password.length < 6) {
          throw ApiException('Password must be at least 6 characters');
        }

        final existing = await _sb.from('User').select('id').ilike('email', email).maybeSingle();
        if (existing != null) {
          throw ApiException('User already exists with this email');
        }

        String userId = _newId();
        bool confirmationRequired = false;
        try {
          final dio = Dio(BaseOptions(
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 15),
          ));
          final res = await dio.post(
            '${AppConfig.supabaseUrl}/auth/v1/signup',
            options: Options(headers: {
              'apikey': AppConfig.supabaseAnonKey,
              'Content-Type': 'application/json',
            }),
            data: {
              'email': email,
              'password': password,
              'data': {
                'name': name,
                if (phone != null && phone.isNotEmpty) 'phone': phone,
              },
            },
          );
          final resMap = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{};
          final sbUser = resMap['user'] is Map ? Map<String, dynamic>.from(resMap['user'] as Map) : resMap;
          if (sbUser['id'] != null) {
            userId = sbUser['id'].toString();
          }
          confirmationRequired = resMap['session'] == null && sbUser['email_confirmed_at'] == null;
        } on DioException catch (e) {
          final errData = e.response?.data;
          final msg = errData is Map
              ? (errData['msg'] ?? errData['message'] ?? errData['error_description'] ?? e.message).toString()
              : (e.message ?? 'Auth signup failed');
          // If already registered in Supabase Auth, still allow linking ERP profile; otherwise fail cleanly
          if (!msg.toLowerCase().contains('already registered')) {
            throw ApiException(msg);
          }
        }

        final inserted = await _sb.from('User').insert({
          'id': userId,
          'email': email,
          'name': name,
          if (phone != null && phone.isNotEmpty) 'phone': phone,
          'role': role,
          'status': 'ACTIVE',
          if (createdById != null && createdById.isNotEmpty) 'createdById': createdById,
          'createdAt': nowIso,
          'updatedAt': nowIso,
        }).select().single();

        return {
          ...Map<String, dynamic>.from(inserted),
          'confirmationRequired': confirmationRequired,
        };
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

      if (path == '/api/attendance') {
        final workerId = body['workerId'].toString();
        final dateStr = body['date'].toString();
        if (body['siteId'] != null && body['siteId'].toString().trim().isEmpty) {
          body.remove('siteId');
        }
        final d = DateTime.parse(dateStr);
        final dayStart = DateTime(d.year, d.month, d.day).toIso8601String();
        final dayEnd = DateTime(d.year, d.month, d.day, 23, 59, 59).toIso8601String();

        final existingList = await _sb
            .from('Attendance')
            .select('id')
            .eq('workerId', workerId)
            .gte('date', dayStart)
            .lte('date', dayEnd)
            .order('createdAt', ascending: false) as List;

        if (existingList.isNotEmpty) {
          final primaryId = existingList.first['id'].toString();
          // Clean up any duplicate rows for the same worker & day
          if (existingList.length > 1) {
            for (final dup in existingList.skip(1)) {
              await _sb.from('Attendance').delete().eq('id', dup['id'].toString());
            }
          }
          await _sb.from('Attendance').update({
            'status': body['status'],
            'overtimeHours': body['overtimeHours'] ?? 0,
            if (body['siteId'] != null) 'siteId': body['siteId'],
            if (body['notes'] != null) 'notes': body['notes'],
          }).eq('id', primaryId);
          return {'id': primaryId, 'status': body['status'], 'overtimeHours': body['overtimeHours'] ?? 0};
        } else {
          body['id'] = _newId();
          body['date'] = '${dateStr.substring(0, 10)}T09:00:00.000Z';
          body['createdAt'] = nowIso;
          await _sb.from('Attendance').insert(body);
          return {'id': body['id'], 'status': body['status'], 'overtimeHours': body['overtimeHours'] ?? 0};
        }
      }

      if (path == '/api/attendance/bulk') {
        final dateStr = body['date'].toString();
        final d = DateTime.parse(dateStr);
        final dayStart = DateTime(d.year, d.month, d.day).toIso8601String();
        final dayEnd = DateTime(d.year, d.month, d.day, 23, 59, 59).toIso8601String();

        final activeWorkers = await _sb.from('Worker').select('id').eq('status', 'ACTIVE') as List;
        final existingRows = await _sb
            .from('Attendance')
            .select('id, workerId')
            .gte('date', dayStart)
            .lte('date', dayEnd) as List;
        final existingByWorker = {for (final r in existingRows) r['workerId'].toString(): r['id'].toString()};

        for (final w in activeWorkers) {
          final wId = w['id'].toString();
          if (existingByWorker.containsKey(wId)) {
            await _sb.from('Attendance').update({
              'status': 'PRESENT',
              'overtimeHours': 0,
              'notes': 'Bulk marked present',
            }).eq('id', existingByWorker[wId]!);
          } else {
            await _sb.from('Attendance').insert({
              'id': _newId(),
              'workerId': wId,
              'date': '${dateStr.substring(0, 10)}T09:00:00.000Z',
              'status': 'PRESENT',
              'overtimeHours': 0,
              'notes': 'Bulk marked present',
              'createdAt': nowIso,
            });
          }
        }
        return {'success': true, 'count': activeWorkers.length};
      }

      if (path == '/api/salary-slips') {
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
        body['id'] = _newId();
        body['slipNumber'] = '$prefix${seq.toString().padLeft(4, '0')}';
        body['generatedAt'] = nowIso;
        return await _sb.from('SalarySlip').insert(body).select().single();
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

      if (path == '/api/expenses') {
        body['id'] = _newId();
        body['createdAt'] = nowIso;
        if (body['date'] != null && !body['date'].toString().contains('T')) {
          body['date'] = '${body['date']}T00:00:00.000Z';
        }
        return await _sb.from('Expense').insert(body).select().single();
      }

      if (path == '/api/customers') {
        body['id'] ??= _newId();
        body['status'] ??= 'ACTIVE';
        body['createdAt'] ??= nowIso;
        body['updatedAt'] = nowIso;
        return await _sb.from('Customer').insert(body).select().single();
      }

      if (path == '/api/users') {
        return await _sb
            .from('User')
            .select('*, siteAccess:SiteAccess(*, contract:Contract(*), site:Site(*))')
            .order('createdAt', ascending: false);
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
        final id = path.split('/').last;
        body['updatedAt'] = nowIso;
        if (body['joiningDate'] != null && !body['joiningDate'].toString().contains('T')) {
          body['joiningDate'] = '${body['joiningDate']}T00:00:00.000Z';
        }
        return await _sb.from('Worker').update(body).eq('id', id).select().single();
      }

      if (path.startsWith('/api/users/')) {
        final id = path.split('/').last;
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
        await req;
        return {'success': true};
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
