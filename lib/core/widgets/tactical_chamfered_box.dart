import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Shared AAA Tactical Gunmetal-Navy & Brushed Gold chamfered metallic chrome
/// used across Hero Detail (Option B), Main HUD (Option A), Commander Profile
/// & Gear (Option A), and March Formation (Option A).
final class TacticalPalette {
  const TacticalPalette._();

  static const List<Color> gunmetalFill = <Color>[
    Color(0xEE18263C),
    Color(0xF50B1322),
  ];

  static const List<Color> gunmetalElevated = <Color>[
    Color(0xF0223450),
    Color(0xF50F1A2C),
  ];

  static const List<Color> goldCrestFill = <Color>[
    Color(0xFF473718),
    Color(0xFF1F170A),
  ];

  static const List<Color> sapphirePowerFill = <Color>[
    Color(0xFF174570),
    Color(0xFF0C223B),
  ];

  static const List<Color> emeraldCtaFill = <Color>[
    Color(0xFF28A763),
    Color(0xFF14663A),
  ];

  static const Color steelBorder = Color(0xFF5A7CA3);
  static const Color goldBorder = Color(0xFFE8BE55);
  static const Color cyanGlow = Color(0xFF38BDF8);
}

class TacticalChamferedBox extends StatelessWidget {
  const TacticalChamferedBox({
    required this.child,
    this.fillColors = TacticalPalette.gunmetalFill,
    this.borderColor = TacticalPalette.steelBorder,
    this.width,
    this.height,
    this.cut = 8,
    this.borderWidth = 1.3,
    this.padding,
    super.key,
  });

  final Widget child;
  final List<Color> fillColors;
  final Color borderColor;
  final double? width;
  final double? height;
  final double cut;
  final double borderWidth;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _TacticalChamferPainter(
        cut: cut,
        fillColors: fillColors,
        borderColor: borderColor,
        borderWidth: borderWidth,
      ),
      child: ClipPath(
        clipper: _TacticalChamferClipper(cut: cut),
        child: Container(
          width: width,
          height: height,
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

class _TacticalChamferClipper extends CustomClipper<Path> {
  const _TacticalChamferClipper({required this.cut});
  final double cut;

  @override
  Path getClip(Size size) {
    final double c = cut.clamp(0, math.min(size.width, size.height) / 3);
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
  bool shouldReclip(covariant _TacticalChamferClipper oldClipper) =>
      oldClipper.cut != cut;
}

class _TacticalChamferPainter extends CustomPainter {
  const _TacticalChamferPainter({
    required this.cut,
    required this.fillColors,
    required this.borderColor,
    required this.borderWidth,
  });

  final double cut;
  final List<Color> fillColors;
  final Color borderColor;
  final double borderWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = _TacticalChamferClipper(cut: cut).getClip(size);
    final Rect rect = Offset.zero & size;
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: fillColors,
        ).createShader(rect),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderWidth
        ..color = borderColor,
    );
  }

  @override
  bool shouldRepaint(covariant _TacticalChamferPainter oldDelegate) =>
      oldDelegate.borderColor != borderColor || oldDelegate.cut != cut;
}
