import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kom/core/audio/sound_service.dart';
import 'package:kom/core/theme/app_theme.dart';

class KomPrimaryButton extends StatefulWidget {
  const KomPrimaryButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.subtitle,
    this.icon,
    this.isExpanded = false,
    this.maxLines = 2,
  });

  final String label;
  final String? subtitle;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isExpanded;
  final int maxLines;

  @override
  State<KomPrimaryButton> createState() => _KomPrimaryButtonState();
}

class _KomPrimaryButtonState extends State<KomPrimaryButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final bool isEnabled = widget.onPressed != null;
    final Color fgColor = isEnabled
        ? AppColors.bgNightSky
        : AppColors.textSecondary.withValues(alpha: 0.55);
    final Color subColor = isEnabled
        ? AppColors.bgNightSky.withValues(alpha: 0.86)
        : AppColors.textSecondary.withValues(alpha: 0.45);

    return AnimatedScale(
      scale: (_pressed && isEnabled) ? 0.96 : 1.0,
      duration: const Duration(milliseconds: 90),
      curve: Curves.easeOutCubic,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: AppSpacing.minTouchTarget,
          minHeight: widget.subtitle != null ? 54.0 : AppSpacing.minTouchTarget,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: AppRadii.buttonRadius,
          child: Ink(
            decoration: BoxDecoration(
              gradient: isEnabled ? AppColors.goldBevelGradient : null,
              color: isEnabled ? null : AppColors.hudPanelElevated,
              borderRadius: AppRadii.buttonRadius,
              border: Border.all(
                color: isEnabled
                    ? AppColors.goldBright.withValues(alpha: 0.9)
                    : AppColors.borderGoldDark.withValues(alpha: 0.3),
                width: isEnabled ? 1.3 : 1.0,
              ),
              boxShadow: isEnabled
                  ? <BoxShadow>[
                      BoxShadow(
                        color: AppColors.goldPrimary.withValues(alpha: 0.25),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: InkWell(
              onHighlightChanged: (bool value) {
                if (_pressed != value) {
                  setState(() => _pressed = value);
                }
              },
              onTap: widget.onPressed == null
                  ? null
                  : () {
                      unawaited(SoundService.play(KomSfx.click));
                      widget.onPressed!();
                    },
              borderRadius: AppRadii.buttonRadius,
              child: Padding(
                padding: EdgeInsetsDirectional.symmetric(
                  horizontal: _buttonHorizontalPadding(context),
                  vertical: widget.subtitle != null ? 8 : AppSpacing.xs,
                ),
                child: _KomButtonContent(
                  label: widget.label,
                  subtitle: widget.subtitle,
                  icon: widget.icon,
                  isExpanded: widget.isExpanded,
                  maxLines: widget.maxLines,
                  foregroundColor: fgColor,
                  subtitleColor: subColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class KomSecondaryButton extends StatelessWidget {
  const KomSecondaryButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.subtitle,
    this.icon,
    this.isExpanded = false,
    this.maxLines = 2,
  });

  final String label;
  final String? subtitle;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isExpanded;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final bool isEnabled = onPressed != null;
    final Color fg = isEnabled
        ? AppColors.goldBright
        : AppColors.textSecondary.withValues(alpha: 0.55);
    final Color sub = isEnabled
        ? AppColors.textPrimary.withValues(alpha: 0.88)
        : AppColors.textSecondary.withValues(alpha: 0.45);

    return OutlinedButton(
      onPressed: onPressed == null
          ? null
          : () {
              unawaited(SoundService.play(KomSfx.click));
              onPressed!();
            },
      style: OutlinedButton.styleFrom(
        minimumSize: Size(
          isExpanded ? double.infinity : AppSpacing.minTouchTarget,
          subtitle != null ? 54.0 : AppSpacing.minTouchTarget,
        ),
        padding: EdgeInsetsDirectional.symmetric(
          horizontal: _buttonHorizontalPadding(context),
          vertical: subtitle != null ? 8 : AppSpacing.xs,
        ),
        backgroundColor: AppColors.hudPanelElevated,
        foregroundColor: AppColors.goldBright,
        side: BorderSide(
          color: AppColors.goldPrimary.withValues(alpha: isEnabled ? 0.72 : 0.3),
          width: 1.2,
        ),
      ),
      child: _KomButtonContent(
        label: label,
        subtitle: subtitle,
        icon: icon,
        isExpanded: isExpanded,
        maxLines: maxLines,
        foregroundColor: fg,
        subtitleColor: sub,
      ),
    );
  }
}

class KomAccentButton extends StatelessWidget {
  const KomAccentButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.subtitle,
    this.icon,
    this.isExpanded = false,
    this.maxLines = 2,
  });

  final String label;
  final String? subtitle;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isExpanded;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final bool isEnabled = onPressed != null;
    final Color fg = isEnabled
        ? AppColors.neonTechAccent
        : AppColors.textSecondary.withValues(alpha: 0.55);
    final Color sub = isEnabled
        ? AppColors.textPrimary.withValues(alpha: 0.88)
        : AppColors.textSecondary.withValues(alpha: 0.45);

    return OutlinedButton(
      onPressed: onPressed == null
          ? null
          : () {
              unawaited(SoundService.play(KomSfx.click));
              onPressed!();
            },
      style: OutlinedButton.styleFrom(
        minimumSize: Size(
          isExpanded ? double.infinity : AppSpacing.minTouchTarget,
          subtitle != null ? 54.0 : AppSpacing.minTouchTarget,
        ),
        padding: EdgeInsetsDirectional.symmetric(
          horizontal: _buttonHorizontalPadding(context),
          vertical: subtitle != null ? 8 : AppSpacing.xs,
        ),
        backgroundColor: AppColors.neonTechAccent.withValues(alpha: 0.12),
        foregroundColor: AppColors.neonTechAccent,
        side: BorderSide(
          color: AppColors.neonTechAccent.withValues(
            alpha: isEnabled ? 0.7 : 0.3,
          ),
        ),
      ),
      child: _KomButtonContent(
        label: label,
        subtitle: subtitle,
        icon: icon,
        isExpanded: isExpanded,
        maxLines: maxLines,
        foregroundColor: fg,
        subtitleColor: sub,
      ),
    );
  }
}

class KomDangerButton extends StatelessWidget {
  const KomDangerButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.subtitle,
    this.icon,
    this.isExpanded = false,
    this.maxLines = 2,
  });

  final String label;
  final String? subtitle;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isExpanded;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final bool isEnabled = onPressed != null;
    final Color fg = isEnabled
        ? AppColors.statusDanger
        : AppColors.textSecondary.withValues(alpha: 0.55);
    final Color sub = isEnabled
        ? AppColors.textPrimary.withValues(alpha: 0.88)
        : AppColors.textSecondary.withValues(alpha: 0.45);

    return OutlinedButton(
      onPressed: onPressed == null
          ? null
          : () {
              unawaited(SoundService.play(KomSfx.click));
              onPressed!();
            },
      style: OutlinedButton.styleFrom(
        minimumSize: Size(
          isExpanded ? double.infinity : AppSpacing.minTouchTarget,
          subtitle != null ? 54.0 : AppSpacing.minTouchTarget,
        ),
        padding: EdgeInsetsDirectional.symmetric(
          horizontal: _buttonHorizontalPadding(context),
          vertical: subtitle != null ? 8 : AppSpacing.xs,
        ),
        backgroundColor: AppColors.statusDanger.withValues(alpha: 0.14),
        foregroundColor: AppColors.statusDanger,
        side: BorderSide(
          color: AppColors.statusDanger.withValues(
            alpha: isEnabled ? 0.75 : 0.3,
          ),
        ),
      ),
      child: _KomButtonContent(
        label: label,
        subtitle: subtitle,
        icon: icon,
        isExpanded: isExpanded,
        maxLines: maxLines,
        foregroundColor: fg,
        subtitleColor: sub,
      ),
    );
  }
}

class _KomButtonContent extends StatelessWidget {
  const _KomButtonContent({
    required this.label,
    required this.isExpanded,
    required this.maxLines,
    required this.foregroundColor,
    required this.subtitleColor,
    this.subtitle,
    this.icon,
  });

  final String label;
  final String? subtitle;
  final IconData? icon;
  final bool isExpanded;
  final int maxLines;
  final Color foregroundColor;
  final Color subtitleColor;

  @override
  Widget build(BuildContext context) {
    final TextStyle? baseStyle = Theme.of(context).textTheme.labelLarge;
    final double viewportWidth = MediaQuery.sizeOf(context).width;
    final double fontSize = viewportWidth < 380 ? 12.0 : 13.0;

    final Widget titleRow = Row(
      mainAxisSize: isExpanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (icon != null) ...<Widget>[
          Icon(
            icon,
            size: subtitle != null ? 16 : 18,
            color: foregroundColor,
          ),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            label,
            softWrap: true,
            maxLines: maxLines,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: baseStyle?.copyWith(
              fontSize: fontSize,
              height: 1.2,
              color: foregroundColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );

    if (subtitle == null || subtitle!.trim().isEmpty) {
      return titleRow;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        titleRow,
        const SizedBox(height: 3),
        Text(
          subtitle!,
          softWrap: true,
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.tabular(
            (Theme.of(context).textTheme.labelSmall ?? const TextStyle())
                .copyWith(
              fontSize: 11.0,
              height: 1.15,
              color: subtitleColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

double _buttonHorizontalPadding(BuildContext context) {
  final double width = MediaQuery.sizeOf(context).width;
  return width < 380 ? AppSpacing.xs : 12.0;
}
