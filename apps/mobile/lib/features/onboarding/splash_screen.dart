import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../auth/auth_provider.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with TickerProviderStateMixin {
  late AnimationController _introCtrl;
  late AnimationController _shrinkCtrl;
  late Animation<double> _introFade;
  late Animation<double> _introScale;
  late Animation<double> _shrinkScale;
  late Animation<Offset> _glideUp;
  late Animation<double> _textFade;

  @override
  void initState() {
    super.initState();
    // Phase 1: Large Logo Reveal
    _introCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
    _introFade = CurvedAnimation(parent: _introCtrl, curve: Curves.easeOut);
    _introScale = Tween<double>(begin: 0.82, end: 1.0).animate(
      CurvedAnimation(parent: _introCtrl, curve: Curves.easeOutBack),
    );

    // Phase 2: Shrink & Glide Up smoothly into Onboarding / App
    _shrinkCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 550));
    _shrinkScale = Tween<double>(begin: 1.0, end: 0.42).animate(
      CurvedAnimation(parent: _shrinkCtrl, curve: Curves.easeInOutCubic),
    );
    _glideUp = Tween<Offset>(begin: Offset.zero, end: const Offset(0, -1.35)).animate(
      CurvedAnimation(parent: _shrinkCtrl, curve: Curves.easeInOutCubic),
    );
    _textFade = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _shrinkCtrl, curve: const Interval(0.0, 0.5, curve: Curves.easeOut)),
    );

    _runSequence();
  }

  Future<void> _runSequence() async {
    await _introCtrl.forward();
    await Future.delayed(const Duration(milliseconds: 850));
    if (!mounted) return;
    await _shrinkCtrl.forward();
    if (!mounted) return;

    final prefs = await SharedPreferences.getInstance();
    final onboardingDone = prefs.getBool('bk_onboarding_done') ?? false;
    final auth = ref.read(authProvider);

    if (!mounted) return;
    if (!onboardingDone) {
      context.go('/onboarding');
    } else if (auth.isAuthenticated) {
      context.go('/dashboard');
    } else {
      context.go('/login');
    }
  }

  @override
  void dispose() {
    _introCtrl.dispose();
    _shrinkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return Scaffold(
      body: SafeArea(
        child: FadeTransition(
          opacity: _introFade,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Spacer(),
                  SlideTransition(
                    position: _glideUp,
                    child: ScaleTransition(
                      scale: _introScale,
                      child: ScaleTransition(
                        scale: _shrinkScale,
                        child: Container(
                          width: 184,
                          height: 184,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 28,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: ClipOval(
                            child: Image.asset(
                              'assets/logo.png',
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.engineering,
                                size: 72,
                                color: AppColors.primaryLight,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 26),
                  FadeTransition(
                    opacity: _textFade,
                    child: Column(
                      children: [
                        Text(
                          AppConfig.companyName,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          AppConfig.companyTagline,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: AppColors.amber,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  FadeTransition(
                    opacity: _textFade,
                    child: Column(
                      children: [
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: isDark ? AppColors.primaryDark : AppColors.primaryLight,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Loading B.K. Engineering ERP...',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
