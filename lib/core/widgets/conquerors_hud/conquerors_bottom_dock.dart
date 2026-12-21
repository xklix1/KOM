import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/chat/domain/chat_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Art-First Bottom Dock mounted directly over the rendered blank transparent
/// template `assets/images/ui/hud_bottom_template.png` (1344x348, aspect 3.862).
/// Transparent above the dock and portal dome so the City & World Map show cleanly.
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

  static const double _templateAspect = 1344 / 348;

  @override
  Widget build(BuildContext context) {
    final ChatMessage? preview = latestChatPreview;
    final String chatLine = preview == null
        ? (isArabic
            ? '[عام] البورصة: طوّر الشركة الأم لفتح مراحل أعلى.'
            : '[Global] Exchange: Upgrade HQ to unlock higher tiers.')
        : '[${preview.channel.label(isArabic: isArabic)}] ${preview.senderName}: ${preview.body}';

    final String portalCaption = isWorldMap
        ? (isArabic ? 'المدينة' : 'City')
        : (isArabic ? 'الخريطة' : 'World');
    final String portalSprite = isWorldMap
        ? GameAssets.buildingParentHq
        : GameAssets.hudWorldMapBtn;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double w = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final double h = (w / _templateAspect).clamp(96.0, 126.0);

        return SizedBox(
          width: w,
          height: h,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              // 1. Rendered AAA Transparent Bottom Dock Template
              Positioned.fill(
                child: Image.asset(
                  'assets/images/ui/hud_bottom_template.png',
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                      Container(color: const Color(0xFF0A1120)),
                ),
              ),

              // 2. Live Chat Ticker Bar (mounted inside upper recessed bevel bar)
              Positioned(
                left: w * 0.048,
                top: h * 0.115,
                width: w * 0.640,
                height: h * 0.195,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('hud_compact_chat_strip'),
                    onTap: onChatTap,
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            LucideIcons.messageSquare,
                            size: 12,
                            color: AppColors.goldBright,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              chatLine,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: AppColors.textPrimary,
                                    fontSize: 10.5,
                                    height: 1.1,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 3. Medallion Socket 1 — Alliance (الحلف)
              Positioned(
                left: w * 0.044,
                top: h * 0.450,
                width: w * 0.140,
                height: h * 0.510,
                child: _SocketOverlayTab(
                  key: const Key('dock_alliance_button'),
                  assetPath: GameAssets.hudAllianceCrest,
                  icon: LucideIcons.shield,
                  label: isArabic ? 'الحلف' : 'Alliance',
                  accentColor: const Color(0xFF72B6FF),
                  onTap: onAllianceTap,
                ),
              ),

              // 4. Medallion Socket 2 — Mail (البريد)
              Positioned(
                left: w * 0.216,
                top: h * 0.450,
                width: w * 0.140,
                height: h * 0.510,
                child: _SocketOverlayTab(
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

              // 5. Medallion Socket 3 — Bag (الحقيبة)
              Positioned(
                left: w * 0.387,
                top: h * 0.450,
                width: w * 0.140,
                height: h * 0.510,
                child: _SocketOverlayTab(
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

              // 6. Medallion Socket 4 — Heroes (الأبطال)
              Positioned(
                left: w * 0.558,
                top: h * 0.450,
                width: w * 0.140,
                height: h * 0.510,
                child: _SocketOverlayTab(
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

              // 7. Far-Right Protruding Octagonal Portal Dome (City <-> World Map)
              Positioned(
                left: w * 0.752,
                top: h * 0.135,
                width: w * 0.218,
                height: h * 0.775,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: isWorldMap
                        ? const Key('map_back_button')
                        : const Key('dock_world_map_orb'),
                    onTap: onToggleCityWorldTap,
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Expanded(
                            child: Center(
                              child: Image.asset(
                                portalSprite,
                                fit: BoxFit.contain,
                                errorBuilder: (
                                  BuildContext _,
                                  Object _,
                                  StackTrace? _,
                                ) =>
                                    Icon(
                                  isWorldMap
                                      ? LucideIcons.building2
                                      : LucideIcons.globe,
                                  size: 28,
                                  color: AppColors.goldBright,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xCC070E1A),
                              borderRadius: AppRadii.pillRadius,
                              border: Border.all(
                                color: AppColors.goldBright.withValues(
                                  alpha: 0.75,
                                ),
                                width: 0.9,
                              ),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                portalCaption,
                                maxLines: 1,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: AppColors.goldBright,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 9.5,
                                      height: 1.0,
                                    ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SocketOverlayTab extends StatelessWidget {
  const _SocketOverlayTab({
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
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: <Widget>[
            // Icon seated cleanly inside the painted gold medallion ring
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: assetPath != null
                  ? (clipOvalAsset
                      ? ClipOval(
                          child: Image.asset(
                            assetPath!,
                            width: 30,
                            height: 30,
                            fit: assetFit,
                            alignment: assetAlignment,
                            errorBuilder: (
                              BuildContext _,
                              Object _,
                              StackTrace? _,
                            ) =>
                                Icon(icon, size: 19, color: accentColor),
                          ),
                        )
                      : Image.asset(
                          assetPath!,
                          width: 26,
                          height: 26,
                          fit: assetFit,
                          alignment: assetAlignment,
                          errorBuilder: (
                            BuildContext _,
                            Object _,
                            StackTrace? _,
                          ) =>
                              Icon(icon, size: 19, color: accentColor),
                        ))
                  : Icon(icon, size: 19, color: accentColor),
            ),

            // Sleek bottom label pill sitting cleanly at bottom of socket
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xD9070D19),
                    borderRadius: AppRadii.pillRadius,
                    border: Border.all(
                      color: AppColors.goldPrimary.withValues(alpha: 0.45),
                      width: 0.7,
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: const Color(0xFFF6E7C3),
                            fontWeight: FontWeight.w800,
                            fontSize: 9.0,
                            height: 1.0,
                          ),
                    ),
                  ),
                ),
              ),
            ),

            // Unread / Bag count badge
            if (badgeCount > 0)
              Positioned(
                top: 0,
                right: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4.5,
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
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                          ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
