import 'package:flutter/material.dart';

/// Reusable AAA chamfered metallic tab button backed by two cropped art assets:
/// - Active: glowing champagne-gold bevel (`tab_btn_active.png`)
/// - Inactive: dark recessed gunmetal bevel (`tab_btn_inactive.png`)
///
/// Mounts cleanly over template tab slots so ONLY the selected tab lights up.
class AaaTabButton extends StatelessWidget {
  const AaaTabButton({
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
    this.fontSize = 11,
    this.badgeCount = 0,
    super.key,
  });

  final String label;
  final bool active;
  final VoidCallback? onTap;
  final IconData? icon;
  final double fontSize;
  final int badgeCount;

  static const String activeAsset = 'assets/images/ui/tab_btn_active.png';
  static const String inactiveAsset = 'assets/images/ui/tab_btn_inactive.png';

  @override
  Widget build(BuildContext context) {
    final Color fgColor = active
        ? const Color(0xFFFFF8E1)
        : const Color(0xFFB7C3D4);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.asset(
                active ? activeAsset : inactiveAsset,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.high,
                errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                    ColoredBox(
                  color: active
                      ? const Color(0xFF8C6928)
                      : const Color(0xFF151E2C),
                ),
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (icon != null) ...<Widget>[
                          Icon(icon, size: fontSize + 2, color: fgColor),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          label,
                          style: TextStyle(
                            color: fgColor,
                            fontSize: fontSize,
                            fontWeight:
                                active ? FontWeight.w900 : FontWeight.w700,
                            shadows: const <Shadow>[
                              Shadow(
                                color: Color(0xCC000000),
                                blurRadius: 4,
                                offset: Offset(0, 1),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (badgeCount > 0)
                Positioned(
                  top: 2,
                  right: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD93838),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badgeCount > 99 ? '99+' : '$badgeCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
