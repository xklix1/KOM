import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/chat/application/chat_controller.dart';
import 'package:kom/features/chat/domain/chat_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ChatMessageActionsSheet extends StatelessWidget {
  const ChatMessageActionsSheet({
    required this.message,
    required this.isArabic,
    required this.onDirectMessage,
    required this.onReport,
    required this.onBlock,
    super.key,
  });

  final ChatMessage message;
  final bool isArabic;
  final VoidCallback onDirectMessage;
  final VoidCallback onReport;
  final VoidCallback onBlock;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: AppSpacing.pagePadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(message.senderName, style: textTheme.titleMedium),
                      Text(
                        message.senderAccountCode,
                        style: AppTypography.tabular(textTheme.labelSmall!),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.x),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            KomSecondaryButton(
              key: const Key('action_dm_user'),
              label: isArabic ? 'مراسلة خاصة' : 'Send Direct Message',
              icon: LucideIcons.atSign,
              isExpanded: true,
              onPressed: () {
                Navigator.of(context).pop();
                onDirectMessage();
              },
            ),
            const SizedBox(height: AppSpacing.xs),
            KomSecondaryButton(
              key: const Key('action_report_message'),
              label: isArabic ? 'إبلاغ عن الرسالة' : 'Report Message',
              icon: LucideIcons.flag,
              isExpanded: true,
              onPressed: () {
                Navigator.of(context).pop();
                onReport();
              },
            ),
            const SizedBox(height: AppSpacing.xs),
            KomDangerButton(
              key: const Key('action_block_user'),
              label: isArabic ? 'حظر هذا اللاعب' : 'Block User',
              icon: LucideIcons.userX,
              isExpanded: true,
              onPressed: () {
                Navigator.of(context).pop();
                onBlock();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class ReportMessageSheet extends ConsumerStatefulWidget {
  const ReportMessageSheet({
    required this.message,
    super.key,
  });

  final ChatMessage message;

  @override
  ConsumerState<ReportMessageSheet> createState() => _ReportMessageSheetState();
}

class _ReportMessageSheetState extends ConsumerState<ReportMessageSheet> {
  ChatReportReason _selectedReason = ChatReportReason.spam;
  final TextEditingController _detailsController = TextEditingController();

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ChatState chatState = ref.watch(chatControllerProvider);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsetsDirectional.only(
          start: AppSpacing.md,
          end: AppSpacing.md,
          top: AppSpacing.md,
          bottom: AppSpacing.md + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  LucideIcons.flag,
                  color: AppColors.statusWarning,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    isArabic ? 'إبلاغ عن مخالفة' : 'Report Violation',
                    style: textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.x),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: ChatReportReason.values.map((ChatReportReason reason) {
                final bool selected = _selectedReason == reason;
                return ChoiceChip(
                  key: Key('report_reason_${reason.reasonKey}'),
                  label: Text(reason.label(isArabic: isArabic)),
                  selected: selected,
                  onSelected: (_) => setState(() => _selectedReason = reason),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _detailsController,
              maxLines: 2,
              maxLength: 160,
              decoration: InputDecoration(
                hintText: isArabic
                    ? 'تفاصيل إضافية (اختياري)...'
                    : 'Additional details (optional)...',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            KomPrimaryButton(
              key: const Key('submit_report_button'),
              label: chatState.isModerating
                  ? (isArabic ? 'جارٍ الإرسال...' : 'Submitting...')
                  : (isArabic ? 'إرسال البلاغ' : 'Submit Report'),
              icon: LucideIcons.flag,
              isExpanded: true,
              onPressed: chatState.isModerating
                  ? null
                  : () async {
                      final bool ok = await ref
                          .read(chatControllerProvider.notifier)
                          .reportMessage(
                            message: widget.message,
                            reason: _selectedReason,
                            details: _detailsController.text,
                          );
                      if (ok && context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }
}

class BlockedUsersSheet extends ConsumerWidget {
  const BlockedUsersSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ChatState chatState = ref.watch(chatControllerProvider);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.65,
        ),
        child: Padding(
          padding: AppSpacing.pagePadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.shieldOff,
                    color: AppColors.statusDanger,
                    size: 20,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic ? 'اللاعبون المحظورون' : 'Blocked Players',
                      style: textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              if (chatState.blockedUsers.isEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    vertical: AppSpacing.lg,
                  ),
                  child: Text(
                    isArabic
                        ? 'لا يوجد أي حساب محظور حالياً.'
                        : 'No blocked players.',
                    style: textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: chatState.blockedUsers.length,
                    separatorBuilder: (BuildContext _, int _) =>
                        const SizedBox(height: AppSpacing.xs),
                    itemBuilder: (BuildContext context, int index) {
                      final BlockedChatUser blocked =
                          chatState.blockedUsers[index];
                      return KomPanelCard(
                        padding: AppSpacing.compactPadding,
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    blocked.displayName,
                                    style: textTheme.titleSmall?.copyWith(
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    blocked.accountCode,
                                    style: AppTypography.tabular(
                                      textTheme.labelSmall!,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            KomSecondaryButton(
                              key: Key('unblock_user_${blocked.blockedUserId}'),
                              label: isArabic ? 'إلغاء الحظر' : 'Unblock',
                              icon: LucideIcons.userCheck,
                              onPressed: chatState.isModerating
                                  ? null
                                  : () => ref
                                      .read(chatControllerProvider.notifier)
                                      .unblockUser(blocked.blockedUserId),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
