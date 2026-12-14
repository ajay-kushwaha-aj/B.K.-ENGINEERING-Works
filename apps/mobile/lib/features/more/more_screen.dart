import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/app_config.dart';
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
                      label: isAdmin ? 'Administrator' : 'Site Manager',
                      color: isAdmin ? primary : AppColors.amber,
                    ),
                    const StatusBadge(label: 'Cloud Synced', color: AppColors.success),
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
            'Workforce & Billing',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: muted),
          ),
        ),
        Card(
          child: Column(
            children: [
              _MenuTile(
                icon: Icons.groups_outlined,
                color: Colors.indigo,
                title: 'Employees Directory',
                subtitle: 'Manage workers, wages & status',
                onTap: () => context.push('/workers'),
              ),
              const Divider(height: 1),
              _MenuTile(
                icon: Icons.workspace_premium_outlined,
                color: AppColors.amber,
                title: 'Experience Certificates',
                subtitle: 'Issue QR-verified A4 certificates',
                onTap: () => context.push('/certificates'),
              ),
              if (isAdmin) ...[
                const Divider(height: 1),
                _MenuTile(
                  icon: Icons.payments_outlined,
                  color: AppColors.primaryDark,
                  title: 'Salary Slips & Payroll',
                  subtitle: 'Generate monthly slips & mark paid',
                  onTap: () => context.push('/payroll'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),

        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'Preferences & Account',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: muted),
          ),
        ),
        Card(
          child: Column(
            children: [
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
                title: const Text('Dark Mode', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                value: isDark,
                onChanged: (_) => ref.read(themeModeProvider.notifier).toggle(),
              ),
              const Divider(height: 1),
              _MenuTile(
                icon: Icons.auto_stories_outlined,
                color: AppColors.success,
                title: 'App Tour & Onboarding',
                subtitle: 'View feature walkthrough',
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
                title: const Text(
                  'Sign Out',
                  style: TextStyle(color: AppColors.danger, fontSize: 15, fontWeight: FontWeight.w600),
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
