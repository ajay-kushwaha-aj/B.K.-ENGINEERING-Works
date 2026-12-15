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

  String _calcDuration(DateTime from, DateTime to) {
    if (to.isBefore(from)) return '';
    int months = (to.year - from.year) * 12 + (to.month - from.month);
    if (to.day < from.day) months--;
    if (months <= 0) {
      final days = to.difference(from).inDays.clamp(1, 31);
      return '$days Days';
    }
    final yrs = months ~/ 12;
    final rem = months % 12;
    if (yrs > 0 && rem > 0) return '$yrs Year${yrs > 1 ? 's' : ''} $rem Month${rem > 1 ? 's' : ''}';
    if (yrs > 0) return '$yrs Year${yrs > 1 ? 's' : ''}';
    return '$rem Month${rem > 1 ? 's' : ''}';
  }

  Future<void> _showIssueSheet(AppStrings s) async {
    String serial = 'BK/${DateTime.now().year}/0001';
    try {
      final api = ref.read(apiClientProvider);
      final res = await api.get('/api/certificates', query: {'action': 'next-serial'});
      if (res is Map && res['nextSerial'] != null) {
        serial = res['nextSerial'].toString();
      }
    } catch (_) {}

    if (!mounted) return;
    String? selectedWorkerId;
    final nameCtrl = TextEditingController();
    final desigCtrl = TextEditingController();
    final deptCtrl = TextEditingController();
    DateTime joiningDate = DateTime.now().subtract(const Duration(days: 365));
    DateTime relievingDate = DateTime.now();
    bool currentlyWorking = false;
    final durationCtrl = TextEditingController(text: _calcDuration(joiningDate, relievingDate));
    bool saving = false;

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
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.issueExpCert,
                        style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.amber.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        serial,
                        style: const TextStyle(fontSize: 12, color: AppColors.amber, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                if (_workers.isNotEmpty) ...[
                  DropdownButtonFormField<String?>(
                    initialValue: selectedWorkerId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: s.t('Select Employee (Optional)', 'कर्मचारी चुनें (वैकल्पिक)'),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    ),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(s.t('Enter manually / New name', 'मैनुअल नाम लिखें'), overflow: TextOverflow.ellipsis),
                      ),
                      ..._workers.map((w) => DropdownMenuItem<String?>(
                            value: w['id'].toString(),
                            child: Text('${w['name']} (${w['designation'] ?? ''})', overflow: TextOverflow.ellipsis),
                          )),
                    ],
                    onChanged: (v) {
                      setModal(() {
                        selectedWorkerId = v;
                        if (v == null) {
                          nameCtrl.clear();
                          desigCtrl.clear();
                        } else {
                          final w = _workers.firstWhere((e) => e['id'].toString() == v);
                          nameCtrl.text = w['name']?.toString() ?? '';
                          desigCtrl.text = w['designation']?.toString() ?? '';
                          if (w['joiningDate'] != null) {
                            final parsed = DateTime.tryParse(w['joiningDate'].toString());
                            if (parsed != null) {
                              joiningDate = parsed;
                              durationCtrl.text = _calcDuration(
                                joiningDate,
                                currentlyWorking ? DateTime.now() : relievingDate,
                              );
                            }
                          }
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                ],

                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: '${s.fullName} *',
                    hintText: s.t('e.g. Rajesh Kumar', 'उदा. राजेश कुमार'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  ),
                ),
                const SizedBox(height: 14),

                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: desigCtrl,
                        decoration: InputDecoration(
                          labelText: '${s.designation} *',
                          hintText: s.t('e.g. Welder / Fitter', 'उदा. वेल्डर / फिटर'),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: deptCtrl,
                        decoration: InputDecoration(
                          labelText: s.t('Department', 'विभाग'),
                          hintText: 'Fabrication & Erection',
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.currentlyWorking, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  value: currentlyWorking,
                  onChanged: (v) => setModal(() {
                    currentlyWorking = v;
                    durationCtrl.text = _calcDuration(
                      joiningDate,
                      currentlyWorking ? DateTime.now() : relievingDate,
                    );
                  }),
                ),
                const SizedBox(height: 6),

                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: joiningDate,
                            firstDate: DateTime(2005),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null) {
                            setModal(() {
                              joiningDate = picked;
                              durationCtrl.text = _calcDuration(
                                joiningDate,
                                currentlyWorking ? DateTime.now() : relievingDate,
                              );
                            });
                          }
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: s.t('Joining Date', 'जॉइनिंग दिनांक'),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 17),
                          ),
                          child: Text(
                            DateFormat('dd MMM yyyy').format(joiningDate),
                            style: const TextStyle(fontSize: 13.5),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                    if (!currentlyWorking) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: relievingDate.isBefore(joiningDate) ? joiningDate : relievingDate,
                              firstDate: joiningDate,
                              lastDate: DateTime(2035),
                            );
                            if (picked != null) {
                              setModal(() {
                                relievingDate = picked;
                                durationCtrl.text = _calcDuration(joiningDate, relievingDate);
                              });
                            }
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: s.t('Relieving Date', 'कार्यमुक्ति दिनांक'),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                              suffixIcon: const Icon(Icons.calendar_today_outlined, size: 17),
                            ),
                            child: Text(
                              DateFormat('dd MMM yyyy').format(relievingDate),
                              style: const TextStyle(fontSize: 13.5),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),

                TextField(
                  controller: durationCtrl,
                  decoration: InputDecoration(
                    labelText: s.t('Work Duration', 'कुल कार्य अवधि'),
                    hintText: s.t('e.g. 1 Year 6 Months', 'उदा. 1 Year 6 Months'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  ),
                ),
                const SizedBox(height: 18),

                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final messenger = ScaffoldMessenger.of(context);
                          if (nameCtrl.text.trim().isEmpty || desigCtrl.text.trim().isEmpty) {
                            messenger.showSnackBar(
                              SnackBar(content: Text(s.t('Please enter Employee Name and Designation', 'कृपया कर्मचारी का नाम और पद दर्ज करें'))),
                            );
                            return;
                          }
                          setModal(() => saving = true);
                          try {
                            final api = ref.read(apiClientProvider);
                            await api.post('/api/certificates', data: {
                              'certificateNo': serial,
                              if (selectedWorkerId != null) 'workerId': selectedWorkerId,
                              'employeeName': nameCtrl.text.trim(),
                              'designation': desigCtrl.text.trim(),
                              'department': deptCtrl.text.trim().isEmpty ? 'Fabrication & Erection' : deptCtrl.text.trim(),
                              'joiningDate': DateFormat('yyyy-MM-dd').format(joiningDate),
                              if (!currentlyWorking) 'relievingDate': DateFormat('yyyy-MM-dd').format(relievingDate),
                              'isCurrentlyWorking': currentlyWorking,
                              'workDuration': durationCtrl.text.trim(),
                              'signatoryName': 'Birendra Kumar Singh',
                              'signatoryDesignation': 'Authorised Signatory',
                            });
                            if (ctx.mounted) Navigator.pop(ctx);
                            _loadData(silent: true);
                          } catch (e) {
                            setModal(() => saving = false);
                            messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                          }
                        },
                  child: saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(s.generateIssueCert),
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
        onPressed: () => _showIssueSheet(s),
        icon: const Icon(Icons.workspace_premium_outlined),
        label: Text(s.issueCert),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _certs.isEmpty
              ? EmptyStateView(
                  icon: Icons.workspace_premium_outlined,
                  title: s.t('No certificates issued', 'कोई प्रमाण पत्र जारी नहीं हुआ'),
                  subtitle: s.t('Tap Issue Cert to generate a QR-verified experience certificate.', 'QR सत्यापित अनुभव प्रमाण पत्र बनाने के लिए "सर्टिफिकेट बनाएँ" दबाएँ।'),
                  action: FilledButton(onPressed: () => _showIssueSheet(s), child: Text(s.issueCert)),
                )
              : RefreshIndicator(
                  onRefresh: () => _loadData(),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                    itemCount: _certs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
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
                                tooltip: s.t('Preview & Download PDF', 'सर्टिफिकेट देखें और डाउनलोड करें'),
                                icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                                onPressed: () async {
                                  final messenger = ScaffoldMessenger.of(context);
                                  try {
                                    final bytes = await PdfGenerator.buildCertificatePdf(c);
                                    if (!context.mounted) return;
                                    await PdfGenerator.openCertificatePreview(
                                      context,
                                      bytes,
                                      '${c['certificateNo'] ?? 'cert'}.pdf',
                                      title: s.t('Experience Certificate', 'अनुभव प्रमाण पत्र'),
                                      downloadLabel: s.t('Download / Save PDF', 'PDF डाउनलोड करें'),
                                      printLabel: s.t('Print', 'प्रिंट'),
                                    );
                                  } catch (e) {
                                    messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                                  }
                                },
                              ),
                              IconButton(
                                tooltip: s.t('Share PDF', 'PDF शेयर करें'),
                                icon: const Icon(Icons.share_outlined, size: 20),
                                onPressed: () async {
                                  final messenger = ScaffoldMessenger.of(context);
                                  try {
                                    final bytes = await PdfGenerator.buildCertificatePdf(c);
                                    await PdfGenerator.shareDirect(bytes, '${c['certificateNo'] ?? 'cert'}.pdf');
                                  } catch (e) {
                                    messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                                  }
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
