import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_skeleton.dart';
import 'package:kom/features/alliance/application/alliance_controller.dart';
import 'package:kom/features/alliance/domain/alliance_models.dart';
import 'package:kom/features/alliance/presentation/widgets/alliance_members_roster_tab.dart';
import 'package:kom/features/alliance/presentation/widgets/alliance_rallies_panel.dart';
import 'package:kom/features/alliance/presentation/widgets/alliance_wars_tab.dart';
import 'package:kom/features/alliance/presentation/widgets/sovereign_projects_tab.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AllianceScreen extends ConsumerStatefulWidget {
  const AllianceScreen({super.key});

  @override
  ConsumerState<AllianceScreen> createState() => _AllianceScreenState();
}

class _AllianceScreenState extends ConsumerState<AllianceScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _tagController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _donateCashController = TextEditingController();
  final TextEditingController _donateDmController = TextEditingController();

  Timer? _ticker;
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      final PlayerProfile? profile = ref.read(hqControllerProvider).profile ??
          ref.read(bootControllerProvider).playerProfile;
      if (profile != null && profile.id.isNotEmpty) {
        unawaited(
          ref.read(allianceControllerProvider.notifier).initializeAlliance(
                userId: profile.id,
                fallbackProfile: profile,
              ),
        );
      }
    });

    _ticker = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (!mounted) {
        return;
      }
      final AllianceState state = ref.read(allianceControllerProvider);
      if (state.myAlliance != null &&
          _selectedTab == 1 &&
          state.projects.values
              .any((p) => p.isActive)) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _nameController.dispose();
    _tagController.dispose();
    _descController.dispose();
    _donateCashController.dispose();
    _donateDmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AllianceState state = ref.watch(allianceControllerProvider);
    final HqState hqState = ref.watch(hqControllerProvider);
    ref.watch(serverTimeProvider);
    final DateTime serverNowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;

    final PlayerProfile? profile = state.profile ??
        hqState.profile ??
        ref.watch(bootControllerProvider).playerProfile;
    final int playerHqLevel = hqState.buildings.isNotEmpty
        ? hqState.parentHqLevel
        : (profile?.hqLevel ?? 1);

    final List<({Key key, String label})> allianceTabs =
        <({Key key, String label})>[
      (key: const Key('alliance_tab_overview'), label: isArabic ? 'المقر' : 'HQ'),
      (
        key: const Key('alliance_tab_sovereign'),
        label: isArabic ? 'المشاريع' : 'Projects',
      ),
      (key: const Key('alliance_tab_wars'), label: isArabic ? 'الحروب' : 'Wars'),
      (
        key: const Key('alliance_tab_members'),
        label: isArabic ? 'الأعضاء' : 'Members',
      ),
      (
        key: const Key('alliance_tab_rallies'),
        label: isArabic ? 'الحشود' : 'Rallies',
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF060A12),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double w = constraints.maxWidth;
            final double h = constraints.maxHeight;

            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // 1. Rendered AAA Blank Tactical Vault Template
                Positioned.fill(
                  child: Image.asset(
                    'assets/images/ui/bag_screen_template.jpg',
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                        const ColoredBox(color: Color(0xFF0A101B)),
                  ),
                ),

                // 2. Top Header Title + Top-Right Back Button (inside painted bevel)
                Positioned(
                  left: w * 0.04,
                  top: h * 0.008,
                  width: w * 0.78,
                  height: h * 0.062,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        state.myAlliance != null
                            ? '[${state.myAlliance!.tag}] ${state.myAlliance!.name}'
                            : (isArabic ? 'مقر التحالف' : 'Alliance Hub'),
                        style: textTheme.titleLarge?.copyWith(
                          color: const Color(0xFFF6E7C3),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: w * 0.83,
                  top: h * 0.006,
                  width: w * 0.16,
                  height: h * 0.064,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => Navigator.of(context).maybePop(),
                      borderRadius: BorderRadius.circular(8),
                      child: const Center(
                        child: Icon(
                          LucideIcons.arrowRight,
                          color: Color(0xFFF6E7C3),
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),

                // 3. Five Alliance Tabs (mounted directly inside the 5 painted chamfered tabs!)
                for (int i = 0; i < allianceTabs.length; i++)
                  Positioned(
                    left: w * (0.032 + i * 0.190),
                    top: h * 0.128,
                    width: w * 0.178,
                    height: h * 0.048,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: allianceTabs[i].key,
                        onTap: state.myAlliance == null
                            ? null
                            : () => setState(() => _selectedTab = i),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          decoration: _selectedTab == i &&
                                  state.myAlliance != null
                              ? BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppColors.goldBright,
                                    width: 1.4,
                                  ),
                                  color: AppColors.goldPrimary.withValues(
                                    alpha: 0.22,
                                  ),
                                )
                              : null,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              allianceTabs[i].label,
                              style: textTheme.labelSmall?.copyWith(
                                color: _selectedTab == i &&
                                        state.myAlliance != null
                                    ? const Color(0xFFFFF8E1)
                                    : AppColors.textSecondary,
                                fontWeight: FontWeight.w900,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                // 4. Main Scrollable Alliance Content Vault (inside painted vault frame!)
                Positioned(
                  left: w * 0.056,
                  top: h * 0.232,
                  width: w * 0.888,
                  height: h * 0.556,
                  child: Column(
                    children: <Widget>[
                      if (state.isOffline) const KomOfflineBanner(),
                      if (state.errorMessage != null ||
                          state.feedbackMessage != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsetsDirectional.all(6),
                            decoration: BoxDecoration(
                              color: (state.errorMessage != null
                                      ? AppColors.statusDanger
                                      : AppColors.statusSuccess)
                                  .withValues(alpha: 0.18),
                              borderRadius: AppRadii.chipRadius,
                              border: Border.all(
                                color: state.errorMessage != null
                                    ? AppColors.statusDanger
                                    : AppColors.statusSuccess,
                              ),
                            ),
                            child: Text(
                              state.errorMessage ?? state.feedbackMessage!,
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      Expanded(
                        child: state.isLoading &&
                                state.myAlliance == null &&
                                state.directory.isEmpty
                            ? const Column(
                                children: <Widget>[
                                  KomSkeletonCard(),
                                  SizedBox(height: AppSpacing.md),
                                  KomSkeletonCard(),
                                ],
                              )
                            : SingleChildScrollView(
                                padding: const EdgeInsets.all(6),
                                child: state.myAlliance == null
                                    ? _buildNoAllianceView(
                                        context,
                                        state: state,
                                        profile: profile,
                                        isArabic: isArabic,
                                      )
                                    : _buildMemberView(
                                        context,
                                        state: state,
                                        alliance: state.myAlliance!,
                                        profile: profile,
                                        playerHqLevel: playerHqLevel,
                                        serverNowUtc: serverNowUtc,
                                        isArabic: isArabic,
                                      ),
                              ),
                      ),
                    ],
                  ),
                ),

                // 5. Bottom 2 Action Plates (Refresh + Alliance Chat)
                Positioned(
                  left: w * 0.112,
                  top: h * 0.900,
                  width: w * 0.358,
                  height: h * 0.054,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: state.isSubmitting
                          ? null
                          : () => ref
                              .read(allianceControllerProvider.notifier)
                              .refreshAlliance(),
                      borderRadius: BorderRadius.circular(8),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            isArabic ? 'تحديث التحالف' : 'Refresh',
                            style: textTheme.labelMedium?.copyWith(
                              color: const Color(0xFFF6E7C3),
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: w * 0.528,
                  top: h * 0.900,
                  width: w * 0.358,
                  height: h * 0.054,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => GoRouter.maybeOf(context)?.push('/chat'),
                      borderRadius: BorderRadius.circular(8),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            isArabic ? 'دردشة التحالف' : 'Alliance Chat',
                            style: textTheme.labelMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              shadows: const <Shadow>[
                                Shadow(color: Colors.black87, blurRadius: 4),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildNoAllianceView(
    BuildContext context, {
    required AllianceState state,
    required PlayerProfile? profile,
    required bool isArabic,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int createCost = state.globalConfig.allianceCreateCostCash;
    final int playerCash = profile?.cash ?? 0;
    final bool canAffordCreate = playerCash >= createCost;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        KomPanelCard(
          key: const Key('alliance_create_card'),
          elevated: true,
          borderColor: AppColors.goldPrimary,
          startAccentColor: AppColors.goldBright,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                isArabic ? 'تأسيس تحالف تجاري جديد' : 'Establish New Alliance',
                style: textTheme.titleMedium?.copyWith(
                  color: AppColors.goldBright,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'اجمع الشركاء لتمويل المشاريع السيادية الخمسة وتوزيع أرباح الكاش والسبائك.'
                    : 'Unite corporate partners to fund the 5 Sovereign Projects and earn Cash & Bullion dividends.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const Key('alliance_name_field'),
                controller: _nameController,
                maxLength: 40,
                decoration: InputDecoration(
                  labelText: isArabic ? 'اسم التحالف' : 'Alliance Name',
                  hintText: isArabic ? 'تحالف قمة النيل' : 'Nile Summit Holdings',
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                key: const Key('alliance_tag_field'),
                controller: _tagController,
                maxLength: 5,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                ],
                decoration: InputDecoration(
                  labelText: isArabic ? 'رمز التحالف (2-5 أحرف)' : 'Tag (2-5 chars)',
                  hintText: 'NILE',
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                key: const Key('alliance_desc_field'),
                controller: _descController,
                maxLength: 140,
                decoration: InputDecoration(
                  labelText: isArabic ? 'وصف مختصر' : 'Description',
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isArabic
                    ? 'رسوم التأسيس: ${NumberFormatter.full(createCost)} كاش (رصيدك: ${NumberFormatter.compact(playerCash)})'
                    : 'Creation Fee: ${NumberFormatter.full(createCost)} Cash (Balance: ${NumberFormatter.compact(playerCash)})',
                style: AppTypography.tabular(
                  textTheme.labelMedium!.copyWith(
                    color: canAffordCreate
                        ? AppColors.statusSuccess
                        : AppColors.statusDanger,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              KomPrimaryButton(
                key: const Key('alliance_create_button'),
                label: state.isSubmitting
                    ? (isArabic ? 'جارٍ التأسيس...' : 'Creating...')
                    : (isArabic ? 'تأسيس التحالف' : 'Create Alliance'),
                icon: LucideIcons.shieldPlus,
                isExpanded: true,
                onPressed: state.isSubmitting
                    ? null
                    : () {
                        final String name = _nameController.text.trim();
                        final String tag = _tagController.text.trim().toUpperCase();
                        final String desc = _descController.text.trim();
                        unawaited(
                          ref.read(allianceControllerProvider.notifier).createAlliance(
                                name: name,
                                tag: tag,
                                description: desc,
                              ),
                        );
                      },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          isArabic ? 'التحالفات المفتوحة للانضمام' : 'Open Alliances Directory',
          style: textTheme.titleSmall?.copyWith(color: AppColors.goldBright),
        ),
        const SizedBox(height: AppSpacing.xs),
        if (state.directory.isEmpty)
          KomPanelCard(
            child: Text(
              isArabic
                  ? 'لا توجد تحالفات متاحة حاليا. بادر بتأسيس أول تحالف!'
                  : 'No open alliances listed yet. Create the first one above!',
              style: textTheme.bodySmall,
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: state.directory.length,
            separatorBuilder: (BuildContext _, int _) =>
                const SizedBox(height: AppSpacing.xs),
            itemBuilder: (BuildContext context, int index) {
              final AllianceInfo item = state.directory[index];
              return KomPanelCard(
                padding: AppSpacing.compactPadding,
                child: Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.goldPrimary.withValues(alpha: 0.16),
                        borderRadius: AppRadii.chipRadius,
                        border: Border.all(color: AppColors.goldBright),
                      ),
                      child: Text(
                        item.tag,
                        style: AppTypography.tabular(
                          textTheme.labelMedium!.copyWith(
                            color: AppColors.goldBright,
                            fontWeight: FontWeight.w800,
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
                            item.name,
                            style: textTheme.titleSmall?.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            isArabic
                                ? 'الأعضاء: ${item.memberCount}/${item.maxMembers} | القوة: ${NumberFormatter.compact(item.totalPower)}'
                                : 'Members: ${item.memberCount}/${item.maxMembers} | Power: ${NumberFormatter.compact(item.totalPower)}',
                            style: AppTypography.tabular(textTheme.bodySmall!),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    KomSecondaryButton(
                      key: Key('alliance_join_${item.id}'),
                      label: isArabic ? 'انضمام' : 'Join',
                      onPressed: (item.isFull || state.isSubmitting)
                          ? null
                          : () => ref
                              .read(allianceControllerProvider.notifier)
                              .joinAlliance(item.id),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildMemberView(
    BuildContext context, {
    required AllianceState state,
    required AllianceInfo alliance,
    required PlayerProfile? profile,
    required int playerHqLevel,
    required DateTime serverNowUtc,
    required bool isArabic,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String userId = profile?.id ?? '';

    final AllianceMember? leader = state.members.cast<AllianceMember?>().firstWhere(
          (AllianceMember? m) => m?.role == AllianceRole.r5,
          orElse: () => state.members.isNotEmpty ? state.members.first : null,
        );
    final AllianceMember? myMember = state.members.cast<AllianceMember?>().firstWhere(
          (AllianceMember? m) => m?.userId == userId,
          orElse: () => null,
        );
    final bool canEditAnnouncement =
        alliance.leaderId == userId || (myMember?.role.isOfficerOrAbove ?? false);
    final String leaderName = leader?.displayName ?? (isArabic ? 'القائد' : 'Leader');
    final int activeProjectCount =
        state.projects.values.where((p) => p.isActive).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // 1. Tactical Command + Royal Gold Alliance Header Card
        Container(
          key: const Key('alliance_summary_card'),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[Color(0xFF172133), Color(0xFF0E141F)],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.goldPrimary.withValues(alpha: 0.7),
              width: 1.4,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.goldPrimary.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.goldBright),
                          ),
                          child: Text(
                            '[${alliance.tag}]',
                            style: AppTypography.tabular(
                              textTheme.labelSmall!.copyWith(
                                color: AppColors.goldBright,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            alliance.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: <Widget>[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: Image.asset(
                            AllianceRole.r5.badgeAsset,
                            width: 18,
                            height: 18,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            isArabic
                                ? 'R5 زعيم الحلف: $leaderName'
                                : 'R5 Leader: $leaderName',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isArabic
                          ? 'المشاريع السيادية النشطة: $activeProjectCount/5'
                          : 'Active Sovereign Projects: $activeProjectCount/5',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Divider(
                        height: 1,
                        color: Color(0xFF28354B),
                      ),
                    ),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: <Widget>[
                        _ConquerorsInfoRow(
                          icon: LucideIcons.users,
                          label: '${alliance.memberCount}/${alliance.maxMembers}',
                        ),
                        _ConquerorsInfoRow(
                          icon: LucideIcons.swords,
                          label: NumberFormatter.compact(alliance.totalPower),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: <Widget>[
                        _SummaryMetricPill(
                          icon: LucideIcons.coins,
                          label: NumberFormatter.compact(alliance.treasuryCash),
                          color: AppColors.goldBright,
                        ),
                        _SummaryMetricPill(
                          icon: LucideIcons.atom,
                          label: NumberFormatter.full(alliance.treasuryDarkMatter),
                          color: AppColors.neonTechAccent,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Image.asset(
                    GameAssets.hudAllianceCrest,
                    width: 88,
                    height: 96,
                    fit: BoxFit.contain,
                    errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                        const Icon(
                      LucideIcons.shield,
                      size: 64,
                      color: AppColors.goldBright,
                    ),
                  ),
                  const SizedBox(height: 4),
                  InkWell(
                    key: const Key('alliance_leave_button'),
                    onTap: state.isSubmitting
                        ? null
                        : () => _confirmLeave(context, isArabic),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A1F2B),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.statusDanger.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(
                            LucideIcons.logOut,
                            size: 11,
                            color: AppColors.statusDanger,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isArabic ? 'مغادرة' : 'Leave',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 8),
        // 2. Announcement / Bulletin Strip (R5/R4 can edit)
        InkWell(
          onTap: canEditAnnouncement
              ? () => _showEditAnnouncementDialog(context, alliance, isArabic)
              : () => setState(() => _selectedTab = 3),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF0E1522),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.neonTechAccent.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.goldPrimary.withValues(alpha: 0.16),
                  ),
                  child: const Icon(
                    LucideIcons.megaphone,
                    size: 13,
                    color: AppColors.goldBright,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    alliance.description.isNotEmpty
                        ? alliance.description
                        : (isArabic
                            ? 'التحالف جاهز لتنفيذ المشاريع والحشود — اضغط لإدارة الأعضاء'
                            : 'Alliance ready for rallies and sovereign projects'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (canEditAnnouncement)
                  const Icon(
                    LucideIcons.pencil,
                    size: 14,
                    color: AppColors.goldBright,
                  )
                else
                  const Icon(
                    LucideIcons.chevronLeft,
                    size: 16,
                    color: AppColors.neonTechAccent,
                  ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 8),
        if (_selectedTab == 0)
          _buildOverviewTab(
            context,
            state: state,
            alliance: alliance,
            profile: profile,
            activeProjectCount: activeProjectCount,
            isArabic: isArabic,
          )
        else if (_selectedTab == 3)
          AllianceMembersRosterTab(
            alliance: alliance,
            members: state.members,
            currentUserId: userId,
            serverNowUtc: serverNowUtc,
            isArabic: isArabic,
            isSubmitting: state.isSubmitting,
            onSetRank: (String targetUserId, AllianceRole newRank) async {
              await ref
                  .read(allianceControllerProvider.notifier)
                  .setMemberRank(targetUserId: targetUserId, newRank: newRank);
            },
            onTransferLeadership: (String targetUserId) async {
              await ref
                  .read(allianceControllerProvider.notifier)
                  .transferLeadership(targetUserId);
            },
            onKickMember: (String targetUserId) async {
              await ref
                  .read(allianceControllerProvider.notifier)
                  .kickMember(targetUserId);
            },
          )
        else if (_selectedTab == 1)
          SovereignProjectsTab(
            state: state,
            alliance: alliance,
            userId: userId,
            playerHqLevel: playerHqLevel,
            playerCash: profile?.cash ?? 0,
            playerDarkMatter: profile?.darkMatter ?? 0,
            serverNowUtc: serverNowUtc,
            isArabic: isArabic,
            onContribute: (String key, int cash, int dm) async {
              await ref
                  .read(allianceControllerProvider.notifier)
                  .contributeToProject(
                    projectKey: key,
                    cashAmount: cash,
                    darkMatterAmount: dm,
                  );
            },
            onClaim: (String key) async {
              await ref
                  .read(allianceControllerProvider.notifier)
                  .claimProjectDividend(key);
            },
          )
        else if (_selectedTab == 4)
          AllianceRalliesPanel(
            currentUserId: userId,
            isArabic: isArabic,
          )
        else
          AllianceWarsTab(
            myAlliance: alliance,
            canManageWar: alliance.leaderId == userId ||
                state.members.any(
                  (AllianceMember m) =>
                      m.userId == userId && m.role.isOfficerOrAbove,
                ),
            directory: state.directory,
            isArabic: isArabic,
          ),
      ],
    );
  }

  Widget _buildOverviewTab(
    BuildContext context, {
    required AllianceState state,
    required AllianceInfo alliance,
    required PlayerProfile? profile,
    required int activeProjectCount,
    required bool isArabic,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Conquerors Illustrated Banner Cards
        _AllianceIllustratedBanner(
          title: isArabic ? 'قاعة الحرب' : 'War Hall & Rallies',
          subtitle: isArabic ? 'إدارة الحشود والقوات المشتركة' : 'Manage rallies & war sorties',
          imageAsset: GameAssets.heroInfantryTariq,
          gradientColors: const <Color>[Color(0xFF4A1B16), Color(0xFF181415)],
          onTap: () => context.push('/combat?tab=ops'),
        ),
        const SizedBox(height: 7),
        _AllianceIllustratedBanner(
          title: isArabic ? 'أراضي الحلف' : 'Alliance Territory',
          subtitle: isArabic ? 'استكشاف الخريطة ومعالم السيطرة' : 'Explore World Map & sectors',
          imageAsset: GameAssets.nightMetropolisBg,
          gradientColors: const <Color>[Color(0xFF2D2518), Color(0xFF141820)],
          onTap: () => context.push('/world-map'),
        ),
        const SizedBox(height: 7),
        _AllianceIllustratedBanner(
          title: isArabic ? 'التقنية والتبرع السيادي' : 'Sovereign Tech & Projects',
          subtitle: isArabic ? 'التمويل والأرباح اليومية للتحالف' : 'Fund megaprojects & dividends',
          imageAsset: GameAssets.buildingResearchCenter,
          badgeCount: activeProjectCount,
          gradientColors: const <Color>[Color(0xFF433113), Color(0xFF151820)],
          onTap: () => setState(() => _selectedTab = 1),
        ),
        const SizedBox(height: 7),
        _AllianceIllustratedBanner(
          title: isArabic ? 'متجر وهدايا الحلف' : 'Alliance Store & Bullion',
          subtitle: isArabic ? 'سبائك الذهب والتجهيزات الاستراتيجية' : 'Bullion Vault & strategic crates',
          imageAsset: GameAssets.hudBullion,
          gradientColors: const <Color>[Color(0xFF3A2910), Color(0xFF16161C)],
          onTap: () => context.push('/store'),
        ),
        const SizedBox(height: 7),
        _AllianceIllustratedBanner(
          title: isArabic ? 'تصنيفات الحلف' : 'Alliance Rankings',
          subtitle: isArabic ? 'ترتيب القوة والسيطرة على السيرفر' : 'Kingdom power leaderboard',
          imageAsset: GameAssets.hudAllianceEmblem,
          gradientColors: const <Color>[Color(0xFF1A2D28), Color(0xFF121821)],
          onTap: () => context.push('/rankings'),
        ),
        const SizedBox(height: 12),

        // Inline Alliance Treasury Donation (preserves direct UX & tests)
        KomPanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                isArabic ? 'التبرع لخزينة التحالف' : 'Donate to Alliance Treasury',
                style: textTheme.titleSmall?.copyWith(color: AppColors.goldBright),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: const Key('alliance_donate_cash_field'),
                      controller: _donateCashController,
                      keyboardType: TextInputType.number,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      decoration: InputDecoration(
                        labelText: isArabic ? 'كاش' : 'Cash',
                        hintText: '10000',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: TextField(
                      key: const Key('alliance_donate_dm_field'),
                      controller: _donateDmController,
                      keyboardType: TextInputType.number,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      decoration: InputDecoration(
                        labelText: isArabic ? 'مادة مظلمة' : 'Dark Matter',
                        hintText: '0',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              KomPrimaryButton(
                key: const Key('alliance_donate_button'),
                label: state.isSubmitting
                    ? (isArabic ? 'جارٍ الإرسال...' : 'Sending...')
                    : (isArabic ? 'إيداع في الخزينة' : 'Deposit to Treasury'),
                icon: LucideIcons.coins,
                isExpanded: true,
                onPressed: state.isSubmitting
                    ? null
                    : () {
                        final int cash =
                            int.tryParse(_donateCashController.text.trim()) ?? 0;
                        final int dm =
                            int.tryParse(_donateDmController.text.trim()) ?? 0;
                        if (cash <= 0 && dm <= 0) {
                          return;
                        }
                        unawaited(
                          ref
                              .read(allianceControllerProvider.notifier)
                              .donateToTreasury(
                                cashAmount: cash,
                                darkMatterAmount: dm,
                              ),
                        );
                      },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _selectedTab = 3),
          child: Container(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                colors: <Color>[Color(0xFF172336), Color(0xFF0E1522)],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.goldPrimary.withValues(alpha: 0.65),
              ),
            ),
            child: Row(
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(
                    AllianceRole.r5.badgeAsset,
                    width: 34,
                    height: 34,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        isArabic
                            ? 'قائمة الأعضاء والرتب (R5 – R1)'
                            : 'Alliance Members & Ranks (R5 - R1)',
                        style: textTheme.titleSmall?.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        isArabic
                            ? '${state.members.length} عضو — ترقية، تنزيل، نقل قيادة، وعرض البروفايل'
                            : '${state.members.length} members — manage ranks, transfer R5 & view profiles',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  LucideIcons.chevronLeft,
                  size: 18,
                  color: AppColors.goldBright,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showEditAnnouncementDialog(
    BuildContext context,
    AllianceInfo alliance,
    bool isArabic,
  ) async {
    final TextEditingController ctrl =
        TextEditingController(text: alliance.description);
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF131B2A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.goldPrimary),
          ),
          title: Text(
            isArabic ? 'تعديل إعلان التحالف' : 'Edit Alliance Announcement',
            style: const TextStyle(color: AppColors.goldBright),
          ),
          content: TextField(
            controller: ctrl,
            maxLength: 240,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: isArabic
                  ? 'اكتب رسالة أو تعليمات التحالف للأعضاء...'
                  : 'Write alliance announcement...',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(isArabic ? 'إلغاء' : 'Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.goldPrimary,
                foregroundColor: Colors.black,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(isArabic ? 'حفظ' : 'Save'),
            ),
          ],
        );
      },
    );
    if (saved == true && mounted) {
      await ref
          .read(allianceControllerProvider.notifier)
          .updateAnnouncement(ctrl.text);
    }
    ctrl.dispose();
  }

  Future<void> _confirmLeave(BuildContext context, bool isArabic) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.hudPanelElevated,
          title: Text(isArabic ? 'تأكيد مغادرة التحالف' : 'Leave Alliance?'),
          content: Text(
            isArabic
                ? 'هل تريد بالتأكيد مغادرة التحالف الحالي؟ إذا كنت آخر عضو سيتم حل التحالف.'
                : 'Are you sure you want to leave the current alliance? If you are the last member, it will be disbanded.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(isArabic ? 'تراجع' : 'Cancel'),
            ),
            KomSecondaryButton(
              key: const Key('alliance_confirm_leave_button'),
              label: isArabic ? 'مغادرة' : 'Leave',
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await ref.read(allianceControllerProvider.notifier).leaveAlliance();
    }
  }
}

class _SummaryMetricPill extends StatelessWidget {
  const _SummaryMetricPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTypography.tabular(
              Theme.of(context).textTheme.labelSmall!.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConquerorsInfoRow extends StatelessWidget {
  const _ConquerorsInfoRow({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 13, color: const Color(0xFFB5A78C)),
        const SizedBox(width: 6),
        Text(
          label,
          style: AppTypography.tabular(
            const TextStyle(
              color: Color(0xFFE5DFD0),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _AllianceIllustratedBanner extends StatelessWidget {
  const _AllianceIllustratedBanner({
    required this.title,
    required this.subtitle,
    required this.imageAsset,
    required this.gradientColors,
    required this.onTap,
    this.badgeCount = 0,
  });

  final String title;
  final String subtitle;
  final String imageAsset;
  final List<Color> gradientColors;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 68,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: const Color(0xFF8C734B),
              width: 1.2,
            ),
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: gradientColors,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // Painted art vignette on the start half fading gracefully into gradient
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: 0.56,
                    heightFactor: 1.0,
                    child: ShaderMask(
                      shaderCallback: (Rect bounds) => const LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: <Color>[Colors.white, Colors.transparent],
                        stops: <double>[0.45, 1.0],
                      ).createShader(bounds),
                      blendMode: BlendMode.dstIn,
                      child: Image.asset(
                        imageAsset,
                        fit: BoxFit.cover,
                        errorBuilder:
                            (BuildContext _, Object _, StackTrace? _) =>
                                const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 16, 8),
                  child: Row(
                    children: <Widget>[
                      const Spacer(),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Text(
                            title,
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(
                                  color: const Color(0xFFF6ECD8),
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: const Color(0xFFC8B99D),
                                  fontSize: 10.5,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (badgeCount > 0)
                  PositionedDirectional(
                    top: 6,
                    start: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDC2626),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.white70, width: 0.8),
                      ),
                      child: Text(
                        '$badgeCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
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
