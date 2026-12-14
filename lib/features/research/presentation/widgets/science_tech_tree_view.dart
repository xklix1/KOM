import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/features/research/domain/science_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ScienceTechTreeView extends StatelessWidget {
  const ScienceTechTreeView({
    required this.branch,
    required this.nodes,
    required this.progressByKey,
    required this.researchCenterLevel,
    required this.serverNowUtc,
    required this.isArabic,
    required this.onSelectNode,
    super.key,
  });

  final ScienceBranch branch;
  final List<ScienceTechNode> nodes;
  final Map<String, PlayerScienceProgress> progressByKey;
  final int researchCenterLevel;
  final DateTime serverNowUtc;
  final bool isArabic;
  final ValueChanged<ScienceTechNode> onSelectNode;

  static const double _rowHeight = 132.0;
  static const double _nodeHeight = 112.0;
  static const double _topMargin = 18.0;

  @override
  Widget build(BuildContext context) {
    int maxRow = 1;
    for (final ScienceTechNode n in nodes) {
      if (n.tierRow > maxRow) {
        maxRow = n.tierRow;
      }
    }
    final double totalHeight = _topMargin + (maxRow * _rowHeight) + 28.0;

    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs,
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.maxWidth;
          final double colWidth = width / 4.0;
          final double slotWidth = (colWidth - 4.0).clamp(66.0, 140.0);
          final double medallionDiameter = (colWidth * 0.62).clamp(46.0, 62.0);

          return Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: width,
              height: totalHeight,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _TechTreeConnectorPainter(
                        nodes: nodes,
                        progressByKey: progressByKey,
                        researchCenterLevel: researchCenterLevel,
                        colWidth: colWidth,
                        rowHeight: _rowHeight,
                        medallionDiameter: medallionDiameter,
                        topMargin: _topMargin,
                        accentColor: branch.accentColor,
                      ),
                    ),
                  ),
                  for (final ScienceTechNode node in nodes)
                    Positioned.fromRect(
                      rect: _rectForNode(node, colWidth, slotWidth),
                      child: Directionality(
                        textDirection:
                            isArabic ? TextDirection.rtl : TextDirection.ltr,
                        child: _CircularScienceNode(
                          node: node,
                          progress: progressByKey[node.techKey],
                          prereqMet: ScienceCalculator.isPrereqMet(
                            node,
                            progressByKey,
                          ),
                          centerMet: ScienceCalculator.isCenterRequirementMet(
                            node,
                            researchCenterLevel,
                          ),
                          medallionDiameter: node.isGateCapstone
                              ? (medallionDiameter + 6.0).clamp(50.0, 68.0)
                              : medallionDiameter,
                          serverNowUtc: serverNowUtc,
                          isArabic: isArabic,
                          onTap: () => onSelectNode(node),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Rect _rectForNode(
    ScienceTechNode node,
    double colWidth,
    double slotWidth,
  ) {
    final double cx = (node.visualCol + 0.5) * colWidth;
    final double top = _topMargin + ((node.tierRow - 1) * _rowHeight);
    return Rect.fromLTWH(
      cx - (slotWidth * 0.5),
      top,
      slotWidth,
      _nodeHeight,
    );
  }
}

class _CircularScienceNode extends StatelessWidget {
  const _CircularScienceNode({
    required this.node,
    required this.progress,
    required this.prereqMet,
    required this.centerMet,
    required this.medallionDiameter,
    required this.serverNowUtc,
    required this.isArabic,
    required this.onTap,
  });

  final ScienceTechNode node;
  final PlayerScienceProgress? progress;
  final bool prereqMet;
  final bool centerMet;
  final double medallionDiameter;
  final DateTime serverNowUtc;
  final bool isArabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final int level = (progress?.level ?? 0).clamp(0, node.maxLevel);
    final bool isActive = progress?.hasPendingTimer ?? false;
    final bool unlocked = prereqMet && centerMet;
    final bool maxed = level >= node.maxLevel;
    final Duration rem = isActive && progress?.upgradingEndsAt != null
        ? (progress!.upgradingEndsAt!.isAfter(serverNowUtc)
            ? progress!.upgradingEndsAt!.difference(serverNowUtc)
            : Duration.zero)
        : Duration.zero;

    final Color ringColor = isActive
        ? AppColors.neonTechAccent
        : (maxed
            ? AppColors.goldBright
            : (unlocked
                ? (node.isGateCapstone
                    ? AppColors.goldPrimary
                    : node.branch.accentColor)
                : AppColors.textSecondary.withValues(alpha: 0.35)));

    return InkWell(
      key: Key('science_node_${node.techKey}'),
      onTap: onTap,
      borderRadius: AppRadii.cardRadius,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          // Circular Double-Ring Filigree Medallion + Corner Stat Icon Badge
          SizedBox(
            width: medallionDiameter + 8,
            height: medallionDiameter + 4,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Container(
                  width: medallionDiameter,
                  height: medallionDiameter,
                  padding: const EdgeInsetsDirectional.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: unlocked
                          ? <Color>[
                              ringColor,
                              const Color(0xFF4F3B1A),
                              ringColor.withValues(alpha: 0.85),
                            ]
                          : const <Color>[
                              Color(0xFF343B4C),
                              Color(0xFF1A1F2B),
                            ],
                    ),
                    boxShadow: <BoxShadow>[
                      if (isActive || maxed || node.isGateCapstone && unlocked)
                        BoxShadow(
                          color: ringColor.withValues(alpha: 0.38),
                          blurRadius: 10,
                          spreadRadius: 1,
                        ),
                      BoxShadow(
                        color: AppColors.bgNightSky.withValues(alpha: 0.8),
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        center: const Alignment(-0.25, -0.3),
                        colors: unlocked
                            ? <Color>[
                                const Color(0xFF282018),
                                AppColors.hudPanelDark,
                              ]
                            : const <Color>[
                                Color(0xFF151923),
                                Color(0xFF0C0F16),
                              ],
                      ),
                      border: Border.all(
                        color: ringColor.withValues(alpha: unlocked ? 0.8 : 0.3),
                        width: 1.1,
                      ),
                    ),
                    child: Center(
                      child: unlocked
                          ? Padding(
                              padding: const EdgeInsets.all(7),
                              child: Image.asset(
                                GameAssets.researchNodeAsset(node.techKey),
                                fit: BoxFit.contain,
                                errorBuilder: (
                                  BuildContext _,
                                  Object _,
                                  StackTrace? _,
                                ) =>
                                    Icon(
                                  node.icon,
                                  size: medallionDiameter * 0.42,
                                  color: isActive
                                      ? AppColors.neonTechAccent
                                      : (maxed
                                          ? AppColors.goldBright
                                          : node.branch.accentColor),
                                ),
                              ),
                            )
                          : Icon(
                              LucideIcons.lock,
                              size: medallionDiameter * 0.40,
                              color: AppColors.textSecondary
                                  .withValues(alpha: 0.6),
                            ),
                    ),
                  ),
                ),
                PositionedDirectional(
                  bottom: 0,
                  end: 0,
                  child: Container(
                    width: 19,
                    height: 19,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF131823),
                      border: Border.all(
                        color: unlocked
                            ? ringColor
                            : AppColors.textSecondary.withValues(alpha: 0.35),
                        width: 1.1,
                      ),
                    ),
                    child: Icon(
                      node.statBadgeIcon,
                      size: 10.5,
                      color: unlocked
                          ? (node.isGateCapstone
                              ? AppColors.goldBright
                              : node.branch.accentColor)
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 3),

          // Sculpted Nameplate + Progress/Countdown Bar
          Container(
            width: double.infinity,
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 4,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: unlocked
                    ? const <Color>[Color(0xFF2B2216), Color(0xFF151822)]
                    : const <Color>[Color(0xFF171B26), Color(0xFF0E121B)],
              ),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: ringColor.withValues(alpha: unlocked ? 0.65 : 0.25),
                width: 0.9,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  node.localizedName(isArabic: isArabic),
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 9.2,
                        height: 1.15,
                        color: unlocked
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 2),
                if (isActive)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 3,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.neonTechAccent.withValues(alpha: 0.20),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      formatCountdown(rem, isArabic: isArabic),
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.tabular(
                        Theme.of(context).textTheme.labelSmall!.copyWith(
                              fontSize: 8.2,
                              color: AppColors.neonTechAccent,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                  )
                else
                  Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: node.maxLevel > 0 ? level / node.maxLevel : 0,
                          minHeight: 11,
                          backgroundColor: const Color(0xFF0B0E16),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            maxed
                                ? AppColors.goldBright.withValues(alpha: 0.85)
                                : node.branch.accentColor.withValues(alpha: 0.65),
                          ),
                        ),
                      ),
                      Text(
                        '$level/${node.maxLevel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.tabular(
                          Theme.of(context).textTheme.labelSmall!.copyWith(
                                fontSize: 8.5,
                                height: 1.0,
                                color: maxed
                                    ? const Color(0xFF1A1206)
                                    : AppColors.textPrimary,
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TechTreeConnectorPainter extends CustomPainter {
  const _TechTreeConnectorPainter({
    required this.nodes,
    required this.progressByKey,
    required this.researchCenterLevel,
    required this.colWidth,
    required this.rowHeight,
    required this.medallionDiameter,
    required this.topMargin,
    required this.accentColor,
  });

  final List<ScienceTechNode> nodes;
  final Map<String, PlayerScienceProgress> progressByKey;
  final int researchCenterLevel;
  final double colWidth;
  final double rowHeight;
  final double medallionDiameter;
  final double topMargin;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Map<String, ScienceTechNode> byKey = <String, ScienceTechNode>{
      for (final ScienceTechNode n in nodes) n.techKey: n,
    };

    for (final ScienceTechNode child in nodes) {
      final List<String> parents = child.visualParents.isNotEmpty
          ? child.visualParents
          : (child.prereqTechKey != null
              ? <String>[child.prereqTechKey!]
              : const <String>[]);
      if (parents.isEmpty) continue;

      final bool unlocked =
          ScienceCalculator.isPrereqMet(child, progressByKey) &&
              ScienceCalculator.isCenterRequirementMet(
                child,
                researchCenterLevel,
              );

      for (final String parentKey in parents) {
        final ScienceTechNode? parent = byKey[parentKey];
        if (parent == null) continue;

        final Offset start = Offset(
          (parent.visualCol + 0.5) * colWidth,
          topMargin + ((parent.tierRow - 1) * rowHeight) + medallionDiameter + 34,
        );
        final Offset end = Offset(
          (child.visualCol + 0.5) * colWidth,
          topMargin + ((child.tierRow - 1) * rowHeight) + 6,
        );
        final double midY = (start.dy + end.dy) * 0.5;

        final Paint paint = Paint()
          ..color = unlocked
              ? AppColors.goldPrimary.withValues(alpha: 0.78)
              : AppColors.textSecondary.withValues(alpha: 0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = unlocked ? 2.0 : 1.3
          ..strokeCap = StrokeCap.round;

        _drawDashedSegment(canvas, start, Offset(start.dx, midY), paint);
        _drawDashedSegment(
          canvas,
          Offset(start.dx, midY),
          Offset(end.dx, midY),
          paint,
        );
        _drawDashedSegment(canvas, Offset(end.dx, midY), end, paint);
      }
    }
  }

  void _drawDashedSegment(
    Canvas canvas,
    Offset from,
    Offset to,
    Paint paint,
  ) {
    final Offset delta = to - from;
    final double len = delta.distance;
    if (len < 1.0) return;
    final Offset dir = delta / len;
    const double dash = 5.5;
    const double step = 9.5;
    for (double d = 0; d < len; d += step) {
      final double endDist = (d + dash) < len ? (d + dash) : len;
      canvas.drawLine(from + dir * d, from + dir * endDist, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TechTreeConnectorPainter oldDelegate) {
    return oldDelegate.nodes != nodes ||
        oldDelegate.progressByKey != progressByKey ||
        oldDelegate.researchCenterLevel != researchCenterLevel ||
        oldDelegate.colWidth != colWidth;
  }
}
