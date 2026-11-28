import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_colors.dart';

/// Full-bleed illustrated key art backdrop with subtle slow cinematic zoom and
/// edge contrast vignettes for top versions and bottom loading HUD.
class BootCinematicBackdrop extends StatefulWidget {
  const BootCinematicBackdrop({super.key});

  @override
  State<BootCinematicBackdrop> createState() => _BootCinematicBackdropState();
}

class _BootCinematicBackdropState extends State<BootCinematicBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _zoomController;
  late final Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _zoomController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat(reverse: true);
    _scaleAnim = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _zoomController, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _zoomController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const ColoredBox(color: Color(0xFF0A0E17)),
          AnimatedBuilder(
            animation: _scaleAnim,
            builder: (BuildContext context, Widget? child) {
              return Transform.scale(
                scale: _scaleAnim.value,
                alignment: const Alignment(0, -0.15),
                child: child,
              );
            },
            child: Image.asset(
              'assets/images/boot/boot_key_art.jpg',
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.15),
              gaplessPlayback: true,
              errorBuilder: (
                BuildContext context,
                Object error,
                StackTrace? stackTrace,
              ) {
                return const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        AppColors.bgNightSky,
                        AppColors.bgCityGround,
                        AppColors.bgNightSky,
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          // Soft top atmospheric shadow for version labels and support emblem.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  AppColors.bgNightSky.withValues(alpha: 0.68),
                  AppColors.bgNightSky.withValues(alpha: 0.16),
                  Colors.transparent,
                ],
                stops: const <double>[0.0, 0.18, 0.34],
              ),
            ),
          ),
          // Deep bottom vignette so frameless loading bar & tips remain crisp.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Colors.transparent,
                  const Color(0xFF070B14).withValues(alpha: 0.45),
                  const Color(0xFF070B14).withValues(alpha: 0.88),
                  const Color(0xFF060911),
                ],
                stops: const <double>[0.58, 0.74, 0.89, 1.0],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
