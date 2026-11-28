import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/chat/domain/chat_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ConquerorsBottomDock extends StatelessWidget {
  const ConquerorsBottomDock({
    required this.isArabic,
    required this.isWorldMap,
    required this.onToggleCityWorldTap,
    required this.onHeroesTap,
    required this.onBagTap,
    required this.onMailTap,
    required this.onAllianceTap,
    required this.onChatTap,
    this.latestChatPreview,
    this.bagBadgeCount = 0,
    this.unreadMailCount = 0,
    super.key,
  });

  final bool isArabic;
  final bool isWorldMap;
  final VoidCallback onToggleCityWorldTap;
  final VoidCallback onHeroesTap;
  final VoidCallback onBagTap;
  final VoidCallback onMailTap;
  final VoidCallback onAllianceTap;
  final VoidCallback onChatTap;
  final ChatMessage? latestChatPreview;
  final int bagBadgeCount;
  final int unreadMailCount;

  @override
  Widget build(BuildContext context) {
    final ChatMessage? preview = latestChatPreview;
    final String chatLine = preview == null
        ? (isArabic
            ? '[عام] البورصة: طوّر الشركة الأم لفتح مراحل أعلى.'
            : '[Global] Exchange: Upgrade HQ to unlock higher tiers.')
        : '[${preview.channel.label(isArabic: isArabic)}] ${preview.senderName}: ${preview.body}';

    return SizedBox(
      height: 112,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          // Live Chat Preview Strip above the dock bar
          PositionedDirectional(
            top: 2,
            start: 0,
            end: 0,
            height: 32,
            child: Material(
              color: const Color(0xFF0A0E17).withValues(alpha: 0.90),
              child: InkWell(
                key: const Key('hud_compact_chat_strip'),
                onTap: onChatTap,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: AppColors.goldPrimary.withValues(alpha: 0.55),
                        width: 1.0,
                      ),
                    ),
                  ),
                  child: Padding(
                    padding:
                        const EdgeInsetsDirectional.fromSTEB(92, 4, 12, 4),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          LucideIcons.messageSquare,
                          size: 13,
                          color: AppColors.goldBright,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            chatLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: AppColors.textPrimary,
                                      fontSize: 11.5,
                                    ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Main Conquerors Bottom Bronze-Gold Navigation Dock
          PositionedDirectional(
            top: 34,
            bottom: 0,
            start: 0,
            end: 0,
            child: Container(
              padding: const EdgeInsetsDirectional.fromSTEB(90, 4, 8, 4),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Color(0xFF2B2217),
                    Color(0xFF17110B),
                    Color(0xFF0A0805),
                  ],
                ),
                border: const Border(
                  top: BorderSide(color: AppColors.goldBright, width: 1.8),
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.78),
                    blurRadius: 12,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _ConquerorsDockTab(
                      key: const Key('dock_heroes_button'),
                      assetPath: GameAssets.heroInfantryTariq,
                      assetFit: BoxFit.cover,
                      assetAlignment: const Alignment(0, -0.78),
                      clipOvalAsset: true,
                      icon: LucideIcons.swords,
                      label: isArabic ? 'الأبطال' : 'Heroes',
                      accentColor: AppColors.goldBright,
                      onTap: onHeroesTap,
                    ),
                  ),
                  Expanded(
                    child: _ConquerorsDockTab(
                      key: const Key('dock_bag_button'),
                      assetPath: GameAssets.hudDockBag,
                      icon: LucideIcons.backpack,
                      label: isArabic ? 'الحقيبة' : 'Bag',
                      accentColor: const Color(0xFFE7B65A),
                      badgeCount: bagBadgeCount,
                      badgeColor: AppColors.statusSuccess,
                      onTap: onBagTap,
                    ),
                  ),
                  Expanded(
                    child: _ConquerorsDockTab(
                      key: const Key('dock_mail_button'),
                      assetPath: GameAssets.hudDockMail,
                      icon: LucideIcons.mail,
                      label: isArabic ? 'البريد' : 'Mail',
                      accentColor: const Color(0xFFF3EFE4),
                      badgeCount: unreadMailCount,
                      badgeColor: AppColors.statusDanger,
                      onTap: onMailTap,
                    ),
                  ),
                  Expanded(
                    child: _ConquerorsDockTab(
                      key: const Key('dock_alliance_button'),
                      assetPath: GameAssets.hudAllianceCrest,
                      icon: LucideIcons.shield,
                      label: isArabic ? 'الحلف' : 'Alliance',
                      accentColor: const Color(0xFF72B6FF),
                      onTap: onAllianceTap,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Protruding Start-Side Arched Golden Dome (City <-> World Map Toggle)
          PositionedDirectional(
            bottom: 2,
            start: 6,
            child: _DomeCityWorldButton(
              key: isWorldMap
                  ? const Key('map_back_button')
                  : const Key('dock_world_map_orb'),
              isWorldMap: isWorldMap,
              isArabic: isArabic,
              onTap: onToggleCityWorldTap,
            ),
          ),
        ],
      ),
    );
  }
}

class _ConquerorsDockTab extends StatelessWidget {
  const _ConquerorsDockTab({
    required this.icon,
    required this.label,
    required this.accentColor,
    required this.onTap,
    this.assetPath,
    this.assetFit = BoxFit.contain,
    this.assetAlignment = Alignment.center,
    this.clipOvalAsset = false,
    this.badgeCount = 0,
    this.badgeColor = AppColors.statusDanger,
    super.key,
  });

  final IconData icon;
  final String label;
  final Color accentColor;
  final VoidCallback onTap;
  final String? assetPath;
  final BoxFit assetFit;
  final AlignmentGeometry assetAlignment;
  final bool clipOvalAsset;
  final int badgeCount;
  final Color badgeColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.buttonRadius,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const RadialGradient(
                        colors: <Color>[
                          Color(0xFF473723),
                          Color(0xFF1F170E),
                        ],
                      ),
                      border: Border.all(
                        color: AppColors.goldPrimary.withValues(alpha: 0.78),
                        width: 1.3,
                      ),
                    ),
                    child: Center(
                      child: assetPath != null
                          ? (clipOvalAsset
                              ? ClipOval(
                                  child: Image.asset(
                                    assetPath!,
                                    width: 36,
                                    height: 36,
                                    fit: assetFit,
                                    alignment: assetAlignment,
                                    errorBuilder: (
                                      BuildContext _,
                                      Object _,
                                      StackTrace? _,
                                    ) =>
                                        Icon(icon, size: 20, color: accentColor),
                                  ),
                                )
                              : Image.asset(
                                  assetPath!,
                                  width: 28,
                                  height: 28,
                                  fit: assetFit,
                                  alignment: assetAlignment,
                                  errorBuilder: (
                                    BuildContext _,
                                    Object _,
                                    StackTrace? _,
                                  ) =>
                                      Icon(icon, size: 20, color: accentColor),
                                ))
                          : Icon(icon, size: 20, color: accentColor),
                    ),
                  ),
                  if (badgeCount > 0)
                    PositionedDirectional(
                      top: -4,
                      end: -6,
                      child: Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor,
                          borderRadius: AppRadii.pillRadius,
                          border: Border.all(color: AppColors.bgNightSky),
                        ),
                        child: Text(
                          badgeCount > 99 ? '99+' : '$badgeCount',
                          style: AppTypography.tabular(
                            Theme.of(context).textTheme.labelSmall!.copyWith(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: const Color(0xFFF5E9CA),
                      fontWeight: FontWeight.w800,
                      fontSize: 10.5,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DomeCityWorldButton extends StatelessWidget {
  const _DomeCityWorldButton({
    required this.isWorldMap,
    required this.isArabic,
    required this.onTap,
    super.key,
  });

  final bool isWorldMap;
  final bool isArabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String caption = isWorldMap
        ? (isArabic ? 'المدينة' : 'City')
        : (isArabic ? 'الخريطة' : 'World');
    final String spritePath = isWorldMap
        ? GameAssets.buildingParentHq
        : GameAssets.hudWorldMapBtn;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(38),
          bottom: Radius.circular(14),
        ),
        child: Container(
          width: 78,
          height: 92,
          padding: const EdgeInsetsDirectional.all(3),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Color(0xFFFFE59E),
                Color(0xFFC28E36),
                Color(0xFF704C18),
              ],
            ),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(40),
              bottom: Radius.circular(14),
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: AppColors.goldPrimary.withValues(alpha: 0.36),
                blurRadius: 12,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Color(0xFF1D3559),
                  Color(0xFF0E1A30),
                  Color(0xFF080E1B),
                ],
              ),
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(37),
                bottom: Radius.circular(11),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Image.asset(
                  spritePath,
                  width: 46,
                  height: 46,
                  fit: BoxFit.contain,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) {
                    return Icon(
                      isWorldMap ? LucideIcons.building2 : LucideIcons.globe,
                      size: 32,
                      color: AppColors.goldBright,
                    );
                  },
                ),
                const SizedBox(height: 2),
                Container(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.bgNightSky.withValues(alpha: 0.9),
                    borderRadius: AppRadii.pillRadius,
                    border: Border.all(
                      color: AppColors.goldBright.withValues(alpha: 0.65),
                      width: 0.9,
                    ),
                  ),
                  child: Text(
                    caption,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w900,
                          fontSize: 10.5,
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
