import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/chat/domain/chat_models.dart';
import 'package:kom/features/gear/domain/gear_catalog.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ChatMessageBubble extends StatelessWidget {
  const ChatMessageBubble({
    required this.message,
    required this.isMine,
    required this.isArabic,
    required this.onActionsTap,
    super.key,
  });

  final ChatMessage message;
  final bool isMine;
  final bool isArabic;
  final VoidCallback onActionsTap;

  String _formatUtcTime(DateTime utc) {
    final DateTime local = utc.toLocal();
    final String hh = local.hour.toString().padLeft(2, '0');
    final String mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ProfileAvatarOption avatar =
        GearCatalog.avatarById(message.senderAvatarId);
    final ProfileTitleOption title =
        GearCatalog.titleByKey(message.senderTitleKey);
    final ProfileFrameOption frame =
        GearCatalog.frameByKey(message.senderFrameKey);

    return Align(
      alignment:
          isMine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Container(
          padding: const EdgeInsetsDirectional.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: isMine
                ? AppColors.goldPrimary.withValues(alpha: 0.14)
                : AppColors.hudPanelDark,
            borderRadius: AppRadii.cardRadius,
            border: Border.all(
              color: isMine
                  ? AppColors.goldPrimary.withValues(alpha: 0.7)
                  : frame.borderColor.withValues(alpha: 0.6),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.hudPanelElevated,
                      border: Border.all(color: frame.borderColor, width: 1.3),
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
                          size: 15,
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
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                message.senderName,
                                style: textTheme.labelLarge?.copyWith(
                                  color: isMine
                                      ? AppColors.goldBright
                                      : AppColors.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: frame.borderColor.withValues(alpha: 0.16),
                                borderRadius: AppRadii.chipRadius,
                              ),
                              child: Text(
                                isArabic ? title.labelAr : title.labelEn,
                                style: textTheme.labelSmall?.copyWith(
                                  color: AppColors.goldBright,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${message.senderAccountCode}  ${_formatUtcTime(message.createdAtUtc)}',
                          style: AppTypography.tabular(
                            textTheme.labelSmall!,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!isMine)
                    IconButton(
                      key: Key('message_actions_${message.id}'),
                      tooltip: isArabic ? 'خيارات الرسالة' : 'Message Actions',
                      onPressed: onActionsTap,
                      icon: const Icon(
                        LucideIcons.ellipsisVertical,
                        size: 18,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                message.body,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
