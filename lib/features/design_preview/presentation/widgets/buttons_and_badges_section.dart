import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_action_badge.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ButtonsAndBadgesSection extends StatelessWidget {
  const ButtonsAndBadgesSection({
    required this.isArabic,
    required this.onActionTriggered,
    super.key,
  });

  final bool isArabic;
  final ValueChanged<String> onActionTriggered;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Icon(
              LucideIcons.sparkles,
              size: 18,
              color: AppColors.goldBright,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                isArabic
                    ? 'الأزرار وشارات التحكم الدائرية (48x48)'
                    : 'Buttons & Circular Action Badges (48x48)',
                style: textTheme.titleMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        KomPanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              KomPrimaryButton(
                label: isArabic ? 'ترقية الشركة الأم' : 'Upgrade Parent HQ',
                icon: LucideIcons.arrowUpRight,
                isExpanded: true,
                onPressed: () => onActionTriggered(
                  isArabic ? 'زر الإجراء الذهبي الأساسي' : 'Primary Gold Action',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  Expanded(
                    child: KomSecondaryButton(
                      label: isArabic ? 'التفاصيل' : 'Details',
                      icon: LucideIcons.info,
                      isExpanded: true,
                      onPressed: () => onActionTriggered(
                        isArabic ? 'زر ثانوي داكن' : 'Secondary Action',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: KomAccentButton(
                      label: isArabic ? 'تسريع تقني' : 'Tech Boost',
                      icon: LucideIcons.zap,
                      isExpanded: true,
                      onPressed: () => onActionTriggered(
                        isArabic ? 'زر التقنية النيون' : 'Neon Tech Action',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  Expanded(
                    child: KomDangerButton(
                      label: isArabic ? 'إلغاء' : 'Cancel',
                      icon: LucideIcons.trash2,
                      isExpanded: true,
                      onPressed: () => onActionTriggered(
                        isArabic ? 'زر التحذير والإلغاء' : 'Danger Action',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: KomPrimaryButton(
                      label: isArabic ? 'غير متاح' : 'Disabled',
                      isExpanded: true,
                      onPressed: null,
                    ),
                  ),
                ],
              ),
              const Divider(),
              Wrap(
                alignment: WrapAlignment.spaceAround,
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  KomActionBadge(
                    icon: LucideIcons.building2,
                    label: isArabic ? 'الشركة الأم' : 'HQ',
                    onTap: () => onActionTriggered(
                      isArabic ? 'شارة الشركة الأم' : 'HQ Badge',
                    ),
                  ),
                  KomActionBadge(
                    icon: LucideIcons.briefcase,
                    label: isArabic ? 'المشاريع' : 'Projects',
                    badgeCount: 2,
                    onTap: () => onActionTriggered(
                      isArabic ? 'شارة المشاريع' : 'Projects Badge',
                    ),
                  ),
                  KomActionBadge(
                    icon: LucideIcons.shield,
                    label: isArabic ? 'العتاد' : 'Gear',
                    accentColor: AppColors.neonTechAccent,
                    onTap: () => onActionTriggered(
                      isArabic ? 'شارة العتاد' : 'Gear Badge',
                    ),
                  ),
                  KomActionBadge(
                    icon: LucideIcons.messageSquare,
                    label: isArabic ? 'الدردشة' : 'Chat',
                    badgeCount: 5,
                    onTap: () => onActionTriggered(
                      isArabic ? 'شارة الدردشة' : 'Chat Badge',
                    ),
                  ),
                  KomActionBadge(
                    icon: LucideIcons.landmark,
                    label: isArabic ? 'البنك' : 'Bank',
                    onTap: () => onActionTriggered(
                      isArabic ? 'شارة البنك' : 'Bank Badge',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
