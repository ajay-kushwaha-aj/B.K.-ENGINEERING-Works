import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/pdf/pdf_generator.dart';
import '../../core/realtime/realtime_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/industrial_widgets.dart';

class CertificatesScreen extends ConsumerStatefulWidget {
  const CertificatesScreen({super.key});

  @override
  ConsumerState<CertificatesScreen> createState() => _CertificatesScreenState();
}

class _CertificatesScreenState extends ConsumerState<CertificatesScreen> {
  List<dynamic> _certs = [];
  List<dynamic> _workers = [];
  bool _loading = true;
  RealtimeSyncHandle? _syncHandle;

  @override
  void initState() {
    super.initState();
    _loadData();
    _syncHandle = subscribeToTables(['ExperienceCertificate', 'Worker'], () {
      if (mounted) _loadData(silent: true);
    });
  }

  @override
  void dispose() {
    _syncHandle?.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final api = ref.read(apiClientProvider);
      final certsRes = await api.get('/api/certificates');
      final workersRes = await api.get('/api/workers');
      if (mounted) {
        setState(() {
          _certs = certsRes is List ? certsRes : [];
          _workers = workersRes is List ? workersRes : [];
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

  Future<void> _showIssueSheet() async {
    String serial = 'BK/${DateTime.now().year}/0001';
    try {
      final api = ref.read(apiClientProvider);
      final res = await api.get('/api/certificates', query: {'action': 'next-serial'});
      if (res is Map && res['nextSerial'] != null) {
        serial = res['nextSerial'].toString();
      }
    } catch (_) {}

    if (!mounted) return;
    String? selectedWorkerId = _workers.isNotEmpty ? _workers.first['id'].toString() : null;
    final nameCtrl = TextEditingController(text: _workers.isNotEmpty ? _workers.first['name']?.toString() ?? '' : '');
    final desigCtrl = TextEditingController(text: _workers.isNotEmpty ? _workers.first['designation']?.toString() ?? '' : '');
    final deptCtrl = TextEditingController(text: 'Fabrication & Erection');
    final durationCtrl = TextEditingController(text: '1 Year 6 Months');
    final joinCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(const Duration(days: 365))));
    final relCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now()));
    bool currentlyWorking = false;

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
                Text('Issue Experience Certificate', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                Text('Serial: $serial', style: const TextStyle(fontSize: 12, color: AppColors.amber, fontWeight: FontWeight.w600)),
                const SizedBox(height: 14),
                if (_workers.isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    initialValue: selectedWorkerId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Select Employee'),
                    items: _workers
                        .map((w) => DropdownMenuItem(
                              value: w['id'].toString(),
                              child: Text('${w['name']} (${w['designation']})', overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      final w = _workers.firstWhere((e) => e['id'].toString() == v);
                      setModal(() {
                        selectedWorkerId = v;
                        nameCtrl.text = w['name']?.toString() ?? '';
                        desigCtrl.text = w['designation']?.toString() ?? '';
                        if (w['joiningDate'] != null) {
                          joinCtrl.text = w['joiningDate'].toString().substring(0, 10);
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Employee Name')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: desigCtrl, decoration: const InputDecoration(labelText: 'Designation'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: deptCtrl, decoration: const InputDecoration(labelText: 'Department'))),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: joinCtrl, decoration: const InputDecoration(labelText: 'Joining (YYYY-MM-DD)'))),
                    const SizedBox(width: 8),
                    if (!currentlyWorking)
                      Expanded(child: TextField(controller: relCtrl, decoration: const InputDecoration(labelText: 'Relieving (YYYY-MM-DD)'))),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Currently Working', style: TextStyle(fontSize: 13)),
                  value: currentlyWorking,
                  onChanged: (v) => setModal(() => currentlyWorking = v),
                ),
                TextField(controller: durationCtrl, decoration: const InputDecoration(labelText: 'Work Duration (e.g. 2 Years)')),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty || desigCtrl.text.trim().isEmpty) return;
                    try {
                      final api = ref.read(apiClientProvider);
                      await api.post('/api/certificates', data: {
                        'certificateNo': serial,
                        if (selectedWorkerId != null) 'workerId': selectedWorkerId,
                        'employeeName': nameCtrl.text.trim(),
                        'designation': desigCtrl.text.trim(),
                        'department': deptCtrl.text.trim(),
                        'joiningDate': joinCtrl.text.trim(),
                        if (!currentlyWorking) 'relievingDate': relCtrl.text.trim(),
                        'isCurrentlyWorking': currentlyWorking,
                        'workDuration': durationCtrl.text.trim(),
                        'signatoryName': 'Birendra Kumar Singh',
                        'signatoryDesignation': 'Authorised Signatory',
                      });
                      if (ctx.mounted) Navigator.pop(ctx);
                      _loadData(silent: true);
                    } catch (e) {
                      if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
                    }
                  },
                  child: const Text('Generate & Issue Certificate'),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return Scaffold(
      appBar: AppBar(title: Text(s.experienceCerts)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showIssueSheet,
        icon: const Icon(Icons.workspace_premium_outlined),
        label: Text(s.issueCert),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _certs.isEmpty
              ? EmptyStateView(
                  icon: Icons.workspace_premium_outlined,
                  title: 'No certificates issued',
                  subtitle: 'Tap Issue Cert to generate a QR-verified experience certificate.',
                  action: FilledButton(onPressed: _showIssueSheet, child: const Text('Issue Certificate')),
                )
              : RefreshIndicator(
                  onRefresh: () => _loadData(),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                    itemCount: _certs.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (ctx, i) {
                      final c = _certs[i] as Map<String, dynamic>;
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: AppColors.amber.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.verified_outlined, color: AppColors.amber),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c['employeeName']?.toString() ?? 'Employee',
                                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                    ),
                                    Text(
                                      '${c['certificateNo'] ?? ''} • ${c['designation'] ?? ''}',
                                      style: TextStyle(fontSize: 12, color: muted),
                                    ),
                                    if (c['workDuration'] != null)
                                      Text(
                                        'Duration: ${c['workDuration']}',
                                        style: TextStyle(fontSize: 11, color: muted),
                                      ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Preview & Print',
                                icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                                onPressed: () async {
                                  final bytes = await PdfGenerator.buildCertificatePdf(c);
                                  await PdfGenerator.previewAndShare(bytes, '${c['certificateNo'] ?? 'cert'}.pdf');
                                },
                              ),
                              IconButton(
                                tooltip: 'Share',
                                icon: const Icon(Icons.share_outlined, size: 20),
                                onPressed: () async {
                                  final bytes = await PdfGenerator.buildCertificatePdf(c);
                                  await PdfGenerator.shareDirect(bytes, '${c['certificateNo'] ?? 'cert'}.pdf');
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
