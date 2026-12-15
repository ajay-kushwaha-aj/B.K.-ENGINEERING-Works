import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../config/app_config.dart';

class PdfGenerator {
  static final _inr = NumberFormat.currency(locale: 'en_IN', symbol: 'Rs. ', decimalDigits: 2);

  static const _navy = PdfColor.fromInt(0xFF1E3A8A);
  static const _slate900 = PdfColor.fromInt(0xFF0F172A);
  static const _slate800 = PdfColor.fromInt(0xFF1E293B);
  static const _slate600 = PdfColor.fromInt(0xFF475569);
  static const _slate500 = PdfColor.fromInt(0xFF64748B);
  static const _slate400 = PdfColor.fromInt(0xFF94A3B8);
  static const _slate300 = PdfColor.fromInt(0xFFCBD5E1);
  static const _slate200 = PdfColor.fromInt(0xFFE2E8F0);
  static const _slate100 = PdfColor.fromInt(0xFFF1F5F9);
  static const _slate50 = PdfColor.fromInt(0xFFF8FAFC);
  static const _softBlue = PdfColor.fromInt(0xFFF0F4F8);
  static const _gold = PdfColor.fromInt(0xFFB45309);

  static Future<pw.MemoryImage?> _loadLogo() async {
    try {
      final data = await rootBundle.load('assets/logo.png');
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  static String _toIndianWords(num amount) {
    final whole = amount.round();
    if (whole == 0) return 'Rupees Zero Only';
    const ones = [
      '', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine',
      'Ten', 'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen',
      'Seventeen', 'Eighteen', 'Nineteen'
    ];
    const tens = ['', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety'];

    String twoDigits(int n) {
      if (n < 20) return ones[n];
      return '${tens[n ~/ 10]}${n % 10 != 0 ? ' ${ones[n % 10]}' : ''}';
    }

    String threeDigits(int n) {
      if (n < 100) return twoDigits(n);
      return '${ones[n ~/ 100]} Hundred${n % 100 != 0 ? ' ${twoDigits(n % 100)}' : ''}';
    }

    final parts = <String>[];
    int n = whole;
    final crore = n ~/ 10000000;
    n %= 10000000;
    final lakh = n ~/ 100000;
    n %= 100000;
    final thousand = n ~/ 1000;
    n %= 1000;

    if (crore > 0) parts.add('${twoDigits(crore)} Crore');
    if (lakh > 0) parts.add('${twoDigits(lakh)} Lakh');
    if (thousand > 0) parts.add('${twoDigits(thousand)} Thousand');
    if (n > 0) parts.add(threeDigits(n));

    return 'Rupees ${parts.join(' ')} Only';
  }

  // ─── 1. SALARY SLIP PDF (1:1 Match with salary-slip-pdf.tsx) ───────────────
  static Future<Uint8List> buildSalarySlipPdf(Map<String, dynamic> slip) async {
    final doc = pw.Document();
    final logo = await _loadLogo();
    final worker = slip['worker'] as Map<String, dynamic>? ?? {};
    final month = int.tryParse(slip['month']?.toString() ?? '1') ?? 1;
    final year = int.tryParse(slip['year']?.toString() ?? '2026') ?? 2026;
    final monthName = DateFormat('MMMM yyyy').format(DateTime(year, month));

    final basic = num.tryParse(slip['basicSalary']?.toString() ?? '0') ?? 0;
    final otAmt = num.tryParse(slip['overtimeAmount']?.toString() ?? '0') ?? 0;
    final allowances = num.tryParse(slip['allowances']?.toString() ?? '0') ?? 0;
    final bonus = num.tryParse(slip['bonus']?.toString() ?? '0') ?? 0;
    final deductions = num.tryParse(slip['deductions']?.toString() ?? '0') ?? 0;
    final totalEarnings = basic + otAmt + allowances + bonus;
    final netPay = num.tryParse(slip['netPay']?.toString() ?? '0') ?? (totalEarnings - deductions);

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            // Header
            pw.Container(
              padding: const pw.EdgeInsets.only(top: 12, bottom: 15),
              margin: const pw.EdgeInsets.only(bottom: 20),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  top: pw.BorderSide(color: _navy, width: 3),
                  bottom: pw.BorderSide(color: _slate200, width: 1),
                ),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      if (logo != null)
                        pw.Container(
                          width: 46,
                          height: 46,
                          margin: const pw.EdgeInsets.only(right: 10),
                          child: pw.Image(logo, fit: pw.BoxFit.contain),
                        ),
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            AppConfig.companyName.toUpperCase(),
                            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _slate900),
                          ),
                          pw.SizedBox(height: 5),
                          pw.Text(
                            AppConfig.companyTagline.toUpperCase(),
                            style: pw.TextStyle(fontSize: 6.2, fontWeight: pw.FontWeight.bold, color: _slate600),
                          ),
                        ],
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'SALARY SLIP',
                        style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: _navy, letterSpacing: 1.5),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text('GSTIN: ${AppConfig.companyGstin}', style: const pw.TextStyle(fontSize: 7.5, color: _slate600)),
                      pw.Text(AppConfig.companyAddress, style: const pw.TextStyle(fontSize: 7.5, color: _slate600)),
                      pw.Text('Ph: ${AppConfig.companyPhone}', style: const pw.TextStyle(fontSize: 7.5, color: _slate600)),
                    ],
                  ),
                ],
              ),
            ),

            // Employee & Payslip Summary Box
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              margin: const pw.EdgeInsets.only(bottom: 20),
              decoration: pw.BoxDecoration(
                color: _slate50,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _slate100, width: 1),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('EMPLOYEE DETAILS', style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: _slate500, letterSpacing: 1)),
                        pw.SizedBox(height: 6),
                        pw.Text(worker['name']?.toString() ?? 'N/A', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: _slate900)),
                        pw.Text('Designation: ${worker['designation'] ?? 'N/A'}', style: const pw.TextStyle(fontSize: 8.5, color: _slate800)),
                        pw.Text('Department: ${worker['department'] ?? 'Operations'}', style: const pw.TextStyle(fontSize: 8.5, color: _slate800)),
                        pw.Text('Salary Type: ${worker['salaryType'] ?? 'DAILY'}', style: const pw.TextStyle(fontSize: 8.5, color: _slate800)),
                      ],
                    ),
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('PAYSLIP SUMMARY', style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: _slate500, letterSpacing: 1)),
                      pw.SizedBox(height: 6),
                      _metaLine('Slip No:', slip['slipNumber']?.toString() ?? ''),
                      _metaLine('Pay Period:', monthName),
                      _metaLine('Days Present:', '${slip['daysPresent'] ?? 0}'),
                      _metaLine('Days Absent:', '${slip['daysAbsent'] ?? 0}'),
                      _metaLine('Overtime Hrs:', '${slip['overtimeHours'] ?? 0}'),
                      _metaLine('Status:', slip['paymentStatus']?.toString() ?? 'UNPAID'),
                    ],
                  ),
                ],
              ),
            ),

            // Side-by-Side Earnings & Deductions Tables
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Container(
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: _slate300, width: 1),
                      borderRadius: pw.BorderRadius.circular(6),
                    ),
                    child: pw.Column(
                      children: [
                        pw.Container(
                          padding: const pw.EdgeInsets.all(6),
                          decoration: const pw.BoxDecoration(color: _slate100, border: pw.Border(bottom: pw.BorderSide(color: _slate300))),
                          child: pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('EARNINGS', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _slate900)),
                              pw.Text('AMOUNT', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _slate900)),
                            ],
                          ),
                        ),
                        _slipRow('Basic Wages', _inr.format(basic)),
                        _slipRow('Overtime Pay', _inr.format(otAmt)),
                        _slipRow('Allowances', _inr.format(allowances)),
                        _slipRow('Bonus', _inr.format(bonus)),
                        pw.Container(
                          padding: const pw.EdgeInsets.all(6),
                          decoration: const pw.BoxDecoration(color: _slate50, border: pw.Border(top: pw.BorderSide(color: _slate400))),
                          child: pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('Total Earnings', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                              pw.Text(_inr.format(totalEarnings), style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 14),
                pw.Expanded(
                  child: pw.Container(
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: _slate300, width: 1),
                      borderRadius: pw.BorderRadius.circular(6),
                    ),
                    child: pw.Column(
                      children: [
                        pw.Container(
                          padding: const pw.EdgeInsets.all(6),
                          decoration: const pw.BoxDecoration(color: _slate100, border: pw.Border(bottom: pw.BorderSide(color: _slate300))),
                          child: pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('DEDUCTIONS', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _slate900)),
                              pw.Text('AMOUNT', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _slate900)),
                            ],
                          ),
                        ),
                        _slipRow('Advance / PF / ESI', _inr.format(deductions)),
                        _slipRow('Other Deductions', _inr.format(0)),
                        pw.Container(
                          padding: const pw.EdgeInsets.all(6),
                          decoration: const pw.BoxDecoration(color: _slate50, border: pw.Border(top: pw.BorderSide(color: _slate400))),
                          child: pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('Total Deductions', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                              pw.Text(_inr.format(deductions), style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 18),

            // Net Payable Highlight Box
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              margin: const pw.EdgeInsets.only(bottom: 18),
              decoration: pw.BoxDecoration(
                color: _softBlue,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _navy, width: 1.5),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('AMOUNT IN WORDS', style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: _slate500, letterSpacing: 1)),
                        pw.SizedBox(height: 3),
                        pw.Text(_toIndianWords(netPay), style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _slate900)),
                      ],
                    ),
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('NET PAYABLE', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _navy)),
                      pw.Text(_inr.format(netPay), style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: _navy)),
                    ],
                  ),
                ],
              ),
            ),

            // Bank & Payment Details Box
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _slate50,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _slate200),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('PAYMENT & BANK DETAILS', style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: _slate500, letterSpacing: 1)),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Payment Mode: ${slip['paymentMode'] ?? 'BANK_TRANSFER'}  |  Bank: ${worker['bankName'] ?? 'N/A'}  |  A/C: ${worker['bankAccount'] ?? 'N/A'}  |  UPI: ${worker['upiId'] ?? 'N/A'}',
                    style: const pw.TextStyle(fontSize: 8, color: _slate800),
                  ),
                ],
              ),
            ),

            pw.Spacer(),

            // Footer
            pw.Container(
              padding: const pw.EdgeInsets.only(top: 15),
              decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _slate200))),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.SizedBox(height: 24),
                      pw.Text('Employee Signature', style: const pw.TextStyle(fontSize: 8.5, color: _slate600)),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text('For ${AppConfig.companyName}', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _slate900)),
                      pw.SizedBox(height: 26),
                      pw.Text('Authorised Signatory', style: const pw.TextStyle(fontSize: 8.5, color: _slate600)),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Center(
              child: pw.Text(
                'This is a computer-generated payslip and does not require a physical signature.',
                style: const pw.TextStyle(fontSize: 7, color: _slate400),
              ),
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  static pw.Widget _metaLine(String label, String val) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2.5),
      child: pw.Row(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          pw.Text('$label ', style: const pw.TextStyle(fontSize: 8, color: _slate500)),
          pw.Text(val, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _slate900)),
        ],
      ),
    );
  }

  static pw.Widget _slipRow(String label, String amt) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(6),
      decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _slate300, width: 0.5))),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 8.5, color: _slate800)),
          pw.Text(amt, style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: _slate900)),
        ],
      ),
    );
  }

  static final PdfPageFormat certificatePageFormat = PdfPageFormat.a4.landscape.copyWith(
    marginTop: 18,
    marginBottom: 18,
    marginLeft: 18,
    marginRight: 18,
  );

  // ─── 2. EXPERIENCE CERTIFICATE PDF (Standard A4 Landscape, Full Edge-to-Edge) ─
  static Future<Uint8List> buildCertificatePdf(Map<String, dynamic> cert) async {
    final doc = pw.Document();
    final logo = await _loadLogo();
    final certNo = cert['certificateNo']?.toString() ?? 'BK/2026/0001';
    final empName = cert['employeeName']?.toString() ?? 'Employee';
    final fatherName = cert['fatherName']?.toString();
    final empCode = cert['employeeCode']?.toString() ?? 'BK-EMP';
    final desig = cert['designation']?.toString() ?? 'Technician';
    final dept = cert['department']?.toString() ?? 'Fabrication & Erection';
    final joining = cert['joiningDate'] != null
        ? DateFormat('dd MMMM yyyy').format(DateTime.parse(cert['joiningDate'].toString()))
        : 'N/A';
    final relieving = cert['isCurrentlyWorking'] == true
        ? 'Present (Currently Employed)'
        : (cert['relievingDate'] != null
            ? DateFormat('dd MMMM yyyy').format(DateTime.parse(cert['relievingDate'].toString()))
            : 'N/A');
    final issuedDate = cert['issuedDate'] != null
        ? DateFormat('dd MMMM yyyy').format(DateTime.parse(cert['issuedDate'].toString()))
        : DateFormat('dd MMMM yyyy').format(DateTime.now());
    final durationText = cert['workDuration']?.toString().trim().isNotEmpty == true
        ? ' (${cert['workDuration'].toString().trim()})'
        : '';
    final qrData = 'BK_CERT|$certNo|$empName|$desig|$joining-$relieving';

    doc.addPage(
      pw.Page(
        pageFormat: certificatePageFormat,
        build: (ctx) => pw.SizedBox(
          width: certificatePageFormat.availableWidth,
          height: certificatePageFormat.availableHeight,
          child: pw.Container(
            padding: const pw.EdgeInsets.all(5),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _navy, width: 3),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 22, vertical: 18),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: _gold, width: 1.5),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Stack(
                children: [
                  if (logo != null)
                    pw.Positioned.fill(
                      child: pw.Center(
                        child: pw.Opacity(
                          opacity: 0.06,
                          child: pw.SizedBox(width: 240, height: 240, child: pw.Image(logo, fit: pw.BoxFit.contain)),
                        ),
                      ),
                    ),
                  pw.Column(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      // Top Bar
                      pw.Container(
                        padding: const pw.EdgeInsets.only(bottom: 12),
                        decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _slate200))),
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: pw.CrossAxisAlignment.center,
                          children: [
                            pw.Expanded(
                              child: pw.Row(
                                children: [
                                  if (logo != null)
                                    pw.Container(
                                      width: 52,
                                      height: 52,
                                      margin: const pw.EdgeInsets.only(right: 12),
                                      child: pw.Image(logo, fit: pw.BoxFit.contain),
                                    ),
                                  pw.Expanded(
                                    child: pw.Column(
                                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                                      children: [
                                        pw.Text(
                                          AppConfig.companyName.toUpperCase(),
                                          style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold, color: _navy, letterSpacing: 0.5),
                                        ),
                                        pw.SizedBox(height: 2),
                                        pw.Text(
                                          AppConfig.companyTagline.toUpperCase(),
                                          style: pw.TextStyle(fontSize: 7.8, fontWeight: pw.FontWeight.bold, color: _slate600, letterSpacing: 0.5),
                                        ),
                                        pw.SizedBox(height: 2),
                                        pw.Text(
                                          '${AppConfig.companyAddress} | GSTIN: ${AppConfig.companyGstin} | Ph: ${AppConfig.companyPhone}',
                                          style: const pw.TextStyle(fontSize: 7.2, color: _slate500),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            pw.SizedBox(width: 12),
                            pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.end,
                              children: [
                                pw.Container(
                                  padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: pw.BoxDecoration(color: _slate50, border: pw.Border.all(color: _slate300), borderRadius: pw.BorderRadius.circular(4)),
                                  child: pw.Column(
                                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                                    children: [
                                      pw.Text('CERTIFICATE SERIAL NO.', style: const pw.TextStyle(fontSize: 6.5, color: _slate500, letterSpacing: 0.5)),
                                      pw.Text(certNo, style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: _navy)),
                                    ],
                                  ),
                                ),
                                pw.SizedBox(height: 4),
                                pw.Text('Date of Issue: $issuedDate', style: const pw.TextStyle(fontSize: 7.8, color: _slate600)),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Title Block
                      pw.Center(
                        child: pw.Column(
                          children: [
                            pw.Text('CERTIFICATE OF EXPERIENCE', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: _navy, letterSpacing: 2.2)),
                            pw.SizedBox(height: 5),
                            pw.Row(
                              mainAxisSize: pw.MainAxisSize.min,
                              children: [
                                pw.Container(width: 72, height: 1.5, color: _gold),
                                pw.Padding(padding: const pw.EdgeInsets.symmetric(horizontal: 10), child: pw.Text('*', style: pw.TextStyle(fontSize: 11, color: _gold, fontWeight: pw.FontWeight.bold))),
                                pw.Container(width: 72, height: 1.5, color: _gold),
                              ],
                            ),
                            pw.SizedBox(height: 5),
                            pw.Text('TO WHOMSOEVER IT MAY CONCERN', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _slate600, letterSpacing: 1.6)),
                          ],
                        ),
                      ),

                      // Body Paragraphs (Employee Name Bold & Highlighted)
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 14),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.RichText(
                              textAlign: pw.TextAlign.justify,
                              text: pw.TextSpan(
                                style: const pw.TextStyle(fontSize: 11.5, lineSpacing: 5, color: _slate800),
                                children: [
                                  const pw.TextSpan(text: 'This is to solemnly certify that '),
                                  pw.TextSpan(
                                    text: 'Mr./Ms. ${empName.toUpperCase()}',
                                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _navy, fontSize: 12),
                                  ),
                                  if (fatherName != null && fatherName.isNotEmpty)
                                    pw.TextSpan(text: ' S/o Shri $fatherName'),
                                  pw.TextSpan(text: ' (Employee ID: $empCode) has been bonafide employed with our organization, '),
                                  pw.TextSpan(
                                    text: AppConfig.companyName,
                                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _slate900),
                                  ),
                                  pw.TextSpan(text: ', serving in the capacity of '),
                                  pw.TextSpan(
                                    text: desig,
                                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _navy),
                                  ),
                                  pw.TextSpan(text: ' in the $dept Department from '),
                                  pw.TextSpan(text: joining, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _slate900)),
                                  const pw.TextSpan(text: ' to '),
                                  pw.TextSpan(text: relieving, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _slate900)),
                                  pw.TextSpan(text: '$durationText.'),
                                ],
                              ),
                            ),
                            pw.SizedBox(height: 11),
                            pw.Text(
                              cert['conductRemark']?.toString().isNotEmpty == true
                                  ? cert['conductRemark'].toString()
                                  : 'During the tenure of employment, they were found to be exceptionally hardworking, diligent, technically proficient, and maintained an exemplary record of moral conduct, integrity, and discipline.',
                              style: const pw.TextStyle(fontSize: 10.8, lineSpacing: 4.5, color: _slate800),
                              textAlign: pw.TextAlign.justify,
                            ),
                            pw.SizedBox(height: 9),
                            pw.Text(
                              'We extend our warmest appreciation for their valuable contributions and wish them every success in all their future personal and professional endeavors.',
                              style: const pw.TextStyle(fontSize: 10.5, lineSpacing: 4, color: _slate600),
                              textAlign: pw.TextAlign.justify,
                            ),
                          ],
                        ),
                      ),

                      // 4-Column Meta Summary Ribbon
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(vertical: 9, horizontal: 14),
                        decoration: pw.BoxDecoration(color: _slate50, border: pw.Border.all(color: _slate200), borderRadius: pw.BorderRadius.circular(4)),
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            _certMetaCol('EMPLOYEE CODE', empCode),
                            _certMetaCol('DESIGNATION', desig),
                            _certMetaCol('DEPARTMENT', dept),
                            _certMetaCol('TOTAL SERVICE TENURE', cert['workDuration']?.toString().isNotEmpty == true ? cert['workDuration'].toString() : 'Full-time Service'),
                          ],
                        ),
                      ),

                      // Footer with QR & Signatory
                      pw.Container(
                        padding: const pw.EdgeInsets.only(top: 12),
                        decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _slate200))),
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            pw.Row(
                              crossAxisAlignment: pw.CrossAxisAlignment.end,
                              children: [
                                pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: qrData, width: 62, height: 62),
                                pw.SizedBox(width: 10),
                                pw.Column(
                                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                                  children: [
                                    pw.Text('OFFICIAL AUTHENTICITY VERIFIED', style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: _navy)),
                                    pw.SizedBox(height: 2),
                                    pw.Text('Scan QR code to verify certificate authenticity', style: const pw.TextStyle(fontSize: 6.8, color: _slate500)),
                                    pw.Text('Ref: $certNo', style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: _slate800)),
                                  ],
                                ),
                              ],
                            ),
                            pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.end,
                              children: [
                                pw.Text('For ${AppConfig.companyName}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: _slate900)),
                                pw.SizedBox(height: 30),
                                pw.Container(width: 150, height: 0.8, color: _slate400),
                                pw.SizedBox(height: 4),
                                pw.Text(cert['signatoryName']?.toString() ?? 'Birendra Kumar Singh', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: _slate900)),
                                pw.Text(cert['signatoryDesignation']?.toString() ?? 'Authorised Signatory', style: const pw.TextStyle(fontSize: 8.2, color: _slate600)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return doc.save();
  }

  static pw.Widget _certMetaCol(String label, String value) {
    return pw.Expanded(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: _slate500)),
          pw.SizedBox(height: 2),
          pw.Text(value, style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: _slate900)),
        ],
      ),
    );
  }

  // ─── 3. GST TAX INVOICE PDF (1:1 Match with invoice-pdf.tsx) ────────────────
  static Future<Uint8List> buildInvoicePdf(Map<String, dynamic> inv) async {
    final doc = pw.Document();
    final logo = await _loadLogo();
    final customer = inv['customer'] as Map<String, dynamic>? ?? {};
    final items = (inv['items'] as List?) ?? [];
    final invNo = inv['invoiceNumber']?.toString() ?? 'BK-INV';
    final invDate = inv['invoiceDate'] != null
        ? DateFormat('dd MMM yyyy').format(DateTime.parse(inv['invoiceDate'].toString()))
        : '';
    final dueDate = inv['dueDate'] != null
        ? DateFormat('dd MMM yyyy').format(DateTime.parse(inv['dueDate'].toString()))
        : '';

    final subTotal = num.tryParse(inv['subTotal']?.toString() ?? '0') ?? 0;
    final discountTotal = num.tryParse(inv['discountTotal']?.toString() ?? '0') ?? 0;
    final cgstTotal = num.tryParse(inv['cgstTotal']?.toString() ?? '0') ?? 0;
    final sgstTotal = num.tryParse(inv['sgstTotal']?.toString() ?? '0') ?? 0;
    final igstTotal = num.tryParse(inv['igstTotal']?.toString() ?? '0') ?? 0;
    final grandTotal = num.tryParse(inv['grandTotal']?.toString() ?? '0') ?? 0;
    final isIgst = igstTotal > 0;

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(30),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            // Header
            pw.Container(
              padding: const pw.EdgeInsets.only(top: 12, bottom: 15),
              margin: const pw.EdgeInsets.only(bottom: 15),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  top: pw.BorderSide(color: _navy, width: 3),
                  bottom: pw.BorderSide(color: _slate200, width: 1),
                ),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    children: [
                      if (logo != null)
                        pw.Container(
                          width: 46,
                          height: 46,
                          margin: const pw.EdgeInsets.only(right: 10),
                          child: pw.Image(logo, fit: pw.BoxFit.contain),
                        ),
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(AppConfig.companyName.toUpperCase(), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _slate900)),
                          pw.SizedBox(height: 5),
                          pw.Text(AppConfig.companyTagline.toUpperCase(), style: pw.TextStyle(fontSize: 6.2, fontWeight: pw.FontWeight.bold, color: _slate600)),
                        ],
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('TAX INVOICE', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: _navy, letterSpacing: 1.5)),
                      pw.SizedBox(height: 4),
                      pw.Text('GSTIN: ${AppConfig.companyGstin}', style: const pw.TextStyle(fontSize: 7.5, color: _slate600)),
                      pw.Text(AppConfig.companyAddress, style: const pw.TextStyle(fontSize: 7.5, color: _slate600)),
                      pw.Text('Ph: ${AppConfig.companyPhone}', style: const pw.TextStyle(fontSize: 7.5, color: _slate600)),
                    ],
                  ),
                ],
              ),
            ),

            // Bill To & Invoice Meta
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              margin: const pw.EdgeInsets.only(bottom: 15),
              decoration: pw.BoxDecoration(color: _slate50, borderRadius: pw.BorderRadius.circular(6), border: pw.Border.all(color: _slate100)),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('BILL TO', style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: _slate500, letterSpacing: 1)),
                        pw.SizedBox(height: 4),
                        pw.Text(customer['name']?.toString() ?? 'Customer', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: _slate900)),
                        if (customer['gstin'] != null && customer['gstin'].toString().isNotEmpty)
                          pw.Text('GSTIN: ${customer['gstin']}', style: const pw.TextStyle(fontSize: 8.5, color: _slate800)),
                        if (customer['address'] != null && customer['address'].toString().isNotEmpty)
                          pw.Text('${customer['address']} (${customer['state'] ?? ''})', style: const pw.TextStyle(fontSize: 8, color: _slate600)),
                      ],
                    ),
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      _metaLine('Invoice No:', invNo),
                      _metaLine('Date:', invDate),
                      if (dueDate.isNotEmpty) _metaLine('Due Date:', dueDate),
                      _metaLine('Payment:', inv['paymentStatus']?.toString() ?? 'UNPAID'),
                    ],
                  ),
                ],
              ),
            ),

            // Line Items Table
            pw.Container(
              decoration: pw.BoxDecoration(border: pw.Border.all(color: _slate300), borderRadius: pw.BorderRadius.circular(6)),
              margin: const pw.EdgeInsets.only(bottom: 15),
              child: pw.Column(
                children: [
                  pw.Container(
                    padding: const pw.EdgeInsets.all(6),
                    decoration: const pw.BoxDecoration(color: _slate100, border: pw.Border(bottom: pw.BorderSide(color: _slate300))),
                    child: pw.Row(
                      children: [
                        pw.SizedBox(width: 22, child: pw.Text('#', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold))),
                        pw.Expanded(flex: 4, child: pw.Text('Description', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold))),
                        pw.Expanded(flex: 1, child: pw.Text('Qty', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold))),
                        pw.Expanded(flex: 2, child: pw.Text('Rate', textAlign: pw.TextAlign.right, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold))),
                        pw.Expanded(flex: 2, child: pw.Text(isIgst ? 'IGST' : 'CGST+SGST', textAlign: pw.TextAlign.center, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold))),
                        pw.Expanded(flex: 2, child: pw.Text('Amount', textAlign: pw.TextAlign.right, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold))),
                      ],
                    ),
                  ),
                  ...List.generate(items.length, (idx) {
                    final it = items[idx] as Map<String, dynamic>;
                    final gstVal = isIgst
                        ? (num.tryParse(it['igst']?.toString() ?? '0') ?? 0)
                        : ((num.tryParse(it['cgst']?.toString() ?? '0') ?? 0) + (num.tryParse(it['sgst']?.toString() ?? '0') ?? 0));
                    return pw.Container(
                      padding: const pw.EdgeInsets.all(6),
                      decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _slate200, width: 0.5))),
                      child: pw.Row(
                        children: [
                          pw.SizedBox(width: 22, child: pw.Text('${idx + 1}', textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 8))),
                          pw.Expanded(flex: 4, child: pw.Text(it['description']?.toString() ?? '', style: const pw.TextStyle(fontSize: 8))),
                          pw.Expanded(flex: 1, child: pw.Text('${it['qty']} ${it['unit'] ?? ''}', textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 8))),
                          pw.Expanded(flex: 2, child: pw.Text(_inr.format(num.tryParse(it['rate']?.toString() ?? '0') ?? 0), textAlign: pw.TextAlign.right, style: const pw.TextStyle(fontSize: 8))),
                          pw.Expanded(flex: 2, child: pw.Text('${it['gstPercent'] ?? 18}% (${_inr.format(gstVal)})', textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 7.5))),
                          pw.Expanded(flex: 2, child: pw.Text(_inr.format(num.tryParse(it['amount']?.toString() ?? '0') ?? 0), textAlign: pw.TextAlign.right, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold))),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),

            // Summary Container
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  width: 260,
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(color: _slate50, borderRadius: pw.BorderRadius.circular(6), border: pw.Border.all(color: _slate200)),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('AMOUNT IN WORDS', style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: _slate500, letterSpacing: 1)),
                      pw.SizedBox(height: 3),
                      pw.Text(_toIndianWords(grandTotal), style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: _slate900)),
                    ],
                  ),
                ),
                pw.SizedBox(
                  width: 210,
                  child: pw.Column(
                    children: [
                      _invSumRow('Sub Total', _inr.format(subTotal)),
                      if (discountTotal > 0) _invSumRow('Discount', '- ${_inr.format(discountTotal)}'),
                      if (cgstTotal > 0) _invSumRow('CGST', _inr.format(cgstTotal)),
                      if (sgstTotal > 0) _invSumRow('SGST', _inr.format(sgstTotal)),
                      if (igstTotal > 0) _invSumRow('IGST', _inr.format(igstTotal)),
                      pw.Container(
                        padding: const pw.EdgeInsets.only(top: 6),
                        decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _slate600, width: 1))),
                        child: _invSumRow('GRAND TOTAL', _inr.format(grandTotal), bold: true),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 16),

            // Bank Details Box
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(color: _slate50, borderRadius: pw.BorderRadius.circular(6), border: pw.Border.all(color: _slate200)),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('BANK DETAILS', style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: _slate500, letterSpacing: 1)),
                  pw.SizedBox(height: 4),
                  pw.Text('Bank: State Bank of India  |  A/C No: 30001010101  |  IFSC: SBIN0000213  |  UPI: bksinghakbk9890@sbi', style: const pw.TextStyle(fontSize: 8, color: _slate800)),
                ],
              ),
            ),
            pw.Spacer(),

            // Footer
            pw.Container(
              padding: const pw.EdgeInsets.only(top: 15),
              decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _slate200))),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.SizedBox(
                    width: 260,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('TERMS & CONDITIONS', style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: _slate500, letterSpacing: 1)),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          inv['terms']?.toString().isNotEmpty == true
                              ? inv['terms'].toString()
                              : '1. Interest @ 18% p.a. will be charged for delayed payment beyond 30 days.\n2. Any dispute subject to local jurisdiction only.',
                          style: const pw.TextStyle(fontSize: 7.5, color: _slate600),
                        ),
                      ],
                    ),
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text('For ${AppConfig.companyName}', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _slate900)),
                      pw.SizedBox(height: 26),
                      pw.Text('Authorised Signatory', style: const pw.TextStyle(fontSize: 8.5, color: _slate600)),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Center(
              child: pw.Text('This is a computer-generated invoice and does not require a physical signature.', style: const pw.TextStyle(fontSize: 7, color: _slate400)),
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  static pw.Widget _invSumRow(String label, String val, {bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: bold ? 10 : 8, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal, color: bold ? _slate900 : _slate600)),
          pw.Text(val, style: pw.TextStyle(fontSize: bold ? 10 : 8, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal, color: _slate900)),
        ],
      ),
    );
  }

  static String _safePdfFilename(String filename) {
    final cleaned = filename.trim().replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    return cleaned.isEmpty ? 'document.pdf' : cleaned;
  }

  static Future<void> previewAndShare(
    Uint8List bytes,
    String filename, {
    PdfPageFormat format = PdfPageFormat.a4,
  }) async {
    await Printing.layoutPdf(
      format: format,
      onLayout: (_) async => bytes,
      name: _safePdfFilename(filename),
    );
  }

  static Future<void> openCertificatePreview(
    BuildContext context,
    Uint8List bytes,
    String filename, {
    required String title,
    required String downloadLabel,
    required String printLabel,
  }) async {
    final safeName = _safePdfFilename(filename);
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: Column(
            children: [
              Expanded(
                child: PdfPreview(
                  build: (_) async => bytes,
                  initialPageFormat: certificatePageFormat,
                  canChangePageFormat: false,
                  canChangeOrientation: false,
                  canDebug: false,
                  useActions: false,
                  pdfFileName: safeName,
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => Printing.sharePdf(bytes: bytes, filename: safeName),
                          icon: const Icon(Icons.download_outlined, size: 18),
                          label: Text(downloadLabel),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: () => Printing.layoutPdf(
                          format: certificatePageFormat,
                          onLayout: (_) async => bytes,
                          name: safeName,
                        ),
                        icon: const Icon(Icons.print_outlined, size: 18),
                        label: Text(printLabel),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> shareDirect(Uint8List bytes, String filename) async {
    await Printing.sharePdf(bytes: bytes, filename: _safePdfFilename(filename));
  }
}
