import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shimmer/shimmer.dart';

class KomSkeleton extends StatelessWidget {
  const KomSkeleton({
    super.key,
    this.width = double.infinity,
    this.height = 16,
    this.borderRadius = AppRadii.chipRadius,
  });

  final double width;
  final double height;
  final BorderRadiusGeometry borderRadius;

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.hudPanelDark,
      highlightColor: AppColors.hudPanelElevated,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: AppColors.hudPanelDark,
          borderRadius: borderRadius,
        ),
      ),
    );
  }
}

/// Sleek Arab Empire golden loading crest capsule replacing bulky skeleton cards.
class KomLoadingCrest extends StatelessWidget {
  const KomLoadingCrest({
    this.label,
    super.key,
  });

  final String? label;

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final String text =
        label ?? (isArabic ? 'جارٍ التحميل...' : 'Loading...');
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        decoration: BoxDecoration(
          color: const Color(0xE6080E1A),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.goldPrimary.withValues(alpha: 0.65),
            width: 1.2,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.55),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
            BoxShadow(
              color: AppColors.goldPrimary.withValues(alpha: 0.14),
              blurRadius: 16,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: 44,
              height: 44,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.6,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.goldBright,
                      ),
                      backgroundColor:
                          AppColors.goldPrimary.withValues(alpha: 0.18),
                    ),
                  ),
                  const Icon(
                    LucideIcons.crown,
                    size: 19,
                    color: AppColors.goldBright,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              text,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.goldBright,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Legacy alias retained for backwards compatibility; renders a single sleek
/// [KomLoadingCrest] instead of bulky grey shimmer rectangles.
class KomSkeletonCard extends StatelessWidget {
  const KomSkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const KomLoadingCrest();
  }
}
