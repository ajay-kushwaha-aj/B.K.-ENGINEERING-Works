import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/app_config.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/industrial_widgets.dart';
import '../auth/auth_provider.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  void _showEditProfileSheet(BuildContext context, WidgetRef ref, UserProfile? user) {
    if (user == null) return;
    final nameCtrl = TextEditingController(text: user.name);
    final phoneCtrl = TextEditingController(text: user.phone ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Edit Profile', style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
            const SizedBox(height: 12),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone Number'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                try {
                  await Supabase.instance.client.from('User').update({
                    'name': nameCtrl.text.trim(),
                    'phone': phoneCtrl.text.trim(),
                    'updatedAt': DateTime.now().toIso8601String(),
                  }).eq('id', user.id);
                  await ref.read(authProvider.notifier).refreshProfile(user.email);
                  if (ctx.mounted) Navigator.pop(ctx);
                  messenger.showSnackBar(const SnackBar(content: Text('Profile updated')));
                } catch (e) {
                  if (ctx.mounted) {
                    messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                }
              },
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final s = AppStrings(ref.watch(localeProvider));
    final isAdmin = user?.isAdmin ?? true;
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
                      onPressed: () => _showEditProfileSheet(context, ref, user),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      tooltip: 'Edit Profile',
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
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            s.workforceBilling,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: muted),
          ),
        ),
        Card(
          child: Column(
            children: [
              _MenuTile(
                icon: Icons.groups_outlined,
                color: Colors.indigo,
                title: s.employeesDirectory,
                subtitle: s.t('Manage workers, wages & status', 'कर्मचारी, वेतन और स्थिति प्रबंधित करें'),
                onTap: () => context.push('/workers'),
              ),
              const Divider(height: 1),
              _MenuTile(
                icon: Icons.workspace_premium_outlined,
                color: AppColors.amber,
                title: s.experienceCerts,
                subtitle: s.t('Issue QR-verified A4 certificates', 'QR सत्यापित A4 प्रमाण पत्र बनाएँ'),
                onTap: () => context.push('/certificates'),
              ),
              if (isAdmin) ...[
                const Divider(height: 1),
                _MenuTile(
                  icon: Icons.payments_outlined,
                  color: AppColors.primaryDark,
                  title: s.salarySlips,
                  subtitle: s.t('Generate monthly slips & mark paid', 'मासिक सैलरी स्लिप बनाएँ और भुगतान दर्ज करें'),
                  onTap: () => context.push('/payroll'),
                ),
                const Divider(height: 1),
                _MenuTile(
                  icon: Icons.manage_accounts_outlined,
                  color: AppColors.success,
                  title: s.userAccess,
                  subtitle: s.userAccessSub,
                  onTap: () => context.push('/user-access'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),

        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            s.preferencesAccount,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: muted),
          ),
        ),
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
              const Divider(height: 1),
              _MenuTile(
                icon: Icons.auto_stories_outlined,
                color: AppColors.success,
                title: s.appTour,
                subtitle: s.appTourSub,
                onTap: () => context.push('/onboarding'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.logout, size: 19, color: AppColors.danger),
                ),
                title: Text(
                  s.signOut,
                  style: const TextStyle(color: AppColors.danger, fontSize: 15, fontWeight: FontWeight.w600),
                ),
                onTap: () => ref.read(authProvider.notifier).signOut(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text(
          '${AppConfig.companyName} • Mobile ERP v1.0',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: muted),
        ),
      ],
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuTile({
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

    return ListTile(
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 19, color: color),
      ),
      title: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle, style: TextStyle(fontSize: 12.5, color: muted)),
      trailing: Icon(Icons.chevron_right, color: muted),
      onTap: onTap,
    );
  }
}
