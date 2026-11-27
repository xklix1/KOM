import 'package:flutter/material.dart';

final class AppSpacing {
  const AppSpacing._();

  static const double xxs = 4.0;
  static const double xs = 8.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;

  static const double minTouchTarget = 48.0;
  static const double sectionGap = lg;
  static const double itemGap = xs;

  static const EdgeInsetsDirectional pagePadding = EdgeInsetsDirectional.all(md);
  static const EdgeInsetsDirectional cardPadding = EdgeInsetsDirectional.all(md);
  static const EdgeInsetsDirectional compactPadding =
      EdgeInsetsDirectional.symmetric(horizontal: md, vertical: xs);
}

final class AppRadii {
  const AppRadii._();

  static const double chip = 8.0;
  static const double button = 10.0;
  static const double card = 14.0;
  static const double cardLarge = 16.0;
  static const double pill = 999.0;

  static const BorderRadius chipRadius = BorderRadius.all(Radius.circular(chip));
  static const BorderRadius buttonRadius =
      BorderRadius.all(Radius.circular(button));
  static const BorderRadius cardRadius = BorderRadius.all(Radius.circular(card));
  static const BorderRadius cardLargeRadius =
      BorderRadius.all(Radius.circular(cardLarge));
  static const BorderRadius pillRadius = BorderRadius.all(Radius.circular(pill));
}
