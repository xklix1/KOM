import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:shimmer/shimmer.dart';

class KomSkeleton extends StatelessWidget {
  const KomSkeleton({
    super.key,
    this.width = double.infinity,
    this.height = 16,
    this.borderRadius = AppRadii.chipRadius,
  });

  final double width;
  final double height;
  final BorderRadiusGeometry borderRadius;

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.hudPanelDark,
      highlightColor: AppColors.hudPanelElevated,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: AppColors.hudPanelDark,
          borderRadius: borderRadius,
        ),
      ),
    );
  }
}

class KomSkeletonCard extends StatelessWidget {
  const KomSkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const KomPanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              KomSkeleton(
                width: 48,
                height: 48,
                borderRadius: AppRadii.pillRadius,
              ),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    KomSkeleton(width: 140, height: 16),
                    SizedBox(height: AppSpacing.xs),
                    KomSkeleton(width: 200, height: 12),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: AppSpacing.md),
          KomSkeleton(height: 12),
          SizedBox(height: AppSpacing.xs),
          KomSkeleton(width: 180, height: 12),
        ],
      ),
    );
  }
}
