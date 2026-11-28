import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_responsive.dart';
import 'package:kom/core/widgets/kom_skeleton.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:kom/features/rankings/application/rankings_controller.dart';
import 'package:kom/features/rankings/domain/rankings_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ServerRankingsScreen extends ConsumerStatefulWidget {
  const ServerRankingsScreen({super.key});

  @override
  ConsumerState<ServerRankingsScreen> createState() =>
      _ServerRankingsScreenState();
}

class _ServerRankingsScreenState extends ConsumerState<ServerRankingsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      unawaited(ref.read(rankingsControllerProvider.notifier).initialize());
    });
  }

  @override
  Widget build(BuildContext context) {
    final RankingsState state = ref.watch(rankingsControllerProvider);
    final RankingsController notifier =
        ref.read(rankingsControllerProvider.notifier);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final RankingCategory activeCat = state.selectedCategory;
    final List<RankedPlayerEntry> entries = state.activeEntries;
    final RankedPlayerEntry? myEntry = state.activeMyEntry;
    final bool showFullError =
        !state.isLoading && entries.isEmpty && state.errorMessage != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'تصنيفات السيرفر' : 'Server Rankings'),
        actions: <Widget>[
          IconButton(
            key: const Key('rankings_refresh_button'),
            tooltip: isArabic ? 'تحديث' : 'Refresh',
            onPressed: () => unawaited(notifier.refreshActive()),
            icon: const Icon(LucideIcons.refreshCw, size: 20),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: AppColors.nightMetropolisGradient,
        ),
        child: SafeArea(
          child: KomResponsiveBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (state.isOffline) const KomOfflineBanner(),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.xs,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      KomPanelCard(
                        padding: AppSpacing.compactPadding,
                        borderColor: AppColors.borderGoldDark,
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              LucideIcons.trophy,
                              size: 18,
                              color: AppColors.goldBright,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Text(
                                isArabic
                                    ? 'أفضل 100 قائد في السيرفر (بسرية تامة للمواقع)'
                                    : 'Top 100 Server Commanders (Privacy Protected)',
                                style: textTheme.labelMedium?.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: AppSpacing.xs,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.bgNightSky,
                                borderRadius: AppRadii.chipRadius,
                                border: Border.all(
                                  color: AppColors.borderGoldDark.withValues(
                                    alpha: 0.65,
                                  ),
                                ),
                              ),
                              child: Text(
                                '${state.activeTotalPlayers}',
                                style: AppTypography.tabular(
                                  textTheme.labelSmall!.copyWith(
                                    color: AppColors.goldBright,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      KomResponsiveActionPair(
                        first: _CategoryTabChip(
                          key: const Key('rankings_tab_power'),
                          category: RankingCategory.power,
                          selected: activeCat == RankingCategory.power,
                          isArabic: isArabic,
                          onTap: () => unawaited(
                            notifier.selectCategory(RankingCategory.power),
                          ),
                        ),
                        second: _CategoryTabChip(
                          key: const Key('rankings_tab_science'),
                          category: RankingCategory.science,
                          selected: activeCat == RankingCategory.science,
                          isArabic: isArabic,
                          onTap: () => unawaited(
                            notifier.selectCategory(RankingCategory.science),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (!showFullError && state.errorMessage != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.xs,
                    ),
                    child: KomPanelCard(
                      padding: AppSpacing.compactPadding,
                      borderColor: AppColors.statusDanger,
                      startAccentColor: AppColors.statusDanger,
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              state.errorMessage!,
                              style: textTheme.labelMedium,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          KomSecondaryButton(
                            key: const Key('rankings_retry_button'),
                            label: isArabic ? 'إعادة المحاولة' : 'Retry',
                            onPressed: () => unawaited(notifier.refreshActive()),
                          ),
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: state.isLoading && entries.isEmpty
                      ? const Padding(
                          padding: AppSpacing.pagePadding,
                          child: Column(
                            children: <Widget>[
                              KomSkeletonCard(),
                              SizedBox(height: AppSpacing.md),
                              KomSkeletonCard(),
                            ],
                          ),
                        )
                      : showFullError
                          ? Center(
                              child: SingleChildScrollView(
                                padding: AppSpacing.pagePadding,
                                child: KomPanelCard(
                                  elevated: true,
                                  borderColor: AppColors.statusDanger,
                                  startAccentColor: AppColors.statusDanger,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: <Widget>[
                                      Row(
                                        children: <Widget>[
                                          const Icon(
                                            LucideIcons.triangleAlert,
                                            color: AppColors.statusDanger,
                                            size: 20,
                                          ),
                                          const SizedBox(width: AppSpacing.xs),
                                          Expanded(
                                            child: Text(
                                              isArabic
                                                  ? 'تعذر تحميل التصنيفات'
                                                  : 'Unable to Load Rankings',
                                              style: textTheme.titleMedium,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: AppSpacing.xs),
                                      Text(
                                        state.errorMessage!,
                                        style: textTheme.bodyMedium,
                                      ),
                                      const SizedBox(height: AppSpacing.md),
                                      KomPrimaryButton(
                                        key: const Key('rankings_retry_button'),
                                        label: isArabic
                                            ? 'إعادة المحاولة'
                                            : 'Retry',
                                        icon: LucideIcons.refreshCw,
                                        isExpanded: true,
                                        onPressed: () =>
                                            unawaited(notifier.refreshActive()),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          : entries.isEmpty
                              ? Center(
                                  child: Padding(
                                    padding: AppSpacing.pagePadding,
                                    child: KomPanelCard(
                                      child: Text(
                                        isArabic
                                            ? 'لا توجد بيانات تصنيف مسجلة حالياً.'
                                            : 'No ranking records found yet.',
                                        textAlign: TextAlign.center,
                                        style: textTheme.bodyMedium,
                                      ),
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  padding: const EdgeInsetsDirectional.fromSTEB(
                                    AppSpacing.md,
                                    AppSpacing.xs,
                                    AppSpacing.md,
                                    AppSpacing.md,
                                  ),
                                  itemCount: entries.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: AppSpacing.xs),
                                  itemBuilder: (BuildContext context, int i) {
                                    final RankedPlayerEntry item = entries[i];
                                    return _RankedPlayerTile(
                                      entry: item,
                                      category: activeCat,
                                      isArabic: isArabic,
                                      onTap: () => _RankedPlayerDetailSheet.show(
                                        context,
                                        entry: item,
                                        isArabic: isArabic,
                                      ),
                                    );
                                  },
                                ),
                ),
                if (myEntry != null)
                  _PinnedMyRankFooter(
                    key: const Key('rankings_pinned_my_rank'),
                    entry: myEntry,
                    totalPlayers: state.activeTotalPlayers,
                    category: activeCat,
                    isArabic: isArabic,
                    onTap: () => _RankedPlayerDetailSheet.show(
                      context,
                      entry: myEntry,
                      isArabic: isArabic,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryTabChip extends StatelessWidget {
  const _CategoryTabChip({
    required this.category,
    required this.selected,
    required this.isArabic,
    required this.onTap,
    super.key,
  });

  final RankingCategory category;
  final bool selected;
  final bool isArabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color accent = category.accentColor;
    return Material(
      color: selected
          ? accent.withValues(alpha: 0.20)
          : AppColors.hudPanelDark,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.buttonRadius,
        side: BorderSide(
          color: selected
              ? accent
              : AppColors.borderGoldDark.withValues(alpha: 0.55),
          width: selected ? 1.5 : 1.0,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.buttonRadius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.xs,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  category.icon,
                  size: 16,
                  color: selected ? accent : AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    category.label(isArabic: isArabic),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: selected ? accent : AppColors.textPrimary,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RankedPlayerTile extends StatelessWidget {
  const _RankedPlayerTile({
    required this.entry,
    required this.category,
    required this.isArabic,
    required this.onTap,
  });

  final RankedPlayerEntry entry;
  final RankingCategory category;
  final bool isArabic;
  final VoidCallback onTap;

  Color _rankColor(int rank) {
    switch (rank) {
      case 1:
        return AppColors.goldBright;
      case 2:
        return const Color(0xFFD6E0EE);
      case 3:
        return const Color(0xFFD98E4E);
      default:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ProfileAvatarOption avatar = GearCatalog.avatarById(entry.avatarId);
    final ProfileFrameOption frame = GearCatalog.frameByKey(entry.frameKey);
    final Color rankColor = _rankColor(entry.rank);
    final bool isTopThree = entry.rank >= 1 && entry.rank <= 3;

    return InkWell(
      key: Key('ranking_row_${entry.rank}'),
      onTap: onTap,
      borderRadius: AppRadii.cardLargeRadius,
      child: KomPanelCard(
        elevated: entry.isSelf || isTopThree,
        borderColor: entry.isSelf
            ? AppColors.neonTechAccent
            : (isTopThree
                ? rankColor.withValues(alpha: 0.72)
                : AppColors.borderGoldDark.withValues(alpha: 0.6)),
        startAccentColor: entry.isSelf
            ? AppColors.neonTechAccent
            : (isTopThree ? rankColor : null),
        padding: AppSpacing.compactPadding,
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 42,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (isTopThree)
                    Icon(
                      entry.rank == 1 ? LucideIcons.crown : LucideIcons.medal,
                      size: 18,
                      color: rankColor,
                    ),
                  Text(
                    '#${entry.rank}',
                    style: AppTypography.tabular(
                      textTheme.labelLarge!.copyWith(
                        color: rankColor,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.bgNightSky,
                shape: BoxShape.circle,
                border: Border.all(
                  color: frame.borderColor.withValues(alpha: 0.85),
                  width: 1.5,
                ),
              ),
              child: ClipOval(
                child: Image.asset(
                  avatar.assetPath ?? GameAssets.hudExecAvatar,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      Icon(
                    avatar.icon,
                    size: 18,
                    color: avatar.accentColor,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 4,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      if (entry.allianceTag != null)
                        Container(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.statusInfo.withValues(alpha: 0.16),
                            borderRadius: AppRadii.chipRadius,
                            border: Border.all(
                              color:
                                  AppColors.statusInfo.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Text(
                            '[${entry.allianceTag}]',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.statusInfo,
                              fontWeight: FontWeight.w700,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      Text(
                        entry.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          color: entry.isSelf
                              ? AppColors.neonTechAccent
                              : AppColors.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (entry.isSelf)
                        Container(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.neonTechAccent.withValues(
                              alpha: 0.18,
                            ),
                            borderRadius: AppRadii.chipRadius,
                          ),
                          child: Text(
                            isArabic ? 'أنت' : 'YOU',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.neonTechAccent,
                              fontWeight: FontWeight.w800,
                              fontSize: 9.5,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isArabic
                        ? 'مقر Lv.${entry.hqLevel} · قائد Lv.${entry.commanderLevel}'
                        : 'HQ Lv.${entry.hqLevel} · Cmd Lv.${entry.commanderLevel}',
                    style: AppTypography.tabular(
                      textTheme.labelSmall!.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  NumberFormatter.full(entry.score),
                  style: AppTypography.tabular(
                    textTheme.titleSmall!.copyWith(
                      color: category.accentColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  category.scoreLabel(isArabic: isArabic),
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PinnedMyRankFooter extends StatelessWidget {
  const _PinnedMyRankFooter({
    required this.entry,
    required this.totalPlayers,
    required this.category,
    required this.isArabic,
    required this.onTap,
    super.key,
  });

  final RankedPlayerEntry entry;
  final int totalPlayers;
  final RankingCategory category;
  final bool isArabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.hudPanelElevated,
        border: Border(
          top: BorderSide(
            color: AppColors.goldPrimary.withValues(alpha: 0.72),
            width: 1.2,
          ),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.cardRadius,
        child: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.xs,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: AppColors.neonTechAccent.withValues(alpha: 0.16),
                borderRadius: AppRadii.chipRadius,
                border: Border.all(
                  color: AppColors.neonTechAccent.withValues(alpha: 0.65),
                ),
              ),
              child: Text(
                isArabic
                    ? 'ترتيبك: #${entry.rank}'
                    : 'Your Rank: #${entry.rank}',
                style: AppTypography.tabular(
                  textTheme.labelMedium!.copyWith(
                    color: AppColors.neonTechAccent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    entry.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelLarge?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    isArabic
                        ? 'مقر Lv.${entry.hqLevel} · من $totalPlayers لاعب'
                        : 'HQ Lv.${entry.hqLevel} · of $totalPlayers players',
                    style: AppTypography.tabular(
                      textTheme.labelSmall!.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              NumberFormatter.full(entry.score),
              style: AppTypography.tabular(
                textTheme.titleSmall!.copyWith(
                  color: category.accentColor,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RankedPlayerDetailSheet extends StatelessWidget {
  const _RankedPlayerDetailSheet({
    required this.entry,
    required this.isArabic,
  });

  final RankedPlayerEntry entry;
  final bool isArabic;

  static Future<void> show(
    BuildContext context, {
    required RankedPlayerEntry entry,
    required bool isArabic,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) => _RankedPlayerDetailSheet(
        entry: entry,
        isArabic: isArabic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ProfileAvatarOption avatar = GearCatalog.avatarById(entry.avatarId);
    final ProfileFrameOption frame = GearCatalog.frameByKey(entry.frameKey);
    final ProfileTitleOption title = GearCatalog.titleByKey(entry.titleKey);

    return KomResponsiveSheetContainer(
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: AppSpacing.pagePadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.bgNightSky,
                      shape: BoxShape.circle,
                      border: Border.all(color: frame.borderColor, width: 1.8),
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        avatar.assetPath ?? GameAssets.hudExecAvatar,
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        filterQuality: FilterQuality.medium,
                        errorBuilder:
                            (BuildContext _, Object _, StackTrace? _) => Icon(
                          avatar.icon,
                          size: 22,
                          color: avatar.accentColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          entry.displayName,
                          style: textTheme.titleLarge,
                        ),
                        Text(
                          isArabic ? title.labelAr : title.labelEn,
                          style: textTheme.labelMedium?.copyWith(
                            color: AppColors.goldBright,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.goldPrimary.withValues(alpha: 0.18),
                      borderRadius: AppRadii.chipRadius,
                      border: Border.all(color: AppColors.goldPrimary),
                    ),
                    child: Text(
                      '#${entry.rank}',
                      style: AppTypography.tabular(
                        textTheme.titleSmall!.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              KomPanelCard(
                elevated: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _DetailStatLine(
                      icon: LucideIcons.shield,
                      color: AppColors.goldBright,
                      label: isArabic ? 'إجمالي القوة' : 'Total Power',
                      value: NumberFormatter.full(entry.totalPower),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _DetailStatLine(
                      icon: LucideIcons.atom,
                      color: AppColors.neonTechAccent,
                      label: isArabic ? 'قوة العلوم' : 'Science Power',
                      value: NumberFormatter.full(entry.sciencePower),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _DetailStatLine(
                      icon: LucideIcons.building2,
                      color: AppColors.statusSuccess,
                      label: isArabic ? 'مستوى الشركة الأم' : 'HQ Level',
                      value: 'Lv.${entry.hqLevel}',
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _DetailStatLine(
                      icon: LucideIcons.crown,
                      color: AppColors.goldPrimary,
                      label: isArabic ? 'القائد / VIP' : 'Commander / VIP',
                      value: 'Lv.${entry.commanderLevel} · VIP ${entry.vipLevel}',
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _DetailStatLine(
                      icon: LucideIcons.users,
                      color: AppColors.statusInfo,
                      label: isArabic ? 'التحالف' : 'Alliance',
                      value: entry.allianceName != null
                          ? '${entry.allianceTag != null ? '[${entry.allianceTag}] ' : ''}${entry.allianceName}'
                          : (isArabic ? 'مستقل' : 'Independent'),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: <Widget>[
                        const Icon(
                          LucideIcons.hash,
                          size: 15,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            isArabic ? 'كود القائد' : 'Commander Code',
                            style: textTheme.bodySmall,
                          ),
                        ),
                        Text(
                          entry.accountCode,
                          style: AppTypography.coordinates,
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          key: const Key('rankings_copy_player_code'),
                          tooltip: isArabic ? 'نسخ الكود' : 'Copy Code',
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: entry.accountCode),
                            );
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isArabic
                                        ? 'تم نسخ الكود: ${entry.accountCode}'
                                        : 'Copied code: ${entry.accountCode}',
                                  ),
                                ),
                              );
                          },
                          icon: const Icon(LucideIcons.copy, size: 16),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'حماية الموقع التكتيكي: يتم عرض الإحصائيات العامة فقط دون كشف إحداثيات الخريطة.'
                    : 'Tactical Privacy: Only public commander stats are shown without map coordinates.',
                textAlign: TextAlign.center,
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              KomSecondaryButton(
                label: isArabic ? 'إغلاق' : 'Close',
                isExpanded: true,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailStatLine extends StatelessWidget {
  const _DetailStatLine({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Row(
      children: <Widget>[
        Icon(icon, size: 16, color: color),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            label,
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: AppTypography.tabular(
              textTheme.labelLarge!.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
