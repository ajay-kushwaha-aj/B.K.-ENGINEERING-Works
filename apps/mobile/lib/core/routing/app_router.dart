import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/attendance/attendance_screen.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/auth/login_screen.dart';
import '../../features/certificates/certificates_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/invoices/create_invoice_screen.dart';
import '../../features/invoices/invoices_screen.dart';
import '../../features/more/about_app_screen.dart';
import '../../features/more/more_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/onboarding/splash_screen.dart';
import '../../features/ops/ops_screen.dart';
import '../../features/payroll/salary_slips_screen.dart';
import '../../features/sites/site_detail_screen.dart';
import '../../features/users/user_access_screen.dart';
import '../../features/workers/worker_detail_screen.dart';
import '../../features/workers/workers_screen.dart';
import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';
import '../widgets/in_app_tour.dart';

class _RouterAuthNotifier extends ChangeNotifier {
  final Ref _ref;
  late final ProviderSubscription<AuthState> _sub;

  _RouterAuthNotifier(this._ref) {
    _sub = _ref.listen<AuthState>(authProvider, (prev, next) {
      if (prev?.isAuthenticated != next.isAuthenticated ||
          prev?.isLoading != next.isLoading) {
        notifyListeners();
      }
    });
  }

  @override
  void dispose() {
    _sub.close();
    super.dispose();
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final notifier = _RouterAuthNotifier(ref);
  ref.onDispose(notifier.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: notifier,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final loc = state.matchedLocation;
      if (loc == '/splash' || loc == '/onboarding') return null;
      if (auth.isLoading) return null;
      final loggingIn = loc == '/login';
      if (!auth.isAuthenticated && !loggingIn) return '/login';
      if (auth.isAuthenticated && loggingIn) return '/dashboard';
      if (auth.isAuthenticated && !(auth.user?.isAdmin ?? false)) {
        if (loc.startsWith('/invoices') ||
            loc.startsWith('/payroll') ||
            loc.startsWith('/certificates') ||
            loc.startsWith('/user-access')) {
          return '/dashboard';
        }
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => _MainShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/dashboard', builder: (_, _) => const DashboardScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/attendance', builder: (_, _) => const AttendanceScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/invoices', builder: (_, _) => const InvoicesScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/ops', builder: (_, _) => const OpsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/more', builder: (_, _) => const MoreScreen()),
          ]),
        ],
      ),
      GoRoute(path: '/workers', builder: (_, _) => const WorkersScreen()),
      GoRoute(
        path: '/worker-detail',
        builder: (context, state) {
          final w = (state.extra as Map<String, dynamic>?) ?? {};
          return WorkerDetailScreen(worker: w);
        },
      ),
      GoRoute(path: '/certificates', builder: (_, _) => const CertificatesScreen()),
      GoRoute(path: '/payroll', builder: (_, _) => const SalarySlipsScreen()),
      GoRoute(path: '/invoices/create', builder: (_, _) => const CreateInvoiceScreen()),
      GoRoute(path: '/user-access', builder: (_, _) => const UserAccessScreen()),
      GoRoute(path: '/about', builder: (_, _) => const AboutAppScreen()),
      GoRoute(
        path: '/site-detail',
        builder: (context, state) {
          final st = (state.extra as Map<String, dynamic>?) ?? {};
          return SiteDetailScreen(site: st);
        },
      ),
    ],
  );
});

class _MainShell extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;

  const _MainShell({required this.navigationShell});

  @override
  ConsumerState<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<_MainShell> {
  final List<int> _tabHistory = [0];
  final GlobalKey _navBarKey = GlobalKey();
  DateTime? _lastBackPress;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkFirstInstallTour());
  }

  Future<void> _checkFirstInstallTour() async {
    final prefs = await SharedPreferences.getInstance();
    final done = prefs.getBool('bk_in_app_tour_done') ?? false;
    if (!done && mounted) {
      ref.read(inAppTourVisibleProvider.notifier).state = true;
    }
  }

  Future<void> _dismissTour() async {
    ref.read(inAppTourVisibleProvider.notifier).state = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('bk_in_app_tour_done', true);
  }

  String _title(AppStrings s) {
    switch (widget.navigationShell.currentIndex) {
      case 1:
        return s.titleAttendance;
      case 2:
        return s.titleInvoices;
      case 3:
        return s.titleOps;
      case 4:
        return s.titleMore;
      default:
        return s.appTitle;
    }
  }

  void _onSelectTab(int visualIdx, bool isAdmin) {
    final targetBranch = isAdmin
        ? visualIdx
        : (visualIdx >= 2 ? visualIdx + 1 : visualIdx);
    if (targetBranch != widget.navigationShell.currentIndex) {
      setState(() {
        _tabHistory.remove(targetBranch);
        _tabHistory.add(targetBranch);
      });
    }
    widget.navigationShell.goBranch(
      targetBranch,
      initialLocation: targetBranch == widget.navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAdmin = ref.watch(authProvider).user?.isAdmin ?? false;
    final s = AppStrings(ref.watch(localeProvider));
    final showTour = ref.watch(inAppTourVisibleProvider);
    final branchIndex = widget.navigationShell.currentIndex;
    final selectedNavIndex = isAdmin
        ? branchIndex
        : (branchIndex >= 3 ? branchIndex - 1 : (branchIndex == 2 ? 0 : branchIndex));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;

        if (showTour) {
          _dismissTour();
          return;
        }

        // 1. If a dialog/sheet or pushed route can pop, pop it first
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
          return;
        }

        // 2. Walk back through visited bottom-nav tabs
        if (_tabHistory.length > 1) {
          setState(() {
            _tabHistory.removeLast();
          });
          final prevTab = _tabHistory.last;
          widget.navigationShell.goBranch(prevTab);
          return;
        }

        // 3. If not on Home tab, go to Home tab
        if (widget.navigationShell.currentIndex != 0) {
          setState(() {
            _tabHistory
              ..clear()
              ..add(0);
          });
          widget.navigationShell.goBranch(0);
          return;
        }

        // 4. Double-back-to-exit on Home tab so accidental back never exits app
        final now = DateTime.now();
        if (_lastBackPress == null || now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
          _lastBackPress = now;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(s.pressBackAgain),
              duration: const Duration(seconds: 2),
            ),
          );
          return;
        }
        SystemNavigator.pop();
      },
      child: Stack(
        children: [
          Scaffold(
            appBar: AppBar(title: Text(_title(s))),
            body: widget.navigationShell,
            bottomNavigationBar: Container(
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkNav : AppColors.lightCard,
                border: Border(
                  top: BorderSide(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    width: 1,
                  ),
                ),
              ),
              child: NavigationBar(
                key: _navBarKey,
                selectedIndex: selectedNavIndex.clamp(0, isAdmin ? 4 : 3),
                onDestinationSelected: (idx) => _onSelectTab(idx, isAdmin),
                destinations: [
                  NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: s.navHome),
                  NavigationDestination(icon: const Icon(Icons.how_to_reg_outlined), selectedIcon: const Icon(Icons.how_to_reg), label: s.navAttendance),
                  if (isAdmin)
                    NavigationDestination(icon: const Icon(Icons.receipt_long_outlined), selectedIcon: const Icon(Icons.receipt_long), label: s.navInvoices),
                  NavigationDestination(icon: const Icon(Icons.engineering_outlined), selectedIcon: const Icon(Icons.engineering), label: s.navOps),
                  NavigationDestination(icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person), label: s.navMore),
                ],
              ),
            ),
          ),
          if (showTour)
            InAppTourOverlay(
              navBarKey: _navBarKey,
              strings: s,
              isAdmin: isAdmin,
              onFinishOrSkip: _dismissTour,
            ),
        ],
      ),
    );
  }
}
