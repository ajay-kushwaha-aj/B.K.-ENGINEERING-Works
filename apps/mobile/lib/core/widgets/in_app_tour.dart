import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';

final inAppTourVisibleProvider = StateProvider<bool>((ref) => false);

class _TourStepData {
  final int navIndex;
  final String imagePath;
  final IconData icon;
  final Color accent;
  final String title;
  final String description;

  const _TourStepData({
    required this.navIndex,
    required this.imagePath,
    required this.icon,
    required this.accent,
    required this.title,
    required this.description,
  });
}

class InAppTourOverlay extends StatefulWidget {
  final GlobalKey navBarKey;
  final AppStrings strings;
  final bool isAdmin;
  final VoidCallback onFinishOrSkip;

  const InAppTourOverlay({
    super.key,
    required this.navBarKey,
    required this.strings,
    this.isAdmin = true,
    required this.onFinishOrSkip,
  });

  @override
  State<InAppTourOverlay> createState() => _InAppTourOverlayState();
}

class _InAppTourOverlayState extends State<InAppTourOverlay> {
  int _step = 0;

  List<_TourStepData> _steps(AppStrings s) => [
        _TourStepData(
          navIndex: 0,
          imagePath: 'assets/images/onboarding_ops.jpg',
          icon: Icons.home_outlined,
          accent: AppColors.primaryDark,
          title: s.tour1Title,
          description: s.tour1Desc,
        ),
        _TourStepData(
          navIndex: 1,
          imagePath: 'assets/images/onboarding_attendance.jpg',
          icon: Icons.how_to_reg_outlined,
          accent: AppColors.success,
          title: s.tour2Title,
          description: s.tour2Desc,
        ),
        if (widget.isAdmin)
          _TourStepData(
            navIndex: 2,
            imagePath: 'assets/images/onboarding_payroll.jpg',
            icon: Icons.receipt_long_outlined,
            accent: AppColors.amber,
            title: s.tour3Title,
            description: s.tour3Desc,
          ),
        _TourStepData(
          navIndex: widget.isAdmin ? 3 : 2,
          imagePath: 'assets/images/onboarding_ops.jpg',
          icon: Icons.engineering_outlined,
          accent: AppColors.primaryLight,
          title: s.tour4Title,
          description: s.tour4Desc,
        ),
        _TourStepData(
          navIndex: widget.isAdmin ? 4 : 3,
          imagePath: 'assets/images/onboarding_payroll.jpg',
          icon: Icons.manage_accounts_outlined,
          accent: AppColors.success,
          title: s.tour5Title,
          description: s.tour5Desc,
        ),
      ];

  Rect? _getTargetRect(int navIndex, int totalTabs) {
    final ctx = widget.navBarKey.currentContext;
    if (ctx == null) return null;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final offset = box.localToGlobal(Offset.zero);
    final tabW = box.size.width / totalTabs;
    return Rect.fromLTWH(
      offset.dx + (tabW * navIndex) + 4,
      offset.dy + 4,
      tabW - 8,
      box.size.height - 8,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final steps = _steps(s);
    final current = steps[_step];
    final isLast = _step == steps.length - 1;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final targetRect = _getTargetRect(current.navIndex, steps.length);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final bottomOffset = (targetRect != null ? (MediaQuery.sizeOf(context).height - targetRect.top) + 14 : 96.0 + bottomInset);

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          // Dimmed overlay with spotlight cutout on the active tab
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {}, // Block background accidental taps while tour is open
              child: CustomPaint(
                painter: _SpotlightPainter(
                  holeRect: targetRect,
                  accent: current.accent,
                ),
              ),
            ),
          ),

          // Floating Interactive Tour Card anchored cleanly above bottom navigation
          Positioned(
            left: 16,
            right: 16,
            bottom: bottomOffset,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: current.accent.withValues(alpha: 0.45), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: current.accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          s.tourStep(_step + 1, steps.length),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: current.accent,
                          ),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: widget.onFinishOrSkip,
                        icon: Icon(Icons.close, size: 20, color: muted),
                        tooltip: s.skip,
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          current.imagePath,
                          width: 62,
                          height: 62,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            width: 62,
                            height: 62,
                            color: current.accent.withValues(alpha: 0.15),
                            child: Icon(current.icon, size: 28, color: current.accent),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              current.title,
                              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              current.description,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.4,
                                color: isDark ? Colors.white70 : muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      TextButton(
                        onPressed: widget.onFinishOrSkip,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          visualDensity: VisualDensity.compact,
                        ),
                        child: Text(s.skip, style: TextStyle(color: muted, fontWeight: FontWeight.w600)),
                      ),
                      const Spacer(),
                      if (_step > 0) ...[
                        OutlinedButton(
                          onPressed: () => setState(() => _step--),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: Text(s.tourBack),
                        ),
                        const SizedBox(width: 8),
                      ],
                      FilledButton(
                        onPressed: () {
                          if (isLast) {
                            widget.onFinishOrSkip();
                          } else {
                            setState(() => _step++);
                          }
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: current.accent,
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: Text(isLast ? s.tourDone : s.next),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  final Rect? holeRect;
  final Color accent;

  _SpotlightPainter({required this.holeRect, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    if (holeRect != null) {
      final rrect = RRect.fromRectAndRadius(holeRect!, const Radius.circular(14));
      final combined = Path.combine(PathOperation.difference, full, Path()..addRRect(rrect));
      canvas.drawPath(combined, Paint()..color = Colors.black.withValues(alpha: 0.72));

      canvas.drawRRect(
        rrect,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    } else {
      canvas.drawPath(full, Paint()..color = Colors.black.withValues(alpha: 0.72));
    }
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) =>
      oldDelegate.holeRect != holeRect || oldDelegate.accent != accent;
}
