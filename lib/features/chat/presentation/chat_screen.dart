import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/widgets/kom_offline_banner.dart';
import 'package:kom/core/widgets/kom_skeleton.dart';
import 'package:kom/features/boot/application/boot_controller.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/chat/application/chat_controller.dart';
import 'package:kom/features/chat/domain/chat_models.dart';
import 'package:kom/features/chat/presentation/widgets/chat_message_bubble.dart';
import 'package:kom/features/chat/presentation/widgets/chat_moderation_sheets.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({
    this.initialChannel,
    super.key,
  });

  final ChatChannel? initialChannel;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final TextEditingController _dmRecipientController = TextEditingController();
  Timer? _cooldownTicker;
  bool _wasInCooldown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      final ChatState chatState = ref.read(chatControllerProvider);
      final PlayerProfile? profile = ref.read(hqControllerProvider).profile ??
          ref.read(bootControllerProvider).playerProfile;
      final ChatController notifier = ref.read(chatControllerProvider.notifier);
      if (widget.initialChannel != null &&
          chatState.activeChannel != widget.initialChannel) {
        unawaited(notifier.selectChannel(widget.initialChannel!));
      }
      if (profile != null &&
          chatState.messages.isEmpty &&
          !chatState.isLoading) {
        notifier.initializeChat(
          userId: profile.id,
        );
      }
    });

    _cooldownTicker = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (!mounted) {
        return;
      }
      final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
      final ChatState state = ref.read(chatControllerProvider);
      final bool isInCooldown = state.cooldownRemainingAt(nowUtc) > Duration.zero;
      if (isInCooldown || _wasInCooldown) {
        _wasInCooldown = isInCooldown;
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _cooldownTicker?.cancel();
    _messageController.dispose();
    _dmRecipientController.dispose();
    super.dispose();
  }

  Future<void> _handleSend() async {
    final bool ok = await ref.read(chatControllerProvider.notifier).sendMessage(
          rawBody: _messageController.text,
          dmRecipientCode: _dmRecipientController.text,
        );
    if (ok && mounted) {
      _messageController.clear();
      setState(() {});
    }
  }

  void _openMessageActions(ChatMessage message, bool isArabic) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) {
        return ChatMessageActionsSheet(
          message: message,
          isArabic: isArabic,
          onDirectMessage: () {
            _dmRecipientController.text = message.senderAccountCode;
            ref.read(chatControllerProvider.notifier).selectDmTarget(
                  recipientId: message.senderId,
                  recipientCode: message.senderAccountCode,
                  label: message.senderName,
                );
          },
          onReport: () {
            showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: AppColors.hudPanelElevated,
              builder: (BuildContext _) => ReportMessageSheet(message: message),
            );
          },
          onBlock: () {
            ref.read(chatControllerProvider.notifier).blockUser(message);
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ChatState chatState = ref.watch(chatControllerProvider);
    ref.watch(serverTimeProvider);
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;

    final String currentUserId = ref.watch(hqControllerProvider).profile?.id ??
        ref.watch(bootControllerProvider).playerProfile?.id ??
        '';
    final List<ChatMessage> visibleMessages =
        chatState.visibleMessagesForActiveChannel(currentUserId);
    final Duration cooldown = chatState.cooldownRemainingAt(nowUtc);
    final int cooldownSeconds =
        cooldown > Duration.zero ? cooldown.inSeconds.clamp(1, 60) : 0;
    if (cooldownSeconds > 0) {
      _wasInCooldown = true;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'الدردشة المباشرة' : 'Live Chat'),
        actions: <Widget>[
          IconButton(
            key: const Key('open_blocked_users_button'),
            tooltip: isArabic ? 'المحظورون' : 'Blocked Users',
            onPressed: () {
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                backgroundColor: AppColors.hudPanelElevated,
                builder: (BuildContext _) => const BlockedUsersSheet(),
              );
            },
            icon: const Icon(LucideIcons.shieldOff, size: 20),
          ),
          IconButton(
            tooltip: isArabic ? 'تحديث' : 'Refresh',
            onPressed: () =>
                ref.read(chatControllerProvider.notifier).refreshActiveChannel(),
            icon: const Icon(LucideIcons.refreshCw, size: 20),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: AppColors.nightMetropolisGradient,
        ),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              if (chatState.isOffline) const KomOfflineBanner(),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.md,
                  AppSpacing.xs,
                ),
                child: Row(
                  children: ChatChannel.values.map((ChatChannel channel) {
                    final bool selected = chatState.activeChannel == channel;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: 3,
                        ),
                        child: Material(
                          color: selected
                              ? AppColors.goldPrimary.withValues(alpha: 0.22)
                              : AppColors.hudPanelDark,
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.buttonRadius,
                            side: BorderSide(
                              color: selected
                                  ? AppColors.goldBright
                                  : AppColors.borderGoldDark.withValues(
                                      alpha: 0.5,
                                    ),
                            ),
                          ),
                          child: InkWell(
                            key: Key('chat_tab_${channel.channelKey}'),
                            onTap: () => ref
                                .read(chatControllerProvider.notifier)
                                .selectChannel(channel),
                            borderRadius: AppRadii.buttonRadius,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minHeight: AppSpacing.minTouchTarget,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  Icon(
                                    channel.icon,
                                    size: 14,
                                    color: selected
                                        ? AppColors.goldBright
                                        : AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      channel.label(isArabic: isArabic),
                                      style: textTheme.labelSmall?.copyWith(
                                        color: selected
                                            ? AppColors.goldBright
                                            : AppColors.textPrimary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              if (chatState.activeChannel == ChatChannel.dm)
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 4,
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          key: const Key('dm_recipient_code_field'),
                          controller: _dmRecipientController,
                          decoration: InputDecoration(
                            isDense: true,
                            prefixIcon: const Icon(
                              LucideIcons.atSign,
                              size: 16,
                              color: AppColors.neonTechAccent,
                            ),
                            hintText: isArabic
                                ? 'رقم حساب المستلم (مثل KOM-1234)'
                                : 'Recipient account code (e.g. KOM-1234)',
                          ),
                        ),
                      ),
                      if (chatState.activeDmRecipientId != null) ...<Widget>[
                        const SizedBox(width: AppSpacing.xs),
                        IconButton(
                          tooltip: isArabic ? 'مسح المستلم' : 'Clear Recipient',
                          onPressed: () {
                            _dmRecipientController.clear();
                            ref
                                .read(chatControllerProvider.notifier)
                                .clearDmTarget();
                          },
                          icon: const Icon(LucideIcons.x, size: 18),
                        ),
                      ],
                    ],
                  ),
                ),
              Expanded(
                child: chatState.isLoading && visibleMessages.isEmpty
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
                    : visibleMessages.isEmpty
                        ? Center(
                            child: Text(
                              isArabic
                                  ? 'لا توجد رسائل في هذه القناة بعد.'
                                  : 'No messages in this channel yet.',
                              style: textTheme.bodyMedium,
                            ),
                          )
                        : ListView.separated(
                            padding: AppSpacing.pagePadding,
                            itemCount: visibleMessages.length,
                            separatorBuilder: (BuildContext _, int _) =>
                                const SizedBox(height: AppSpacing.xs),
                            itemBuilder: (BuildContext context, int index) {
                              final ChatMessage msg = visibleMessages[index];
                              return ChatMessageBubble(
                                message: msg,
                                isMine: msg.senderId == currentUserId,
                                isArabic: isArabic,
                                onActionsTap: () =>
                                    _openMessageActions(msg, isArabic),
                              );
                            },
                          ),
              ),
              if (chatState.errorMessage != null ||
                  chatState.feedbackMessage != null ||
                  chatState.isMutedAt(nowUtc))
                Container(
                  width: double.infinity,
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  color: (chatState.errorMessage != null ||
                          chatState.isMutedAt(nowUtc))
                      ? AppColors.statusDanger.withValues(alpha: 0.16)
                      : AppColors.statusSuccess.withValues(alpha: 0.16),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        (chatState.errorMessage != null ||
                                chatState.isMutedAt(nowUtc))
                            ? LucideIcons.volumeX
                            : LucideIcons.circleCheck,
                        size: 16,
                        color: (chatState.errorMessage != null ||
                                chatState.isMutedAt(nowUtc))
                            ? AppColors.statusDanger
                            : AppColors.statusSuccess,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          chatState.errorMessage ??
                              chatState.feedbackMessage ??
                              chatState.muteReason ??
                              '',
                          style: textTheme.labelMedium?.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Container(
                padding: const EdgeInsetsDirectional.all(AppSpacing.xs),
                decoration: const BoxDecoration(
                  color: AppColors.hudPanelDark,
                  border: Border(
                    top: BorderSide(color: AppColors.borderGoldDark),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        key: const Key('chat_message_input'),
                        controller: _messageController,
                        maxLength: 300,
                        maxLines: 2,
                        minLines: 1,
                        onChanged: (String _) => setState(() {}),
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: isArabic
                              ? 'اكتب رسالتك (الحد 300 حرف)...'
                              : 'Type a message (max 300 chars)...',
                          suffix: Text(
                            '${_messageController.text.trim().length}/300',
                            style: AppTypography.tabular(textTheme.labelSmall!),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Material(
                      color: (cooldownSeconds == 0 && !chatState.isSending)
                          ? AppColors.goldPrimary
                          : AppColors.hudPanelElevated,
                      borderRadius: AppRadii.buttonRadius,
                      child: InkWell(
                        key: const Key('chat_send_button'),
                        onTap: (cooldownSeconds == 0 && !chatState.isSending)
                            ? _handleSend
                            : null,
                        borderRadius: AppRadii.buttonRadius,
                        child: SizedBox(
                          width: AppSpacing.minTouchTarget,
                          height: AppSpacing.minTouchTarget,
                          child: Center(
                            child: cooldownSeconds > 0
                                ? Text(
                                    '$cooldownSeconds',
                                    style: AppTypography.tabular(
                                      textTheme.titleSmall!.copyWith(
                                        color: AppColors.goldBright,
                                      ),
                                    ),
                                  )
                                : Icon(
                                    LucideIcons.sendHorizontal,
                                    size: 20,
                                    color: chatState.isSending
                                        ? AppColors.textSecondary
                                        : AppColors.bgNightSky,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
