import 'package:flutter/material.dart';

final class AppColors {
  const AppColors._();

  static const Color bgNightSky = Color(0xFF070C16);
  static const Color bgCityGround = Color(0xFF0E1626);
  static const Color hudPanelDark = Color(0xFF121826);
  static const Color hudPanelElevated = Color(0xFF1B2438);

  static const Color borderGoldDark = Color(0xFF8C6A19);
  static const Color goldPrimary = Color(0xFFD4AF37);
  static const Color goldBright = Color(0xFFF6D365);

  static const Color neonTechAccent = Color(0xFF22D3EE);

  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);

  static const Color statusSuccess = Color(0xFF10B981);
  static const Color statusDanger = Color(0xFFEF4444);
  static const Color statusWarning = Color(0xFFF59E0B);
  static const Color statusInfo = Color(0xFF38BDF8);

  static const LinearGradient goldActionGradient = LinearGradient(
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
    colors: <Color>[
      goldBright,
      goldPrimary,
      borderGoldDark,
    ],
  );

  static const LinearGradient goldBevelGradient = LinearGradient(
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
    colors: <Color>[
      Color(0xFFFFF3B8),
      goldBright,
      goldPrimary,
      borderGoldDark,
    ],
  );

  static const LinearGradient hudPanelGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[
      hudPanelElevated,
      hudPanelDark,
      Color(0xFF0B111E),
    ],
  );

  static const LinearGradient hudPillGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[
      Color(0xFF1A2336),
      Color(0xFF0F1624),
    ],
  );

  static const LinearGradient medallionSurfaceGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[
      Color(0xFF222E46),
      hudPanelDark,
      Color(0xFF090E18),
    ],
  );

  static const LinearGradient nightMetropolisGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[
      bgNightSky,
      bgCityGround,
    ],
  );
}
