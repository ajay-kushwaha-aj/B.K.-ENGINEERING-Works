import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/app_config.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/industrial_widgets.dart';

class AboutAppScreen extends ConsumerWidget {
  const AboutAppScreen({super.key});

  Future<void> _openDeveloperWebsite(BuildContext context, AppStrings s) async {
    final uri = Uri.parse(AppConfig.developerUrl);
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.t('Could not open ${AppConfig.developerUrl}', '${AppConfig.developerUrl} नहीं खुल सका'))),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings(ref.watch(localeProvider));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final primary = isDark ? AppColors.primaryDark : AppColors.primaryLight;

    return Scaffold(
      appBar: AppBar(title: Text(s.aboutApp)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        children: [
          // Brand Hero Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  Container(
                    padding: isDark ? const EdgeInsets.symmetric(horizontal: 14, vertical: 10) : EdgeInsets.zero,
                    decoration: isDark
                        ? BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.darkBorder),
                          )
                        : null,
                    child: Image.asset(
                      'assets/logo.png',
                      width: 104,
                      height: 104,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Icon(Icons.engineering, size: 56, color: primary),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    s.appTitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.tagline,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12.5, color: AppColors.amber, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  StatusBadge(
                    label: '${s.versionLabel}: ${AppConfig.appVersion}',
                    color: primary,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Designed & Developed By Card with Clickable Hyperlink
          Card(
            child: InkWell(
              onTap: () => _openDeveloperWebsite(context, s),
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.code_rounded, color: primary, size: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.designedByLabel,
                            style: TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            s.t('Ajay Kushwaha', 'अजय कुशवाहा'),
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: primary,
                              decoration: TextDecoration.underline,
                              decorationColor: primary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'ajaykushwaha.me',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: muted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.open_in_new_rounded, size: 20, color: primary),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Company & ERP Sync Details Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.t('Application Details', 'एप्लीकेशन जानकारी'),
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  _InfoRow(label: s.t('Platform', 'प्लेटफ़ॉर्म'), value: 'Mobile ERP (Android)'),
                  _InfoRow(label: s.t('Complete Version', 'पूरा वर्जन'), value: AppConfig.appVersion),
                  _InfoRow(label: s.t('Database Sync', 'डेटाबेस सिंक'), value: s.t('Real-Time Cloud Sync', 'रियल-टाइम वेब सिंक')),
                  _InfoRow(label: 'GSTIN', value: AppConfig.companyGstin),
                  _InfoRow(label: s.t('Support Phone', 'सहायता फ़ोन'), value: AppConfig.companyPhone),
                  _InfoRow(label: s.t('Address', 'पता'), value: AppConfig.companyAddress),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          Text(
            '${AppConfig.companyName} • ${AppConfig.appVersion}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: muted),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(label, style: TextStyle(fontSize: 12.5, color: muted)),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}
