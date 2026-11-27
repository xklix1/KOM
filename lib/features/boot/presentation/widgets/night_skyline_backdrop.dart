import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_colors.dart';

class NightSkylineBackdrop extends StatelessWidget {
  const NightSkylineBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const _NightSkylinePainter(),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              AppColors.bgNightSky.withValues(alpha: 0.72),
              Colors.transparent,
              AppColors.bgNightSky.withValues(alpha: 0.88),
            ],
            stops: const <double>[0.0, 0.45, 1.0],
          ),
        ),
      ),
    );
  }
}

class _NightSkylinePainter extends CustomPainter {
  const _NightSkylinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint skyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          AppColors.bgNightSky,
          AppColors.bgCityGround,
          AppColors.bgNightSky,
        ],
        stops: <double>[0.0, 0.72, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, skyPaint);

    final Paint horizonGlow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, 0.35),
        radius: 0.85,
        colors: <Color>[
          AppColors.goldPrimary.withValues(alpha: 0.14),
          AppColors.neonTechAccent.withValues(alpha: 0.05),
          Colors.transparent,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, horizonGlow);

    final double baseLine = size.height * 0.74;
    final Paint towerBackPaint = Paint()..color = const Color(0xFF0A1120);
    final Paint towerFrontPaint = Paint()..color = AppColors.hudPanelDark;
    final Paint goldBorderPaint = Paint()
      ..color = AppColors.borderGoldDark.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final List<_TowerSpec> towers = <_TowerSpec>[
      const _TowerSpec(0.02, 0.11, 0.22, false),
      const _TowerSpec(0.11, 0.13, 0.31, true),
      const _TowerSpec(0.22, 0.10, 0.25, false),
      const _TowerSpec(0.31, 0.14, 0.39, true),
      const _TowerSpec(0.44, 0.12, 0.46, true),
      const _TowerSpec(0.55, 0.13, 0.36, false),
      const _TowerSpec(0.66, 0.11, 0.41, true),
      const _TowerSpec(0.76, 0.13, 0.28, false),
      const _TowerSpec(0.87, 0.11, 0.33, true),
    ];

    for (final _TowerSpec tower in towers) {
      final double left = size.width * tower.x;
      final double width = size.width * tower.width;
      final double height = size.height * tower.height;
      final Rect rect = Rect.fromLTWH(left, baseLine - height, width, height);

      canvas.drawRect(
        rect,
        tower.isForeground ? towerFrontPaint : towerBackPaint,
      );
      if (tower.isForeground) {
        canvas.drawRect(rect, goldBorderPaint);
        _drawTowerWindows(canvas, rect, tower);
      }
    }

    final Paint harborLine = Paint()
      ..color = AppColors.goldPrimary.withValues(alpha: 0.35)
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(0, baseLine),
      Offset(size.width, baseLine),
      harborLine,
    );

    final Paint reflectionPaint = Paint()
      ..color = AppColors.goldPrimary.withValues(alpha: 0.08);
    for (int i = 0; i < 14; i++) {
      final double y = baseLine + 10 + (i * 9);
      if (y > size.height) {
        break;
      }
      final double inset = (i % 3) * 18.0;
      canvas.drawLine(
        Offset(size.width * 0.12 + inset, y),
        Offset(size.width * 0.88 - inset, y),
        reflectionPaint..strokeWidth = 1.5,
      );
    }
  }

  void _drawTowerWindows(Canvas canvas, Rect rect, _TowerSpec tower) {
    final Paint warmWindow = Paint()
      ..color = AppColors.goldBright.withValues(alpha: 0.42);
    final Paint cyanWindow = Paint()
      ..color = AppColors.neonTechAccent.withValues(alpha: 0.28);

    const double stepX = 11.0;
    const double stepY = 14.0;
    int row = 0;
    for (double y = rect.top + 12; y < rect.bottom - 12; y += stepY) {
      int col = 0;
      for (double x = rect.left + 8; x < rect.right - 10; x += stepX) {
        if ((row + col) % 2 == 0) {
          final Paint paint =
              (row % 4 == 0 && col % 3 == 0) ? cyanWindow : warmWindow;
          canvas.drawRect(Rect.fromLTWH(x, y, 4.0, 6.0), paint);
        }
        col++;
      }
      row++;
    }
  }

  @override
  bool shouldRepaint(covariant _NightSkylinePainter oldDelegate) => false;
}

class _TowerSpec {
  const _TowerSpec(this.x, this.width, this.height, this.isForeground);

  final double x;
  final double width;
  final double height;
  final bool isForeground;
}
