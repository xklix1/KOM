import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Unified AAA chamfered dark-gunmetal & champagne-gold modal popup frame.
/// Used for fast tactical overlays over the city/map (Building Upgrade,
/// Building Details, Conquerors Speedup Dialog) with full SafeArea protection.
class AaaPopupFrame extends StatelessWidget {
  const AaaPopupFrame({
    required this.title,
    required this.child,
    this.subtitle,
    this.leadingIcon,
    this.leadingWidget,
    this.onClose,
    this.maxWidth = 560,
    this.maxHeightFraction = 0.86,
    this.contentPadding = const EdgeInsets.fromLTRB(14, 12, 14, 14),
    super.key,
  });

  final String title;
  final String? subtitle;
  final IconData? leadingIcon;
  final Widget? leadingWidget;
  final VoidCallback? onClose;
  final Widget child;
  final double maxWidth;
  final double maxHeightFraction;
  final EdgeInsetsGeometry contentPadding;

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);
    final double maxH = screen.height * maxHeightFraction;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: maxWidth,
        maxHeight: maxH,
      ),
      child: ClipPath(
        clipper: const _ChamferedPopupClipper(cut: 14),
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Color(0xF8101A2C),
                      Color(0xFA090F1B),
                      Color(0xFC060A12),
                    ],
                  ),
                  border: Border.all(
                    color: AppColors.goldPrimary.withValues(alpha: 0.72),
                    width: 1.6,
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.78),
                      blurRadius: 28,
                      offset: const Offset(0, 12),
                    ),
                    BoxShadow(
                      color: AppColors.goldPrimary.withValues(alpha: 0.16),
                      blurRadius: 18,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // Metallic Gold-Trimmed Top Command Header
                    Container(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        14,
                        10,
                        10,
                        10,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            Color(0xFF23324A),
                            Color(0xFF131D2E),
                          ],
                        ),
                        border: Border(
                          bottom: BorderSide(
                            color: AppColors.goldPrimary.withValues(alpha: 0.7),
                            width: 1.4,
                          ),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          if (leadingWidget != null) ...<Widget>[
                            leadingWidget!,
                            const SizedBox(width: 10),
                          ] else if (leadingIcon != null) ...<Widget>[
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: AppColors.goldPrimary
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: AppColors.goldPrimary
                                      .withValues(alpha: 0.65),
                                ),
                              ),
                              child: Icon(
                                leadingIcon,
                                size: 18,
                                color: AppColors.goldBright,
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFFFFE7A0),
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w900,
                                    shadows: <Shadow>[
                                      Shadow(
                                        color: Color(0xCC000000),
                                        blurRadius: 5,
                                        offset: Offset(0, 1.5),
                                      ),
                                    ],
                                  ),
                                ),
                                if (subtitle != null &&
                                    subtitle!.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 2),
                                  Text(
                                    subtitle!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFB7C3D4),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap:
                                  onClose ?? () => Navigator.of(context).pop(),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: <Color>[
                                      Color(0xFF2A3950),
                                      Color(0xFF151E2E),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: AppColors.goldPrimary
                                        .withValues(alpha: 0.72),
                                  ),
                                ),
                                child: const Icon(
                                  LucideIcons.x,
                                  size: 17,
                                  color: Color(0xFFFFE59A),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Inner Scrollable/Flexible Content
                    Flexible(
                      child: Padding(
                        padding: contentPadding,
                        child: child,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
  }
}

class _ChamferedPopupClipper extends CustomClipper<Path> {
  const _ChamferedPopupClipper({required this.cut});

  final double cut;

  @override
  Path getClip(Size size) {
    final double c = cut;
    return Path()
      ..moveTo(c, 0)
      ..lineTo(size.width - c, 0)
      ..lineTo(size.width, c)
      ..lineTo(size.width, size.height - c)
      ..lineTo(size.width - c, size.height)
      ..lineTo(c, size.height)
      ..lineTo(0, size.height - c)
      ..lineTo(0, c)
      ..close();
  }

  @override
  bool shouldReclip(covariant _ChamferedPopupClipper oldClipper) =>
      oldClipper.cut != cut;
}
