import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/industrial_widgets.dart';
import '../auth/auth_provider.dart';

class UserAccessScreen extends ConsumerStatefulWidget {
  const UserAccessScreen({super.key});

  @override
  ConsumerState<UserAccessScreen> createState() => _UserAccessScreenState();
}

class _UserAccessScreenState extends ConsumerState<UserAccessScreen> {
  bool _loading = true;
  String? _error;
  List<dynamic> _users = [];
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      final data = await api.get('/api/users');
      if (!mounted) return;
      setState(() {
        _users = (data as List?) ?? [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _showGrantAccessSheet(AppStrings s) {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    String selectedRole = 'SITE_MANAGER';
    bool obscure = true;
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  s.grantLoginAccess,
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: '${s.fullName} *',
                    prefixIcon: const Icon(Icons.person_outline, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: '${s.emailLabel} *',
                    hintText: s.enterEmail,
                    prefixIcon: const Icon(Icons.email_outlined, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passwordCtrl,
                  obscureText: obscure,
                  decoration: InputDecoration(
                    labelText: '${s.passwordLabel} *',
                    hintText: s.enterPassword,
                    prefixIcon: const Icon(Icons.lock_outline, size: 19),
                    suffixIcon: IconButton(
                      icon: Icon(obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 19),
                      onPressed: () => setSheet(() => obscure = !obscure),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: s.phone,
                    prefixIcon: const Icon(Icons.phone_outlined, size: 19),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  s.selectRole,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: 'SITE_MANAGER',
                      label: Text(s.siteManager, style: const TextStyle(fontSize: 12)),
                      icon: const Icon(Icons.engineering_outlined, size: 16),
                    ),
                    ButtonSegment(
                      value: 'ADMIN',
                      label: Text(s.admin, style: const TextStyle(fontSize: 12)),
                      icon: const Icon(Icons.admin_panel_settings_outlined, size: 16),
                    ),
                  ],
                  selected: {selectedRole},
                  onSelectionChanged: (sel) {
                    if (sel.isNotEmpty) setSheet(() => selectedRole = sel.first);
                  },
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final messenger = ScaffoldMessenger.of(context);
                          if (nameCtrl.text.trim().isEmpty ||
                              !emailCtrl.text.contains('@') ||
                              passwordCtrl.text.length < 6) {
                            messenger.showSnackBar(
                              SnackBar(content: Text('${s.enterValidEmail} / ${s.minPassword}')),
                            );
                            return;
                          }
                          setSheet(() => saving = true);
                          try {
                            final currentUser = ref.read(authProvider).user;
                            final res = await ref.read(apiClientProvider).post('/api/users', data: {
                              'name': nameCtrl.text.trim(),
                              'email': emailCtrl.text.trim().toLowerCase(),
                              'password': passwordCtrl.text,
                              'phone': phoneCtrl.text.trim(),
                              'role': selectedRole,
                              if (currentUser != null) 'createdById': currentUser.id,
                            });
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            final needsConfirm = res is Map && res['confirmationRequired'] == true;
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  needsConfirm
                                      ? '${s.accessGranted} (${s.t('Verify email if Supabase confirm-email is enabled', 'यदि ईमेल वेरिफिकेशन चालू है तो ईमेल कन्फर्म करें')})'
                                      : s.accessGranted,
                                ),
                              ),
                            );
                            _load();
                          } catch (e) {
                            setSheet(() => saving = false);
                            messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                          }
                        },
                  child: saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(s.grantAccess),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _toggleStatus(Map<String, dynamic> user) async {
    final currentStatus = (user['status'] ?? 'ACTIVE').toString();
    final nextStatus = currentStatus == 'ACTIVE' ? 'INACTIVE' : 'ACTIVE';
    try {
      await ref.read(apiClientProvider).patch('/api/users/${user['id']}', data: {'status': nextStatus});
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  void _showSetPasswordSheet(Map<String, dynamic> user, AppStrings s) {
    final passCtrl = TextEditingController();
    bool obscure = true;
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.t('Set / Reset Password', 'नया पासवर्ड सेट करें'),
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                '${user['name']} (${user['email']})',
                style: TextStyle(fontSize: 12.5, color: Theme.of(ctx).hintColor),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: passCtrl,
                obscureText: obscure,
                decoration: InputDecoration(
                  labelText: '${s.passwordLabel} *',
                  hintText: s.enterPassword,
                  prefixIcon: const Icon(Icons.lock_outline, size: 19),
                  suffixIcon: IconButton(
                    icon: Icon(obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 19),
                    onPressed: () => setSheet(() => obscure = !obscure),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        final messenger = ScaffoldMessenger.of(context);
                        if (passCtrl.text.length < 6) {
                          messenger.showSnackBar(SnackBar(content: Text(s.minPassword)));
                          return;
                        }
                        setSheet(() => saving = true);
                        try {
                          await ref.read(apiClientProvider).post('/api/users', data: {
                            'name': (user['name'] ?? 'User').toString(),
                            'email': (user['email'] ?? '').toString(),
                            'password': passCtrl.text,
                            'phone': (user['phone'] ?? '').toString(),
                            'role': (user['role'] ?? 'SITE_MANAGER').toString(),
                          });
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          messenger.showSnackBar(
                            SnackBar(content: Text(s.t('Password updated! User can log in now.', 'पासवर्ड अपडेट हो गया! यूज़र अब लॉगिन कर सकते हैं।'))),
                          );
                          _load();
                        } catch (e) {
                          setSheet(() => saving = false);
                          messenger.showSnackBar(SnackBar(content: Text(e.toString())));
                        }
                      },
                child: saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(s.save),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleRole(Map<String, dynamic> user) async {
    final currentRole = (user['role'] ?? 'SITE_MANAGER').toString();
    final nextRole = currentRole == 'ADMIN' ? 'SITE_MANAGER' : 'ADMIN';
    try {
      await ref.read(apiClientProvider).patch('/api/users/${user['id']}', data: {'role': nextRole});
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _deleteUser(Map<String, dynamic> user, AppStrings s) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.removeUser),
        content: Text('${s.removeUserConfirm}\n\n${user['name']} (${user['email']})'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.remove),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(apiClientProvider).delete('/api/users/${user['id']}');
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(ref.watch(localeProvider));
    final currentUserId = ref.watch(authProvider).user?.id;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final primary = isDark ? AppColors.primaryDark : AppColors.primaryLight;

    final filtered = _users.where((u) {
      if (_search.isEmpty) return true;
      final q = _search.toLowerCase();
      final name = (u['name'] ?? '').toString().toLowerCase();
      final email = (u['email'] ?? '').toString().toLowerCase();
      return name.contains(q) || email.contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(s.userAccess),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton.icon(
              onPressed: () => _showGrantAccessSheet(s),
              icon: const Icon(Icons.person_add_outlined, size: 17),
              label: Text(s.grantAccess, style: const TextStyle(fontSize: 12.5)),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                hintText: s.searchUsers,
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? EmptyStateView(
                        icon: Icons.error_outline,
                        title: s.retry,
                        subtitle: _error!,
                        action: FilledButton(onPressed: _load, child: Text(s.retry)),
                      )
                    : filtered.isEmpty
                        ? EmptyStateView(
                            icon: Icons.manage_accounts_outlined,
                            title: s.userAccess,
                            subtitle: s.userAccessSub,
                          )
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 10),
                              itemBuilder: (ctx, i) {
                                final u = Map<String, dynamic>.from(filtered[i] as Map);
                                final isSelf = u['id']?.toString() == currentUserId;
                                final isAdminRole = u['role'] == 'ADMIN';
                                final isActive = u['status'] != 'INACTIVE';

                                return Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            CircleAvatar(
                                              radius: 20,
                                              backgroundColor: (isAdminRole ? primary : AppColors.amber)
                                                  .withValues(alpha: 0.14),
                                              child: Text(
                                                (u['name'] ?? 'U').toString().substring(0, 1).toUpperCase(),
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  color: isAdminRole ? primary : AppColors.amber,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    (u['name'] ?? '').toString(),
                                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    (u['email'] ?? '').toString(),
                                                    style: TextStyle(fontSize: 12.5, color: muted),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            StatusBadge(
                                              label: isActive ? s.activeStatus : s.inactiveStatus,
                                              color: isActive ? AppColors.success : AppColors.danger,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        const Divider(height: 1),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            StatusBadge(
                                              label: isAdminRole ? s.admin : s.siteManager,
                                              color: isAdminRole ? primary : AppColors.amber,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Wrap(
                                                alignment: WrapAlignment.end,
                                                crossAxisAlignment: WrapCrossAlignment.center,
                                                spacing: 2,
                                                children: [
                                                  IconButton(
                                                    onPressed: () => _showSetPasswordSheet(u, s),
                                                    icon: Icon(Icons.key_outlined, size: 19, color: primary),
                                                    tooltip: s.t('Set Password', 'पासवर्ड बदलें'),
                                                    visualDensity: VisualDensity.compact,
                                                  ),
                                                  if (!isSelf) ...[
                                                    TextButton(
                                                      onPressed: () => _toggleRole(u),
                                                      style: TextButton.styleFrom(
                                                        padding: const EdgeInsets.symmetric(horizontal: 8),
                                                        visualDensity: VisualDensity.compact,
                                                      ),
                                                      child: Text(
                                                        isAdminRole ? s.siteManager : s.admin,
                                                        style: const TextStyle(fontSize: 12),
                                                      ),
                                                    ),
                                                    TextButton(
                                                      onPressed: () => _toggleStatus(u),
                                                      style: TextButton.styleFrom(
                                                        padding: const EdgeInsets.symmetric(horizontal: 8),
                                                        visualDensity: VisualDensity.compact,
                                                      ),
                                                      child: Text(
                                                        isActive ? s.inactiveStatus : s.activeStatus,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          color: isActive ? AppColors.amber : AppColors.success,
                                                        ),
                                                      ),
                                                    ),
                                                    IconButton(
                                                      onPressed: () => _deleteUser(u, s),
                                                      icon: const Icon(Icons.delete_outline, size: 19, color: AppColors.danger),
                                                      tooltip: s.removeUser,
                                                      visualDensity: VisualDensity.compact,
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}
