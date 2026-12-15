import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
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
  List<dynamic> _advances = [];
  List<dynamic> _issues = [];
  List<dynamic> _expenses = [];
  List<dynamic> _progressLogs = [];
  List<dynamic> _measurements = [];
  List<dynamic> _sites = [];
  List<dynamic> _workers = [];
  List<dynamic> _products = [];
  String _selectedSiteId = '';
  bool _loading = true;
  RealtimeSyncHandle? _syncHandle;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    _tabCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    _loadAll();
    _syncHandle = subscribeToTables(
      ['MaterialIssue', 'MeasurementSheet', 'Expense', 'WorkerAdvance', 'SiteProgressLog'],
      () {
        if (mounted) _loadAll(silent: true);
      },
    );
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
        api.get('/api/advances').catchError((_) => []),
        api.get('/api/material-issues').catchError((_) => []),
        api.get('/api/expenses').catchError((_) => []),
        api.get('/api/site-progress').catchError((_) => []),
        api.get('/api/measurement-sheets').catchError((_) => []),
        api.get('/api/sites').catchError((_) => []),
        api.get('/api/workers', query: {'status': 'ACTIVE'}).catchError((_) => []),
        api.get('/api/products').catchError((_) => []),
      ]);
      if (!mounted) return;
      final sites = results[5] is List ? results[5] as List : <dynamic>[];
      setState(() {
        _advances = results[0] is List ? results[0] as List : [];
        _issues = results[1] is List ? results[1] as List : [];
        _expenses = results[2] is List ? results[2] as List : [];
        _progressLogs = results[3] is List ? results[3] as List : [];
        _measurements = results[4] is List ? results[4] as List : [];
        _sites = sites;
        _workers = results[6] is List ? results[6] as List : [];
        _products = results[7] is List ? results[7] as List : [];
        if (_selectedSiteId.isEmpty && _sites.length == 1) {
          _selectedSiteId = _sites.first['id'].toString();
        }
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<dynamic> _filterBySite(List<dynamic> list) {
    if (_selectedSiteId.isEmpty) return list;
    return list.where((e) => e['siteId']?.toString() == _selectedSiteId).toList();
  }

  Future<Uint8List?> _pickPhoto(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1280,
        imageQuality: 72,
      );
      if (file == null) return null;
      return await file.readAsBytes();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
      return null;
    }
  }

  Widget _buildPhotoImage(String url) {
    if (url.startsWith('data:image')) {
      final idx = url.indexOf(',');
      if (idx != -1) {
        try {
          final bytes = base64Decode(url.substring(idx + 1));
          return Image.memory(bytes, fit: BoxFit.cover);
        } catch (_) {}
      }
    }
    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
    );
  }

  void _showPhotoDialog(String url, String title) {
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              title: Text(title, style: const TextStyle(fontSize: 15)),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(),
                ),
              ],
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: _buildPhotoImage(url),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 1. GIVE KHARCHI / ADVANCE SHEET ──────────────────────────────────────
  void _showNewAdvanceSheet(AppStrings s) {
    final scopedWorkers = _selectedSiteId.isEmpty
        ? _workers
        : _workers.where((w) => w['siteId']?.toString() == _selectedSiteId).toList();
    if (scopedWorkers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.noActiveWorkers)));
      return;
    }

    String workerId = scopedWorkers.first['id'].toString();
    final amtCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String mode = 'CASH';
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
                Text(s.giveAdvance, style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: workerId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('Select Worker *', 'वर्कर चुनें *')),
                  items: scopedWorkers
                      .map((w) => DropdownMenuItem(
                            value: w['id'].toString(),
                            child: Text('${w['name']} (${w['designation'] ?? ''})', overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setSheet(() => workerId = v);
                  },
                ),
                const SizedBox(height: 12),
                Text(s.t('Quick Amount', 'तुरंत चुनें'), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [500, 1000, 2000, 5000].map((val) {
                    final selected = amtCtrl.text.trim() == '$val';
                    return ChoiceChip(
                      label: Text('₹$val', style: const TextStyle(fontWeight: FontWeight.w700)),
                      selected: selected,
                      onSelected: (_) => setSheet(() => amtCtrl.text = '$val'),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amtCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setSheet(() {}),
                  decoration: InputDecoration(labelText: s.t('Amount (₹) *', 'राशि (₹) *')),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'CASH', label: Text(s.t('Cash', 'नकद'))),
                    ButtonSegment(value: 'UPI', label: const Text('UPI')),
                    ButtonSegment(value: 'BANK_TRANSFER', label: Text(s.t('Bank', 'बैंक'))),
                  ],
                  selected: {mode},
                  onSelectionChanged: (sel) {
                    if (sel.isNotEmpty) setSheet(() => mode = sel.first);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  decoration: InputDecoration(labelText: s.t('Notes (Optional)', 'नोट / कारण (वैकल्पिक)')),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                          if (amt <= 0) return;
                          setSheet(() => saving = true);
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            final workerObj = scopedWorkers.firstWhere((w) => w['id'].toString() == workerId);
                            await ref.read(apiClientProvider).post('/api/advances', data: {
                              'workerId': workerId,
                              if ((workerObj['siteId'] ?? _selectedSiteId).toString().isNotEmpty)
                                'siteId': (workerObj['siteId'] ?? _selectedSiteId).toString(),
                              'amount': amt,
                              'mode': mode,
                              'notes': notesCtrl.text.trim(),
                              'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
                            });
                            FocusManager.instance.primaryFocus?.unfocus();
                            if (ctx.mounted) Navigator.of(ctx, rootNavigator: true).pop();
                            _loadAll(silent: true);
                            messenger.showSnackBar(
                              SnackBar(content: Text(s.t('Advance recorded!', 'खर्ची सेव हो गई!'))),
                            );
                          } catch (e) {
                            setSheet(() => saving = false);
                            messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                          }
                        },
                  child: saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(s.saveAdvance),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── 2. MATERIAL REQUEST SHEET ────────────────────────────────────────────
  void _showNewMaterialSheet(AppStrings s) {
    if (_sites.isEmpty || _products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.t('Sites and products required', 'साइट और सामान सूची ज़रूरी है'))),
      );
      return;
    }
    String siteId = _selectedSiteId.isNotEmpty ? _selectedSiteId : _sites.first['id'].toString();
    String prodId = _products.first['id'].toString();
    int qty = 5;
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
                Text(s.requestMaterial, style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: siteId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('Site *', 'साइट *')),
                  items: _sites.map((st) => DropdownMenuItem(value: st['id'].toString(), child: Text(st['name']?.toString() ?? 'Site', overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: _sites.length <= 1 ? null : (v) => setSheet(() => siteId = v ?? siteId),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: prodId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('Material / Tool *', 'सामान / टूल चुनें *')),
                  items: _products.map((p) => DropdownMenuItem(value: p['id'].toString(), child: Text('${p['name']} (${p['unit'] ?? ''})', overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: (v) => setSheet(() => prodId = v ?? prodId),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(s.t('Quantity:', 'मात्रा:'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    IconButton.outlined(
                      onPressed: qty > 1 ? () => setSheet(() => qty--) : null,
                      icon: const Icon(Icons.remove),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text('$qty', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    ),
                    IconButton.outlined(
                      onPressed: () => setSheet(() => qty++),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  decoration: InputDecoration(labelText: s.t('Purpose / Notes', 'क्यों चाहिए (नोट)')),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          setSheet(() => saving = true);
                          final user = ref.read(authProvider).user;
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            await ref.read(apiClientProvider).post('/api/material-issues', data: {
                              'siteId': siteId,
                              'productId': prodId,
                              'qty': qty,
                              'reason': reasonCtrl.text.trim(),
                              'createdByUserId': user?.id,
                              'createdByName': user?.name ?? 'Mobile User',
                            });
                            if (ctx.mounted) Navigator.of(ctx, rootNavigator: true).pop();
                            _loadAll(silent: true);
                          } catch (e) {
                            setSheet(() => saving = false);
                            messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                          }
                        },
                  child: Text(s.submitMaterialReq),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── 3. SITE EXPENSE SHEET WITH BILL PHOTO ────────────────────────────────
  void _showNewExpenseSheet(AppStrings s) {
    if (_sites.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.selectSitePrompt)));
      return;
    }
    String siteId = _selectedSiteId.isNotEmpty ? _selectedSiteId : _sites.first['id'].toString();
    final categories = [
      s.t('Diesel / Fuel', 'डीज़ल/पेट्रोल'),
      s.t('Food / Tea', 'खाना/चाय'),
      s.t('Hardware', 'हार्डवेयर'),
      s.t('Transport', 'ट्रांसपोर्ट'),
      s.t('Other', 'अन्य'),
    ];
    String selectedCategory = categories.first;
    final amtCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    Uint8List? billPhotoBytes;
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
                Text(s.logExpense, style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: siteId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('Site *', 'साइट *')),
                  items: _sites.map((st) => DropdownMenuItem(value: st['id'].toString(), child: Text(st['name']?.toString() ?? 'Site', overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: _sites.length <= 1 ? null : (v) => setSheet(() => siteId = v ?? siteId),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: categories.map((cat) {
                    return ChoiceChip(
                      label: Text(cat),
                      selected: selectedCategory == cat,
                      onSelected: (_) => setSheet(() => selectedCategory = cat),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amtCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: s.t('Amount (₹) *', 'राशि (₹) *')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  decoration: InputDecoration(labelText: s.t('Notes / Bill Details', 'खर्चे का विवरण')),
                ),
                const SizedBox(height: 12),
                Text(s.addBillPhoto, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final bytes = await _pickPhoto(ImageSource.camera);
                          if (bytes != null) setSheet(() => billPhotoBytes = bytes);
                        },
                        icon: const Icon(Icons.camera_alt_outlined, size: 18),
                        label: Text(s.cameraLabel),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final bytes = await _pickPhoto(ImageSource.gallery);
                          if (bytes != null) setSheet(() => billPhotoBytes = bytes);
                        },
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: Text(s.galleryLabel),
                      ),
                    ),
                  ],
                ),
                if (billPhotoBytes != null) ...[
                  const SizedBox(height: 10),
                  Stack(
                    alignment: Alignment.topRight,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(billPhotoBytes!, height: 110, width: double.infinity, fit: BoxFit.cover),
                      ),
                      IconButton.filled(
                        iconSize: 16,
                        onPressed: () => setSheet(() => billPhotoBytes = null),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                          if (amt <= 0) return;
                          setSheet(() => saving = true);
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            final api = ref.read(apiClientProvider);
                            String? receiptUrl;
                            if (billPhotoBytes != null) {
                              receiptUrl = await api.uploadSitePhoto(billPhotoBytes!, 'expenses', 'bill.jpg');
                            }
                            await api.post('/api/expenses', data: {
                              'siteId': siteId,
                              'category': selectedCategory,
                              'amount': amt,
                              'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
                              'notes': notesCtrl.text.trim(),
                              if (receiptUrl != null) 'receiptUrl': receiptUrl,
                            });
                            if (ctx.mounted) Navigator.of(ctx, rootNavigator: true).pop();
                            _loadAll(silent: true);
                          } catch (e) {
                            setSheet(() => saving = false);
                            messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                          }
                        },
                  child: saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(s.saveExpense),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── 4A. DAILY PROGRESS PHOTO (DPR) SHEET ─────────────────────────────────
  void _showNewProgressSheet(AppStrings s) {
    if (_sites.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.selectSitePrompt)));
      return;
    }
    String siteId = _selectedSiteId.isNotEmpty ? _selectedSiteId : _sites.first['id'].toString();
    final summaryCtrl = TextEditingController();
    final workersCntCtrl = TextEditingController();
    Uint8List? workPhotoBytes;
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
                Text(s.addProgressPhoto, style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: siteId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: s.t('Site *', 'साइट *')),
                  items: _sites.map((st) => DropdownMenuItem(value: st['id'].toString(), child: Text(st['name']?.toString() ?? 'Site', overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: _sites.length <= 1 ? null : (v) => setSheet(() => siteId = v ?? siteId),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: summaryCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(labelText: s.t("Today's Work Summary *", 'आज क्या काम हुआ *')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: workersCntCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: s.t('Workers Count on Site', 'साइट पर वर्कर संख्या')),
                ),
                const SizedBox(height: 12),
                Text(s.addSitePhoto, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final bytes = await _pickPhoto(ImageSource.camera);
                          if (bytes != null) setSheet(() => workPhotoBytes = bytes);
                        },
                        icon: const Icon(Icons.camera_alt_outlined, size: 18),
                        label: Text(s.cameraLabel),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final bytes = await _pickPhoto(ImageSource.gallery);
                          if (bytes != null) setSheet(() => workPhotoBytes = bytes);
                        },
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: Text(s.galleryLabel),
                      ),
                    ),
                  ],
                ),
                if (workPhotoBytes != null) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(workPhotoBytes!, height: 120, width: double.infinity, fit: BoxFit.cover),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (summaryCtrl.text.trim().isEmpty) return;
                          setSheet(() => saving = true);
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            final api = ref.read(apiClientProvider);
                            String? photoUrl;
                            if (workPhotoBytes != null) {
                              photoUrl = await api.uploadSitePhoto(workPhotoBytes!, 'progress', 'dpr.jpg');
                            }
                            await api.post('/api/site-progress', data: {
                              'siteId': siteId,
                              'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
                              'workSummary': summaryCtrl.text.trim(),
                              if (workersCntCtrl.text.trim().isNotEmpty) 'workersCount': int.tryParse(workersCntCtrl.text.trim()),
                              if (photoUrl != null) 'photoUrl': photoUrl,
                            });
                            if (ctx.mounted) Navigator.of(ctx, rootNavigator: true).pop();
                            _loadAll(silent: true);
                          } catch (e) {
                            setSheet(() => saving = false);
                            messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                          }
                        },
                  child: saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(s.saveProgress),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── 4B. BOQ MEASUREMENT SHEET ────────────────────────────────────────────
  void _showNewBoqSheet(AppStrings s) {
    if (_sites.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.selectSitePrompt)));
      return;
    }
    String siteId = _selectedSiteId.isNotEmpty ? _selectedSiteId : _sites.first['id'].toString();
    final itemCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    final rateCtrl = TextEditingController();
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.addMeasurement, style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: siteId,
                isExpanded: true,
                decoration: InputDecoration(labelText: s.t('Site *', 'साइट *')),
                items: _sites.map((st) => DropdownMenuItem(value: st['id'].toString(), child: Text(st['name']?.toString() ?? 'Site', overflow: TextOverflow.ellipsis))).toList(),
                onChanged: _sites.length <= 1 ? null : (v) => setSheet(() => siteId = v ?? siteId),
              ),
              const SizedBox(height: 10),
              TextField(controller: itemCtrl, decoration: InputDecoration(labelText: s.t('Work / BOQ Item *', 'काम का नाम (BOQ) *'))),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: s.t('Qty *', 'मात्रा *')))),
                  const SizedBox(width: 10),
                  Expanded(child: TextField(controller: rateCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: s.t('Rate (₹)', 'दर (₹)')))),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0;
                        final rate = double.tryParse(rateCtrl.text.trim()) ?? 0;
                        if (itemCtrl.text.trim().isEmpty || qty <= 0) return;
                        setSheet(() => saving = true);
                        try {
                          await ref.read(apiClientProvider).post('/api/measurement-sheets', data: {
                            'siteId': siteId,
                            'boqItem': itemCtrl.text.trim(),
                            'qty': qty,
                            'rate': rate,
                            'amount': qty * rate,
                          });
                          if (ctx.mounted) Navigator.of(ctx, rootNavigator: true).pop();
                          _loadAll(silent: true);
                        } catch (e) {
                          setSheet(() => saving = false);
                          if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
                        }
                      },
                child: Text(s.save),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleIssueDecision(String id, String status, AppStrings s) async {
    HapticFeedback.mediumImpact();
    try {
      await ref.read(apiClientProvider).patch('/api/material-issues', data: {'id': id, 'approvalStatus': status});
      _loadAll(silent: true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  void _onFabPressed(AppStrings s) {
    if (_tabCtrl.index == 0) {
      _showNewAdvanceSheet(s);
    } else if (_tabCtrl.index == 1) {
      _showNewMaterialSheet(s);
    } else if (_tabCtrl.index == 2) {
      _showNewExpenseSheet(s);
    } else {
      showModalBottomSheet(
        context: context,
        useRootNavigator: true,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.add_a_photo_outlined, color: AppColors.primaryDark),
                title: Text(s.addProgressPhoto, style: const TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.of(ctx, rootNavigator: true).pop();
                  _showNewProgressSheet(s);
                },
              ),
              ListTile(
                leading: const Icon(Icons.straighten_outlined, color: AppColors.amber),
                title: Text(s.addMeasurement, style: const TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.of(ctx, rootNavigator: true).pop();
                  _showNewBoqSheet(s);
                },
              ),
            ],
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(ref.watch(localeProvider));
    final isAdmin = ref.watch(authProvider).user?.isAdmin ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    final advances = _filterBySite(_advances);
    final issues = _filterBySite(_issues);
    final expenses = _filterBySite(_expenses);
    final progressLogs = _filterBySite(_progressLogs);
    final measurements = _filterBySite(_measurements);

    double totalAdvanceAmt = 0;
    for (final a in advances) {
      totalAdvanceAmt += (num.tryParse(a['amount']?.toString() ?? '0') ?? 0).toDouble();
    }

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _onFabPressed(s),
        icon: const Icon(Icons.add),
        label: Text(
          _tabCtrl.index == 0
              ? s.tabAdvances
              : (_tabCtrl.index == 1 ? s.tabMaterials : (_tabCtrl.index == 2 ? s.tabExpenses : s.t('Add', 'जोड़ें'))),
        ),
      ),
      body: Column(
        children: [
          if (_sites.length > 1)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                children: [
                  ChoiceChip(
                    label: Text(s.allSites, style: const TextStyle(fontSize: 12)),
                    selected: _selectedSiteId.isEmpty,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _selectedSiteId = ''),
                  ),
                  const SizedBox(width: 8),
                  ..._sites.map((st) {
                    final sid = st['id'].toString();
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(st['name']?.toString() ?? 'Site', style: const TextStyle(fontSize: 12)),
                        selected: _selectedSiteId == sid,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _selectedSiteId = sid),
                      ),
                    );
                  }),
                ],
              ),
            ),
          TabBar(
            controller: _tabCtrl,
            isScrollable: false,
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            tabs: [
              Tab(icon: const Icon(Icons.payments_outlined, size: 18), text: s.tabAdvances),
              Tab(icon: const Icon(Icons.inventory_2_outlined, size: 18), text: s.tabMaterials),
              Tab(icon: const Icon(Icons.receipt_outlined, size: 18), text: s.tabExpenses),
              Tab(icon: const Icon(Icons.add_a_photo_outlined, size: 18), text: s.tabProgress),
            ],
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabCtrl,
                    children: [
                      // 1. Kharchi / Advances
                      RefreshIndicator(
                        onRefresh: () => _loadAll(),
                        child: advances.isEmpty
                            ? ListView(
                                children: [
                                  const SizedBox(height: 60),
                                  EmptyStateView(
                                    icon: Icons.payments_outlined,
                                    title: s.t('No advances recorded', 'अभी कोई खर्ची दर्ज नहीं हुई'),
                                    subtitle: s.t('Tap + to give cash/UPI Kharchi to a worker.', 'वर्कर को खर्ची / एडवांस देने के लिए + दबाएँ।'),
                                  ),
                                ],
                              )
                            : ListView(
                                padding: const EdgeInsets.fromLTRB(16, 14, 16, 88),
                                children: [
                                  Card(
                                    color: AppColors.primaryDark.withValues(alpha: isDark ? 0.16 : 0.06),
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(s.t('Total Kharchi Recorded', 'कुल दर्ज खर्ची'), style: const TextStyle(fontWeight: FontWeight.w700)),
                                          Text(Formatters.inr(totalAdvanceAmt), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.primaryDark)),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  ...advances.map((a) {
                                    final wName = a['worker']?['name']?.toString() ?? 'Worker';
                                    final siteName = a['site']?['name']?.toString() ?? '';
                                    final dt = a['date'] != null ? DateFormat('dd MMM').format(DateTime.parse(a['date'].toString())) : '';
                                    final settled = a['settledInSlipId'] != null;
                                    return Card(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      child: ListTile(
                                        leading: CircleAvatar(
                                          backgroundColor: AppColors.amber.withValues(alpha: 0.14),
                                          child: const Icon(Icons.currency_rupee, color: AppColors.amber, size: 19),
                                        ),
                                        title: Text(wName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                                        subtitle: Text(
                                          '$dt • ${a['mode'] ?? 'CASH'}${siteName.isNotEmpty ? ' • $siteName' : ''}${a['notes'] != null ? '\n${a['notes']}' : ''}',
                                          style: TextStyle(fontSize: 12, color: muted),
                                        ),
                                        trailing: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              Formatters.inr(num.tryParse(a['amount']?.toString() ?? '0') ?? 0),
                                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                            ),
                                            if (settled)
                                              Text(s.t('Settled', 'हिसाब पूरा'), style: const TextStyle(fontSize: 10.5, color: AppColors.success, fontWeight: FontWeight.w700)),
                                          ],
                                        ),
                                      ),
                                    );
                                  }),
                                ],
                              ),
                      ),

                      // 2. Materials
                      issues.isEmpty
                          ? EmptyStateView(
                              icon: Icons.inventory_2_outlined,
                              title: s.t('No material requests', 'सामान की कोई माँग नहीं है'),
                              subtitle: s.t('Tap + to request materials for a site.', 'साइट पर सामान मँगवाने के लिए + दबाएँ।'),
                            )
                          : RefreshIndicator(
                              onRefresh: () => _loadAll(),
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                                itemCount: issues.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 10),
                                itemBuilder: (ctx, i) {
                                  final item = issues[i];
                                  final status = item['approvalStatus']?.toString() ?? 'PENDING';
                                  final color = status == 'APPROVED'
                                      ? AppColors.success
                                      : (status == 'REJECTED' ? AppColors.danger : AppColors.amber);
                                  final badgeLabel = status == 'APPROVED'
                                      ? s.statusApproved
                                      : (status == 'REJECTED' ? s.statusRejected : s.statusPending);
                                  return Card(
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  '${item['product']?['name'] ?? 'Material'} • ${item['qty'] ?? 0}',
                                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                                                ),
                                              ),
                                              StatusBadge(label: badgeLabel, color: color),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${item['site']?['name'] ?? 'Site'}${(item['reason'] ?? '').toString().isNotEmpty ? ' • ${item['reason']}' : ''}',
                                            style: TextStyle(fontSize: 12.5, color: muted),
                                          ),
                                          if (isAdmin && status == 'PENDING') ...[
                                            const SizedBox(height: 10),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: OutlinedButton(
                                                    onPressed: () => _handleIssueDecision(item['id'].toString(), 'REJECTED', s),
                                                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                                                    child: Text(s.reject),
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: FilledButton(
                                                    onPressed: () => _handleIssueDecision(item['id'].toString(), 'APPROVED', s),
                                                    child: Text(s.approve),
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

                      // 3. Expenses
                      expenses.isEmpty
                          ? EmptyStateView(
                              icon: Icons.account_balance_wallet_outlined,
                              title: s.t('No expenses logged', 'कोई साइट खर्चा दर्ज नहीं है'),
                              subtitle: s.t('Tap + to record diesel, food, or bill photo.', 'डीज़ल, चाय या बिल फोटो के साथ खर्चा लिखने के लिए + दबाएँ।'),
                            )
                          : RefreshIndicator(
                              onRefresh: () => _loadAll(),
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                                itemCount: expenses.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 10),
                                itemBuilder: (ctx, i) {
                                  final e = expenses[i];
                                  final receiptUrl = (e['receiptUrl'] ?? '').toString().trim();
                                  final dt = e['date'] != null ? DateFormat('dd MMM').format(DateTime.parse(e['date'].toString())) : '';
                                  return Card(
                                    child: ListTile(
                                      leading: receiptUrl.isNotEmpty
                                          ? InkWell(
                                              onTap: () => _showPhotoDialog(receiptUrl, e['category']?.toString() ?? 'Bill'),
                                              child: ClipRRect(
                                                borderRadius: BorderRadius.circular(8),
                                                child: SizedBox(width: 44, height: 44, child: _buildPhotoImage(receiptUrl)),
                                              ),
                                            )
                                          : CircleAvatar(
                                              backgroundColor: AppColors.danger.withValues(alpha: 0.12),
                                              child: const Icon(Icons.receipt_long_outlined, color: AppColors.danger, size: 19),
                                            ),
                                      title: Text(e['category']?.toString() ?? 'Expense', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                                      subtitle: Text(
                                        '$dt${e['site']?['name'] != null ? ' • ${e['site']['name']}' : ''}${(e['notes'] ?? '').toString().isNotEmpty ? '\n${e['notes']}' : ''}',
                                        style: TextStyle(fontSize: 12, color: muted),
                                      ),
                                      trailing: Text(
                                        Formatters.inr(num.tryParse(e['amount']?.toString() ?? '0') ?? 0),
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),

                      // 4. Daily Work Photos (DPR) & BOQ Measurements
                      RefreshIndicator(
                        onRefresh: () => _loadAll(),
                        child: (progressLogs.isEmpty && measurements.isEmpty)
                            ? ListView(
                                children: [
                                  const SizedBox(height: 60),
                                  EmptyStateView(
                                    icon: Icons.add_a_photo_outlined,
                                    title: s.t('No work photos or BOQ logs', 'आज के काम की कोई फोटो या नाप नहीं है'),
                                    subtitle: s.t('Tap + to upload daily site photo or BOQ measurement.', 'काम की फोटो या नाप (BOQ) डालने के लिए + दबाएँ।'),
                                  ),
                                ],
                              )
                            : ListView(
                                padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                                children: [
                                  if (progressLogs.isNotEmpty) ...[
                                    Text(s.addProgressPhoto, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 8),
                                    ...progressLogs.map((p) {
                                      final photoUrl = (p['photoUrl'] ?? '').toString().trim();
                                      final dt = p['date'] != null ? DateFormat('dd MMM yyyy').format(DateTime.parse(p['date'].toString())) : '';
                                      return Card(
                                        margin: const EdgeInsets.only(bottom: 10),
                                        clipBehavior: Clip.antiAlias,
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            if (photoUrl.isNotEmpty)
                                              InkWell(
                                                onTap: () => _showPhotoDialog(photoUrl, p['site']?['name']?.toString() ?? 'Site Photo'),
                                                child: SizedBox(
                                                  height: 150,
                                                  width: double.infinity,
                                                  child: _buildPhotoImage(photoUrl),
                                                ),
                                              ),
                                            Padding(
                                              padding: const EdgeInsets.all(14),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                    children: [
                                                      Text(p['site']?['name']?.toString() ?? 'Site', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.primaryDark)),
                                                      Text(dt, style: TextStyle(fontSize: 12, color: muted)),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(p['workSummary']?.toString() ?? '', style: const TextStyle(fontSize: 14)),
                                                  if (p['workersCount'] != null || p['createdByName'] != null) ...[
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      '${p['workersCount'] != null ? '${p['workersCount']} ${s.t('workers', 'वर्कर')} • ' : ''}${p['createdByName'] ?? ''}',
                                                      style: TextStyle(fontSize: 11.5, color: muted),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }),
                                    const SizedBox(height: 12),
                                  ],
                                  if (measurements.isNotEmpty) ...[
                                    Text(s.tabMeasurements, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 8),
                                    ...measurements.map((m) {
                                      return Card(
                                        margin: const EdgeInsets.only(bottom: 10),
                                        child: ListTile(
                                          title: Text(m['boqItem']?.toString() ?? 'BOQ Item', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                                          subtitle: Text('${m['site']?['name'] ?? 'Site'} • Qty: ${m['qty'] ?? 0}', style: TextStyle(fontSize: 12, color: muted)),
                                          trailing: Text(
                                            Formatters.inr(num.tryParse(m['amount']?.toString() ?? '0') ?? 0),
                                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                          ),
                                        ),
                                      );
                                    }),
                                  ],
                                ],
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
