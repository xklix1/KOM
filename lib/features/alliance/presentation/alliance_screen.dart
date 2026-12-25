import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/aaa_tab_button.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/core/widgets/kom_skeleton.dart';
import 'package:kom/features/alliance/application/alliance_controller.dart';
import 'package:kom/features/alliance/domain/alliance_models.dart';
import 'package:kom/features/alliance/presentation/widgets/alliance_help_widgets.dart';
import 'package:kom/features/alliance/presentation/widgets/alliance_members_roster_tab.dart';
import 'package:kom/features/alliance/presentation/widgets/alliance_simplified_tabs.dart';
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
        unawaited(ref.read(allianceHubExtraProvider.notifier).refresh());
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _tagController.dispose();
    _descController.dispose();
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
      (
        key: const Key('alliance_tab_members'),
        label: isArabic ? 'الأعضاء' : 'Members',
      ),
      (
        key: const Key('alliance_tab_tech'),
        label: isArabic ? 'الأبحاث' : 'Tech',
      ),
      (
        key: const Key('alliance_tab_wars'),
        label: isArabic ? 'المعارك' : 'Wars',
      ),
      (
        key: const Key('alliance_tab_territory'),
        label: isArabic ? 'الأراضي' : 'Territory',
      ),
      (
        key: const Key('alliance_tab_shop'),
        label: isArabic ? 'المتجر' : 'Shop',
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

                // 3. Five Alliance Tabs (mounted with active/inactive art buttons)
                for (int i = 0; i < allianceTabs.length; i++)
                  Positioned(
                    left: w * (0.028 + i * 0.190),
                    top: h * 0.124,
                    width: w * 0.184,
                    height: h * 0.056,
                    child: AaaTabButton(
                      key: allianceTabs[i].key,
                      label: allianceTabs[i].label,
                      active: _selectedTab == i && state.myAlliance != null,
                      fontSize: 10,
                      onTap: state.myAlliance == null
                          ? null
                          : () => setState(() => _selectedTab = i),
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
                                  KomLoadingCrest(),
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
                          : () {
                              unawaited(
                                ref
                                    .read(allianceControllerProvider.notifier)
                                    .refreshAlliance(),
                              );
                              unawaited(
                                ref
                                    .read(allianceHubExtraProvider.notifier)
                                    .refresh(),
                              );
                            },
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

    if (_selectedTab == 1) {
      return AllianceTechDonateTab(isArabic: isArabic);
    }
    if (_selectedTab == 2) {
      return AllianceWarsAndRalliesTab(
        currentUserId: userId,
        isArabic: isArabic,
      );
    }
    if (_selectedTab == 3) {
      return AllianceTerritoryTab(isArabic: isArabic);
    }
    if (_selectedTab == 4) {
      return AllianceShopTab(isArabic: isArabic);
    }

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
              : null,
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
                            ? 'مرحباً بكم في التحالف — تعاونوا في الأبحاث والحشود للسيطرة على المملكة'
                            : 'Welcome to the Alliance — cooperate in tech and rallies'),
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
                  ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 8),
        // 3. Alliance Help Requests Card (Help All 1-tap)
        AllianceHelpSectionCard(isArabic: isArabic),

        const SizedBox(height: 8),
        // 4. Members & Ranks Roster (R5 - R1)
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
