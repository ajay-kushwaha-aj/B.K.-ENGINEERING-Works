import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../auth/auth_provider.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageCtrl = PageController();
  int _page = 0;

  List<_OnboardingSlide> _getSlides(AppStrings s) => [
        _OnboardingSlide(
          imagePath: 'assets/images/onboarding_attendance.jpg',
          icon: Icons.how_to_reg_outlined,
          accent: AppColors.success,
          tag: s.ob1Tag,
          title: s.ob1Title,
          subtitle: s.ob1Sub,
        ),
        _OnboardingSlide(
          imagePath: 'assets/images/onboarding_payroll.jpg',
          icon: Icons.workspace_premium_outlined,
          accent: AppColors.amber,
          tag: s.ob2Tag,
          title: s.ob2Title,
          subtitle: s.ob2Sub,
        ),
        _OnboardingSlide(
          imagePath: 'assets/images/onboarding_ops.jpg',
          icon: Icons.engineering_outlined,
          accent: AppColors.primaryDark,
          tag: s.ob3Tag,
          title: s.ob3Title,
          subtitle: s.ob3Sub,
        ),
      ];

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('bk_onboarding_done', true);
    if (!mounted) return;
    final auth = ref.read(authProvider);
    context.go(auth.isAuthenticated ? '/dashboard' : '/login');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final s = AppStrings(ref.watch(localeProvider));
    final slides = _getSlides(s);
    final isLast = _page == slides.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar with Logo, Language Toggle & Skip
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                            ),
                          ),
                          child: ClipOval(
                            child: Image.asset('assets/logo.png', fit: BoxFit.contain),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            s.appTitle,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        onPressed: () => ref.read(localeProvider.notifier).toggle(),
                        child: Text(s.isHi ? 'EN' : 'हिन्दी', style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      TextButton.icon(
                        onPressed: _finish,
                        icon: const Icon(Icons.close, size: 16),
                        label: Text(s.skip),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Slides
            Expanded(
              child: PageView.builder(
                controller: _pageCtrl,
                itemCount: slides.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (ctx, i) {
                  final sl = slides[i];
                  final imgSize = (MediaQuery.sizeOf(ctx).width * 0.62).clamp(190.0, 260.0);
                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 8),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: imgSize,
                            height: imgSize,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(
                                color: sl.accent.withValues(alpha: 0.28),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                                  blurRadius: 24,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(26.5),
                              child: Image.asset(
                                sl.imagePath,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  color: sl.accent.withValues(alpha: 0.12),
                                  child: Icon(sl.icon, size: 64, color: sl.accent),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: sl.accent.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            sl.tag,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: sl.accent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          sl.title,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          sl.subtitle,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: muted,
                                height: 1.5,
                              ),
                        ),
                      ],
                    ),
                    ),
                  );
                },
              ),
            ),

            // Indicators & Primary Action
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      slides.length,
                      (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: _page == i ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _page == i
                              ? (isDark ? AppColors.primaryDark : AppColors.primaryLight)
                              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () {
                      if (isLast) {
                        _finish();
                      } else {
                        _pageCtrl.nextPage(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                        );
                      }
                    },
                    child: Text(isLast ? s.getStarted : s.next),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingSlide {
  final String imagePath;
  final IconData icon;
  final Color accent;
  final String tag;
  final String title;
  final String subtitle;

  const _OnboardingSlide({
    required this.imagePath,
    required this.icon,
    required this.accent,
    required this.tag,
    required this.title,
    required this.subtitle,
  });
}
