import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/features/chat/data/chat_repository.dart';
import 'package:kom/features/chat/domain/chat_models.dart';
import 'package:kom/features/chat/domain/chat_profanity_filter.dart';

class ChatController extends StateNotifier<ChatState> {
  ChatController({
    required this._repository,
    required this._serverTimeSync,
  }) : super(const ChatState());

  final ChatRepository? _repository;
  final ServerTimeSync _serverTimeSync;

  StreamSubscription<ChatMessage>? _incomingSubscription;
  String? _currentUserId;
  bool _isInitializing = false;

  Future<void> initializeChat({required String userId}) async {
    if (_isInitializing || userId.trim().isEmpty) {
      return;
    }
    _isInitializing = true;
    _currentUserId = userId;

    final ChatRepository? repo = _repository;
    if (repo == null) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'اتصال الخادم غير مهيأ لتشغيل الدردشة.',
      );
      _isInitializing = false;
      return;
    }

    state = state.copyWith(
      isLoading: true,
      isOffline: false,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final List<BlockedChatUser> blocked = await repo.fetchBlockedUsers(userId);
      final List<ChatMessage> recent = await repo.fetchRecentMessages(
        channel: state.activeChannel,
      );
      if (!mounted) {
        return;
      }

      state = state.copyWith(
        isLoading: false,
        isOffline: false,
        blockedUsers: blocked,
        messages: _mergeAndFilterMessages(
          existing: state.messages,
          incoming: recent,
          blockedIds: blocked.map((BlockedChatUser u) => u.blockedUserId).toSet(),
        ),
        clearErrorMessage: true,
      );

      _attachRealtimeListener(repo);
    } on ChatActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: true,
        errorMessage: error.toString(),
      );
    } finally {
      _isInitializing = false;
    }
  }

  Future<void> selectChannel(ChatChannel channel) async {
    if (state.activeChannel == channel && state.messages.isNotEmpty) {
      return;
    }
    state = state.copyWith(
      activeChannel: channel,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );
    await refreshActiveChannel();
  }

  Future<void> refreshActiveChannel() async {
    final ChatRepository? repo = _repository;
    final String? userId = _currentUserId;
    if (repo == null || userId == null || userId.isEmpty) {
      return;
    }

    try {
      final List<BlockedChatUser> blocked = await repo.fetchBlockedUsers(userId);
      final List<ChatMessage> recent = await repo.fetchRecentMessages(
        channel: state.activeChannel,
      );
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: false,
        blockedUsers: blocked,
        messages: _mergeAndFilterMessages(
          existing: state.messages,
          incoming: recent,
          blockedIds: blocked.map((BlockedChatUser u) => u.blockedUserId).toSet(),
        ),
      );
    } on ChatActionException catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        isLoading: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
    }
  }

  void selectDmTarget({
    String? recipientId,
    String? recipientCode,
    String? label,
  }) {
    state = state.copyWith(
      activeChannel: ChatChannel.dm,
      activeDmRecipientId: recipientId,
      activeDmRecipientCode: recipientCode,
      activeDmRecipientLabel: label,
      clearErrorMessage: true,
    );
    unawaited(refreshActiveChannel());
  }

  void clearDmTarget() {
    state = state.copyWith(clearDmTarget: true);
  }

  Future<bool> sendMessage({
    required String rawBody,
    String? dmRecipientCode,
  }) async {
    final ChatRepository? repo = _repository;
    if (repo == null || state.isSending) {
      return false;
    }

    final DateTime nowUtc = _serverTimeSync.nowUtc;
    if (state.isMutedAt(nowUtc)) {
      state = state.copyWith(
        errorMessage: 'حسابك مكتوم حالياً: ${state.muteReason}',
      );
      return false;
    }

    final Duration cooldownRemaining = state.cooldownRemainingAt(nowUtc);
    if (cooldownRemaining > Duration.zero) {
      final int secs = cooldownRemaining.inSeconds.clamp(1, 60);
      state = state.copyWith(
        errorMessage: 'يرجى الانتظار $secs ثوانٍ قبل إرسال رسالة أخرى.',
      );
      return false;
    }

    final ProfanityCheckResult filterResult = ChatProfanityFilter.evaluate(
      rawBody,
    );
    if (filterResult.sanitizedText.isEmpty) {
      state = state.copyWith(
        errorMessage: 'يرجى كتابة نص الرسالة قبل الإرسال.',
      );
      return false;
    }
    if (filterResult.sanitizedText.length > 300) {
      state = state.copyWith(
        errorMessage: 'الحد الأقصى للرسالة هو 300 حرف.',
      );
      return false;
    }
    if (filterResult.hasDisallowedEmoji) {
      state = state.copyWith(
        errorMessage: 'لا يُسمح باستخدام الرموز التعبيرية في الدردشة.',
      );
      return false;
    }
    if (filterResult.hasProfanity) {
      state = state.copyWith(
        errorMessage: 'تم منع الرسالة لاحتوائها على كلمات مخالفة لقواعد اللعب.',
      );
      return false;
    }

    String? targetId = state.activeDmRecipientId;
    String? targetCode = state.activeDmRecipientCode;
    if (state.activeChannel == ChatChannel.dm) {
      final String manualCode = (dmRecipientCode ?? '').trim().toUpperCase();
      if (manualCode.isNotEmpty) {
        targetCode = manualCode;
        if (targetCode != state.activeDmRecipientCode) {
          targetId = null;
        }
      }
      if ((targetId == null || targetId.isEmpty) &&
          (targetCode == null || targetCode.isEmpty)) {
        state = state.copyWith(
          errorMessage: 'حدد رقم الحساب المستلم لإرسال رسالة خاصة.',
        );
        return false;
      }
    }

    state = state.copyWith(
      isSending: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      final ChatMessage confirmed = await repo.sendMessage(
        channel: state.activeChannel,
        body: filterResult.sanitizedText,
        recipientId: state.activeChannel == ChatChannel.dm ? targetId : null,
        recipientAccountCode:
            state.activeChannel == ChatChannel.dm ? targetCode : null,
      );
      if (!mounted) {
        return false;
      }

      final DateTime cooldownUntil = _serverTimeSync.nowUtc.add(
        Duration(seconds: state.activeChannel.cooldownSeconds),
      );
      state = state.copyWith(
        isSending: false,
        isOffline: false,
        cooldownEndsAtUtc: cooldownUntil,
        messages: _mergeAndFilterMessages(
          existing: state.messages,
          incoming: <ChatMessage>[confirmed],
          blockedIds: state.blockedUserIds,
        ),
        clearErrorMessage: true,
      );
      return true;
    } on ChatActionException catch (error) {
      if (!mounted) {
        return false;
      }
      DateTime? updatedCooldown;
      if (error.cooldownSeconds != null && error.cooldownSeconds! > 0) {
        updatedCooldown = _serverTimeSync.nowUtc.add(
          Duration(seconds: error.cooldownSeconds!),
        );
      }
      state = state.copyWith(
        isSending: false,
        isOffline: error.isOffline,
        muteReason: error.isMuted ? error.message : null,
        cooldownEndsAtUtc: updatedCooldown,
        errorMessage: error.message,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isSending: false,
        isOffline: true,
        errorMessage: error.toString(),
      );
      return false;
    }
  }

  Future<bool> blockUser(ChatMessage message) async {
    final ChatRepository? repo = _repository;
    final String? userId = _currentUserId;
    if (repo == null || userId == null || state.isModerating) {
      return false;
    }
    if (message.senderId == userId) {
      return false;
    }

    state = state.copyWith(
      isModerating: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      await repo.blockUser(message.senderId);
      final List<BlockedChatUser> refreshed = await repo.fetchBlockedUsers(
        userId,
      );
      if (!mounted) {
        return false;
      }
      final Set<String> blockedIds =
          refreshed.map((BlockedChatUser u) => u.blockedUserId).toSet();
      blockedIds.add(message.senderId);

      state = state.copyWith(
        isModerating: false,
        blockedUsers: refreshed,
        messages: state.messages
            .where((ChatMessage m) => !blockedIds.contains(m.senderId))
            .toList(),
        feedbackMessage: 'تم حظر ${message.senderName} بنجاح.',
      );
      return true;
    } on ChatActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isModerating: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    }
  }

  Future<bool> unblockUser(String blockedUserId) async {
    final ChatRepository? repo = _repository;
    final String? userId = _currentUserId;
    if (repo == null || userId == null || state.isModerating) {
      return false;
    }

    state = state.copyWith(
      isModerating: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      await repo.unblockUser(blockedUserId);
      final List<BlockedChatUser> refreshed = await repo.fetchBlockedUsers(
        userId,
      );
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isModerating: false,
        blockedUsers: refreshed,
        feedbackMessage: 'تم إلغاء الحظر بنجاح.',
      );
      return true;
    } on ChatActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isModerating: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    }
  }

  Future<bool> reportMessage({
    required ChatMessage message,
    required ChatReportReason reason,
    String? details,
  }) async {
    final ChatRepository? repo = _repository;
    if (repo == null || state.isModerating) {
      return false;
    }

    state = state.copyWith(
      isModerating: true,
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );

    try {
      await repo.reportMessage(
        messageId: message.id,
        reason: reason,
        details: details,
      );
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isModerating: false,
        feedbackMessage: 'تم إرسال البلاغ للمراجعة الإدارية.',
      );
      return true;
    } on ChatActionException catch (error) {
      if (!mounted) {
        return false;
      }
      state = state.copyWith(
        isModerating: false,
        isOffline: error.isOffline,
        errorMessage: error.message,
      );
      return false;
    }
  }

  void clearMessages() {
    state = state.copyWith(
      clearErrorMessage: true,
      clearFeedbackMessage: true,
    );
  }

  void _attachRealtimeListener(ChatRepository repo) {
    _detachRealtime();
    _incomingSubscription = repo.watchIncomingMessages().listen(
      (ChatMessage message) {
        if (!mounted || state.blockedUserIds.contains(message.senderId)) {
          return;
        }
        if (message.channel == ChatChannel.dm) {
          final String? me = _currentUserId;
          if (me == null ||
              (message.senderId != me && message.recipientId != me)) {
            return;
          }
        }
        state = state.copyWith(
          messages: _mergeAndFilterMessages(
            existing: state.messages,
            incoming: <ChatMessage>[message],
            blockedIds: state.blockedUserIds,
          ),
        );
      },
      onError: (Object _) {},
    );
  }

  static List<ChatMessage> _mergeAndFilterMessages({
    required List<ChatMessage> existing,
    required List<ChatMessage> incoming,
    required Set<String> blockedIds,
  }) {
    final Map<String, ChatMessage> byId = <String, ChatMessage>{};
    for (final ChatMessage msg in existing) {
      if (!blockedIds.contains(msg.senderId)) {
        byId[msg.id] = msg;
      }
    }
    for (final ChatMessage msg in incoming) {
      if (!blockedIds.contains(msg.senderId)) {
        byId[msg.id] = msg;
      }
    }
    final List<ChatMessage> sorted = byId.values.toList()
      ..sort((ChatMessage a, ChatMessage b) {
        return a.createdAtUtc.compareTo(b.createdAtUtc);
      });
    return sorted;
  }

  void _detachRealtime() {
    final StreamSubscription<ChatMessage>? sub = _incomingSubscription;
    _incomingSubscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    final ChatRepository? repo = _repository;
    if (repo != null) {
      unawaited(repo.disposeRealtime());
    }
  }

  @override
  void dispose() {
    _detachRealtime();
    super.dispose();
  }
}

final StateNotifierProvider<ChatController, ChatState> chatControllerProvider =
    StateNotifierProvider<ChatController, ChatState>(
  (Ref ref) {
    return ChatController(
      repository: ref.watch(chatRepositoryProvider),
      serverTimeSync: ref.watch(serverTimeProvider.notifier),
    );
  },
);

final Provider<ChatMessage?> latestChatPreviewProvider = Provider<ChatMessage?>(
  (Ref ref) => ref.watch(chatControllerProvider).latestPublicPreview,
);
