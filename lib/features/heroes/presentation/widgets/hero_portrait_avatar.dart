import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/features/heroes/domain/hero_catalog.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class HeroPortraitAvatar extends StatelessWidget {
  const HeroPortraitAvatar({
    required this.heroKey,
    this.size = 48,
    this.isCircular = true,
    this.isLocked = false,
    this.borderColor,
    this.borderWidth = 1.6,
    this.zoomScale = 1.45,
    super.key,
  });

  final String heroKey;
  final double size;
  final bool isCircular;
  final bool isLocked;
  final Color? borderColor;
  final double borderWidth;
  final double zoomScale;

  @override
  Widget build(BuildContext context) {
    final HeroDefinition def = HeroCatalog.byKey(heroKey);
    final Color ringColor = borderColor ??
        (isLocked
            ? AppColors.borderGoldDark.withValues(alpha: 0.45)
            : def.accentColor);
    final BorderRadius borderRadius = BorderRadius.circular(size * 0.22);

    Widget imageLayer = Transform.scale(
      scale: zoomScale,
      alignment: const Alignment(0, -0.76),
      child: Image.asset(
        def.assetPath,
        fit: BoxFit.cover,
        alignment: const Alignment(0, -0.62),
        filterQuality: FilterQuality.medium,
        errorBuilder: (BuildContext _, Object _, StackTrace? _) => Container(
          color: AppColors.hudPanelDark,
          alignment: Alignment.center,
          child: Icon(
            def.icon,
            size: size * 0.48,
            color: ringColor,
          ),
        ),
      ),
    );

    if (isLocked) {
      imageLayer = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.35, 0.35, 0.15, 0, 0,
          0.25, 0.35, 0.15, 0, 0,
          0.20, 0.25, 0.30, 0, 0,
          0,    0,    0,    1, 0,
        ]),
        child: imageLayer,
      );
    }

    final Widget clipped = isCircular
        ? ClipOval(child: imageLayer)
        : ClipRRect(
            borderRadius: borderRadius,
            child: imageLayer,
          );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.25),
          radius: 0.95,
          colors: <Color>[
            ringColor.withValues(alpha: isLocked ? 0.14 : 0.34),
            const Color(0xFF101A2C),
            AppColors.bgNightSky,
          ],
        ),
        shape: isCircular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircular ? null : borderRadius,
        border: Border.all(color: ringColor, width: borderWidth),
        boxShadow: isLocked
            ? null
            : <BoxShadow>[
                BoxShadow(
                  color: ringColor.withValues(alpha: 0.25),
                  blurRadius: 8,
                ),
              ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          clipped,
          if (isLocked)
            Container(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.36),
                shape: isCircular ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: isCircular ? null : borderRadius,
              ),
              alignment: Alignment.center,
              child: Icon(
                LucideIcons.lock,
                size: (size * 0.32).clamp(11.0, 20.0),
                color: AppColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }
}
