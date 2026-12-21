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

    const List<ChatChannel> allowedChannels = <ChatChannel>[
      ChatChannel.global,
      ChatChannel.alliance,
      ChatChannel.dm,
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF060A12),
      resizeToAvoidBottomInset: true,
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double w = constraints.maxWidth;
          final double h = constraints.maxHeight;
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // 1. Dedicated Blank AAA Chat Template (3 Tabs + Vault + Input Tray + Gold Send)
              Image.asset(
                'assets/images/ui/chat_screen_template.jpg',
                fit: BoxFit.fill,
                filterQuality: FilterQuality.high,
                errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                    const ColoredBox(color: Color(0xFF0A101D)),
              ),

              // 2. Top-Left Utility Icons (Blocked Users + Refresh)
              Positioned(
                left: 0.02 * w,
                top: 0.014 * h,
                height: 0.062 * h,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    IconButton(
                      key: const Key('open_blocked_users_button'),
                      tooltip: isArabic ? 'المحظورون' : 'Blocked Users',
                      onPressed: () {
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: AppColors.hudPanelElevated,
                          builder: (BuildContext _) =>
                              const BlockedUsersSheet(),
                        );
                      },
                      icon: const Icon(
                        LucideIcons.shieldOff,
                        size: 18,
                        color: Color(0xFFFFE59A),
                      ),
                    ),
                    IconButton(
                      tooltip: isArabic ? 'تحديث' : 'Refresh',
                      onPressed: () => ref
                          .read(chatControllerProvider.notifier)
                          .refreshActiveChannel(),
                      icon: const Icon(
                        LucideIcons.refreshCw,
                        size: 18,
                        color: Color(0xFFFFE59A),
                      ),
                    ),
                  ],
                ),
              ),

              // 3. Top Banner Title
              Positioned(
                left: 0.22 * w,
                right: 0.22 * w,
                top: 0.014 * h,
                height: 0.062 * h,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      isArabic ? 'الدردشة المباشرة' : 'Live Chat',
                      style: const TextStyle(
                        color: Color(0xFFFFE7A0),
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        shadows: <Shadow>[
                          Shadow(
                            color: Color(0xCC000000),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 4. Top-Right Back Arrow (inside painted square plate)
              Positioned(
                left: 0.836 * w,
                top: 0.014 * h,
                width: 0.136 * w,
                height: 0.074 * h,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => Navigator.of(context).maybePop(),
                    borderRadius: BorderRadius.circular(12),
                    child: const Center(
                      child: Icon(
                        Icons.arrow_forward,
                        color: Color(0xFFFFE59A),
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ),

              // 5. Three Native Painted Channel Tabs (Global, Alliance, Private ONLY)
              Positioned(
                left: 0.032 * w,
                right: 0.032 * w,
                top: 0.132 * h,
                height: 0.058 * h,
                child: Row(
                  children: allowedChannels.map((ChatChannel channel) {
                    final bool selected = chatState.activeChannel == channel;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            key: Key('chat_tab_${channel.channelKey}'),
                            onTap: () => ref
                                .read(chatControllerProvider.notifier)
                                .selectChannel(channel),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              decoration: selected
                                  ? BoxDecoration(
                                      color: AppColors.goldBright.withValues(
                                        alpha: 0.18,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: AppColors.goldBright,
                                        width: 1.4,
                                      ),
                                    )
                                  : null,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  Icon(
                                    channel.icon,
                                    size: 15,
                                    color: selected
                                        ? const Color(0xFFFFF8E1)
                                        : Colors.white70,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      channel.label(isArabic: isArabic),
                                      style: TextStyle(
                                        color: selected
                                            ? const Color(0xFFFFF8E1)
                                            : Colors.white70,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13.5,
                                        shadows: const <Shadow>[
                                          Shadow(
                                            color: Colors.black87,
                                            blurRadius: 3,
                                          ),
                                        ],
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

              // 6. Main Scrollable Chat Vault
              Positioned(
                left: 0.056 * w,
                right: 0.056 * w,
                top: 0.232 * h,
                bottom: 0.154 * h,
                child: Column(
                  children: <Widget>[
                    if (chatState.isOffline) const KomOfflineBanner(),
                    if (chatState.activeChannel == ChatChannel.dm)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: TextField(
                                key: const Key('dm_recipient_code_field'),
                                controller: _dmRecipientController,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
                                decoration: InputDecoration(
                                  isDense: true,
                                  filled: true,
                                  fillColor: const Color(0xCC11192B),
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
                            if (chatState.activeDmRecipientId != null)
                              IconButton(
                                tooltip: isArabic
                                    ? 'مسح المستلم'
                                    : 'Clear Recipient',
                                onPressed: () {
                                  _dmRecipientController.clear();
                                  ref
                                      .read(chatControllerProvider.notifier)
                                      .clearDmTarget();
                                },
                                icon: const Icon(
                                  LucideIcons.x,
                                  size: 18,
                                  color: Colors.white70,
                                ),
                              ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: chatState.isLoading && visibleMessages.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(8),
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
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: Colors.white70,
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 4,
                                  ),
                                  itemCount: visibleMessages.length,
                                  separatorBuilder: (BuildContext _, int _) =>
                                      const SizedBox(height: AppSpacing.xs),
                                  itemBuilder:
                                      (BuildContext context, int index) {
                                    final ChatMessage msg =
                                        visibleMessages[index];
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
                          horizontal: AppSpacing.xs,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: (chatState.errorMessage != null ||
                                  chatState.isMutedAt(nowUtc))
                              ? AppColors.statusDanger.withValues(alpha: 0.22)
                              : AppColors.statusSuccess.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              (chatState.errorMessage != null ||
                                      chatState.isMutedAt(nowUtc))
                                  ? LucideIcons.volumeX
                                  : LucideIcons.circleCheck,
                              size: 15,
                              color: (chatState.errorMessage != null ||
                                      chatState.isMutedAt(nowUtc))
                                  ? AppColors.statusDanger
                                  : AppColors.statusSuccess,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                chatState.errorMessage ??
                                    chatState.feedbackMessage ??
                                    chatState.muteReason ??
                                    '',
                                style: textTheme.labelSmall?.copyWith(
                                  color: AppColors.textPrimary,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),

              // 7A. Far-Left Painted Gold Send Plate
              Positioned(
                left: 0.068 * w,
                top: 0.908 * h,
                width: 0.205 * w,
                height: 0.056 * h,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('chat_send_button'),
                    onTap: (cooldownSeconds == 0 && !chatState.isSending)
                        ? _handleSend
                        : null,
                    borderRadius: BorderRadius.circular(8),
                    child: Center(
                      child: cooldownSeconds > 0
                          ? Text(
                              '$cooldownSeconds',
                              style: AppTypography.tabular(
                                textTheme.titleSmall!.copyWith(
                                  color: const Color(0xFF1F1200),
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            )
                          : Icon(
                              LucideIcons.sendHorizontal,
                              size: 22,
                              color: chatState.isSending
                                  ? Colors.black38
                                  : const Color(0xFF1F1200),
                            ),
                    ),
                  ),
                ),
              ),

              // 7B. Wide Right Painted Dark Input Tray
              Positioned(
                left: 0.305 * w,
                right: 0.068 * w,
                top: 0.906 * h,
                height: 0.060 * h,
                child: Center(
                  child: TextField(
                    key: const Key('chat_message_input'),
                    controller: _messageController,
                    maxLength: 300,
                    maxLines: 1,
                    onChanged: (String _) => setState(() {}),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      counterText: '',
                      hintText: isArabic
                          ? 'اكتب رسالتك...'
                          : 'Type a message...',
                      hintStyle: const TextStyle(color: Colors.white54),
                      suffix: Text(
                        '${_messageController.text.trim().length}/300',
                        style: AppTypography.tabular(
                          textTheme.labelSmall!.copyWith(
                            color: Colors.white54,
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
    );
  }
}
