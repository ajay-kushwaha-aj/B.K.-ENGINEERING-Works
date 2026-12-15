import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/app_config.dart';
import '../../core/constants/india_constants.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/in_app_tour.dart';
import '../../core/widgets/industrial_widgets.dart';
import '../auth/auth_provider.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  void _showEditProfileSheet(BuildContext context, WidgetRef ref, UserProfile? user, AppStrings s) {
    if (user == null) return;
    final nameCtrl = TextEditingController(text: user.name);
    final phoneCtrl = TextEditingController(text: initialIndiaPhoneText(user.phone));
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.editProfile, style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: s.fullName,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: s.phone,
                  hintText: '+91 9876543210',
                  prefixIcon: const Icon(Icons.phone_outlined, size: 19),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (nameCtrl.text.trim().isEmpty) return;
                        final messenger = ScaffoldMessenger.of(context);
                        setModal(() => saving = true);
                        try {
                          await Supabase.instance.client
                              .from('User')
                                .update({
                                  'name': nameCtrl.text.trim(),
                                  'phone': normalizeIndiaPhoneForSave(phoneCtrl.text),
                                  'updatedAt': DateTime.now().toIso8601String(),
                                })
                              .eq('id', user.id)
                              .timeout(const Duration(seconds: 12));
                          await ref.read(authProvider.notifier).refreshProfile(user.email);
                          FocusManager.instance.primaryFocus?.unfocus();
                          if (ctx.mounted) {
                            Navigator.of(ctx, rootNavigator: true).pop();
                          }
                          messenger.showSnackBar(
                            SnackBar(content: Text(s.t('Profile updated', 'प्रोफ़ाइल अपडेट हो गई'))),
                          );
                        } catch (e) {
                          if (ctx.mounted) setModal(() => saving = false);
                          messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                        }
                      },
                child: saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(s.saveChanges),
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(() {
      Future.delayed(const Duration(milliseconds: 400), () {
        nameCtrl.dispose();
        phoneCtrl.dispose();
      });
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final s = AppStrings(ref.watch(localeProvider));
    final isAdmin = user?.isAdmin ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final primary = isDark ? AppColors.primaryDark : AppColors.primaryLight;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Redesigned Profile Hero Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: primary.withValues(alpha: 0.14),
                      child: Text(
                        (user?.name ?? 'U').substring(0, 1).toUpperCase(),
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: primary),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.name ?? 'User',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user?.email ?? '',
                            style: TextStyle(fontSize: 13, color: muted),
                          ),
                          if (user?.phone != null && user!.phone!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(user.phone!, style: TextStyle(fontSize: 12.5, color: muted)),
                          ],
                        ],
                      ),
                    ),
                    IconButton.filledTonal(
                      onPressed: () => _showEditProfileSheet(context, ref, user, s),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      tooltip: s.editProfile,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(height: 1),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    StatusBadge(
                      label: isAdmin ? s.admin : s.siteManager,
                      color: isAdmin ? primary : AppColors.amber,
                    ),
                    StatusBadge(label: s.liveSync, color: AppColors.success),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),

        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            s.workforceBilling,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: muted),
          ),
        ),
        LayoutBuilder(
          builder: (ctx, constraints) {
            final boxW = (constraints.maxWidth - 12) / 2;
            final tiles = <Widget>[
              SizedBox(
                width: boxW,
                child: _BoxyMenuCard(
                  icon: Icons.groups_outlined,
                  color: Colors.indigo,
                  title: s.employeesDirectory,
                  subtitle: s.t('Workers & wages', 'कर्मचारी और वेतन'),
                  onTap: () => context.push('/workers'),
                ),
              ),
              if (isAdmin) ...[
                SizedBox(
                  width: boxW,
                  child: _BoxyMenuCard(
                    icon: Icons.workspace_premium_outlined,
                    color: AppColors.amber,
                    title: s.experienceCerts,
                    subtitle: s.t('QR A4 certificates', 'QR प्रमाण पत्र'),
                    onTap: () => context.push('/certificates'),
                  ),
                ),
                SizedBox(
                  width: boxW,
                  child: _BoxyMenuCard(
                    icon: Icons.payments_outlined,
                    color: AppColors.primaryDark,
                    title: s.salarySlips,
                    subtitle: s.t('Monthly payroll', 'मासिक सैलरी स्लिप'),
                    onTap: () => context.push('/payroll'),
                  ),
                ),
                SizedBox(
                  width: boxW,
                  child: _BoxyMenuCard(
                    icon: Icons.manage_accounts_outlined,
                    color: AppColors.success,
                    title: s.userAccess,
                    subtitle: s.t('Roles & logins', 'रोल और लॉगिन'),
                    onTap: () => context.push('/user-access'),
                  ),
                ),
              ],
            ];
            return Wrap(spacing: 12, runSpacing: 12, children: tiles);
          },
        ),
        const SizedBox(height: 22),

        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            s.preferencesAccount,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: muted),
          ),
        ),
        // Boxy Preference Toggles
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.amber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.translate, size: 19, color: AppColors.amber),
                ),
                title: Text(s.appLanguage, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                subtitle: Text(s.isHi ? 'हिन्दी (Hindi)' : 'English', style: TextStyle(fontSize: 12.5, color: muted)),
                trailing: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'hi', label: Text('हिन्दी', style: TextStyle(fontSize: 11.5))),
                    ButtonSegment(value: 'en', label: Text('EN', style: TextStyle(fontSize: 11.5))),
                  ],
                  selected: {s.lang},
                  onSelectionChanged: (sel) {
                    if (sel.isNotEmpty) {
                      ref.read(localeProvider.notifier).setLocale(sel.first);
                    }
                  },
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined, size: 19, color: primary),
                ),
                title: Text(s.darkMode, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                value: isDark,
                onChanged: (_) => ref.read(themeModeProvider.notifier).toggle(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (ctx, constraints) {
            final boxW = (constraints.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: boxW,
                  child: _BoxyMenuCard(
                    icon: Icons.auto_stories_outlined,
                    color: AppColors.success,
                    title: s.appTour,
                    subtitle: s.appTourSub,
                    onTap: () {
                      context.go('/dashboard');
                      ref.read(inAppTourVisibleProvider.notifier).state = true;
                    },
                  ),
                ),
                SizedBox(
                  width: boxW,
                  child: _BoxyMenuCard(
                    icon: Icons.info_outline_rounded,
                    color: primary,
                    title: s.aboutApp,
                    subtitle: s.aboutAppSub,
                    onTap: () => context.push('/about'),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Card(
          child: InkWell(
            onTap: () => ref.read(authProvider.notifier).signOut(),
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.logout, size: 19, color: AppColors.danger),
                  const SizedBox(width: 8),
                  Text(
                    s.signOut,
                    style: const TextStyle(color: AppColors.danger, fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          '${AppConfig.companyName} • Mobile ERP ${AppConfig.appVersion}',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: muted),
        ),
      ],
    );
  }
}

class _BoxyMenuCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _BoxyMenuCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, size: 21, color: color),
                  ),
                  Icon(Icons.arrow_forward_ios_rounded, size: 14, color: muted),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: muted, height: 1.3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
