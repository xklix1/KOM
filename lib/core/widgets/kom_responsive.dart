import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';

enum KomScreenTier {
  compact,
  medium,
  expanded,
}

final class KomResponsive {
  const KomResponsive._();

  static const double compactBreakpoint = 400.0;
  static const double expandedBreakpoint = 840.0;
  static const double maxSheetWidth = 720.0;
  static const double maxPageWidth = 820.0;

  static KomScreenTier tierOfWidth(double width) {
    if (width < compactBreakpoint) {
      return KomScreenTier.compact;
    }
    if (width >= expandedBreakpoint) {
      return KomScreenTier.expanded;
    }
    return KomScreenTier.medium;
  }

  static KomScreenTier tierOf(BuildContext context) {
    return tierOfWidth(MediaQuery.sizeOf(context).width);
  }

  static bool isCompact(BuildContext context) =>
      tierOf(context) == KomScreenTier.compact;

  static bool isExpanded(BuildContext context) =>
      tierOf(context) == KomScreenTier.expanded;

  static EdgeInsetsDirectional horizontalPaddingOf(BuildContext context) {
    final double width = MediaQuery.sizeOf(context).width;
    final double horizontal = width < 360 ? AppSpacing.xs : AppSpacing.md;
    return EdgeInsetsDirectional.symmetric(horizontal: horizontal);
  }
}

class KomResponsiveBody extends StatelessWidget {
  const KomResponsiveBody({
    required this.child,
    this.maxWidth = KomResponsive.maxPageWidth,
    super.key,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

class KomResponsiveSheetContainer extends StatelessWidget {
  const KomResponsiveSheetContainer({
    required this.child,
    this.maxWidth = KomResponsive.maxSheetWidth,
    this.maxHeightFactor,
    super.key,
  });

  final Widget child;
  final double maxWidth;
  final double? maxHeightFactor;

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    final bool constrainWidth = size.width > maxWidth + 80;
    if (!constrainWidth && maxHeightFactor == null) {
      return child;
    }
    return Align(
      alignment: maxHeightFactor != null
          ? Alignment.bottomCenter
          : Alignment.topCenter,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: constrainWidth ? maxWidth : double.infinity,
          maxHeight: maxHeightFactor != null
              ? size.height * maxHeightFactor!
              : double.infinity,
        ),
        child: child,
      ),
    );
  }
}

class KomResponsiveActionPair extends StatelessWidget {
  const KomResponsiveActionPair({
    required this.first,
    required this.second,
    this.spacing = AppSpacing.xs,
    this.stackBelowWidth = 280.0,
    super.key,
  });

  final Widget first;
  final Widget second;
  final double spacing;
  final double stackBelowWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth < stackBelowWidth) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              first,
              SizedBox(height: spacing),
              second,
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: first),
              SizedBox(width: spacing),
              Expanded(child: second),
            ],
          ),
        );
      },
    );
  }
}
