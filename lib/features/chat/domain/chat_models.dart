import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum ChatChannel {
  global,
  deals,
  alliance,
  dm,
}

extension ChatChannelSpec on ChatChannel {
  String get channelKey {
    switch (this) {
      case ChatChannel.global:
        return 'global';
      case ChatChannel.deals:
        return 'deals';
      case ChatChannel.alliance:
        return 'alliance';
      case ChatChannel.dm:
        return 'dm';
    }
  }

  String label({required bool isArabic}) {
    switch (this) {
      case ChatChannel.global:
        return isArabic ? 'عام' : 'Global';
      case ChatChannel.deals:
        return isArabic ? 'الصفقات' : 'Deals';
      case ChatChannel.alliance:
        return isArabic ? 'التحالف' : 'Alliance';
      case ChatChannel.dm:
        return isArabic ? 'خاص' : 'DM';
    }
  }

  IconData get icon {
    switch (this) {
      case ChatChannel.global:
        return LucideIcons.messagesSquare;
      case ChatChannel.deals:
        return LucideIcons.handshake;
      case ChatChannel.alliance:
        return LucideIcons.shield;
      case ChatChannel.dm:
        return LucideIcons.atSign;
    }
  }

  int get cooldownSeconds {
    switch (this) {
      case ChatChannel.global:
      case ChatChannel.deals:
        return 5;
      case ChatChannel.alliance:
      case ChatChannel.dm:
        return 2;
    }
  }

  static ChatChannel fromKey(String raw) {
    final String normalized = raw.trim().toLowerCase();
    for (final ChatChannel c in ChatChannel.values) {
      if (c.channelKey == normalized) {
        return c;
      }
    }
    return ChatChannel.global;
  }
}

enum ChatReportReason {
  spam,
  profanity,
  scam,
  harassment,
  other,
}

extension ChatReportReasonSpec on ChatReportReason {
  String get reasonKey => name;

  String label({required bool isArabic}) {
    switch (this) {
      case ChatReportReason.spam:
        return isArabic ? 'رسائل مزعجة أو تكرار' : 'Spam / Flooding';
      case ChatReportReason.profanity:
        return isArabic ? 'ألفاظ مسيئة أو غير لائقة' : 'Profanity / Abusive';
      case ChatReportReason.scam:
        return isArabic ? 'احتيال أو تلاعب مالي' : 'Scam / Fraud';
      case ChatReportReason.harassment:
        return isArabic ? 'مضايقة أو تهديد' : 'Harassment';
      case ChatReportReason.other:
        return isArabic ? 'سبب آخر' : 'Other';
    }
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.channel,
    required this.senderId,
    required this.senderName,
    required this.senderAccountCode,
    required this.body,
    required this.createdAtUtc,
    this.senderAvatarId = 'exec_gold',
    this.senderTitleKey = 'founder',
    this.senderFrameKey = 'bronze_edge',
    this.recipientId,
  });

  final String id;
  final ChatChannel channel;
  final String senderId;
  final String senderName;
  final String senderAccountCode;
  final String senderAvatarId;
  final String senderTitleKey;
  final String senderFrameKey;
  final String? recipientId;
  final String body;
  final DateTime createdAtUtc;

  factory ChatMessage.fromJson(Map<Object?, Object?> raw) {
    final String senderId =
        _readString(raw, const <String>['sender_id']) ?? '';
    final String shortSender =
        senderId.length >= 8 ? senderId.substring(0, 8) : senderId;

    return ChatMessage(
      id: _readString(raw, const <String>['id']) ?? '',
      channel: ChatChannelSpec.fromKey(
        _readString(raw, const <String>['channel']) ?? 'global',
      ),
      senderId: senderId,
      senderName: _readString(raw, const <String>['sender_name']) ?? 'لاعب',
      senderAccountCode: _readString(
            raw,
            const <String>['sender_account_code'],
          ) ??
          'KOM-${shortSender.toUpperCase()}',
      senderAvatarId:
          _readString(raw, const <String>['sender_avatar_id']) ?? 'exec_gold',
      senderTitleKey:
          _readString(raw, const <String>['sender_title_key']) ?? 'founder',
      senderFrameKey:
          _readString(raw, const <String>['sender_frame_key']) ?? 'bronze_edge',
      recipientId: _readString(raw, const <String>['recipient_id']),
      body: _readString(raw, const <String>['body']) ?? '',
      createdAtUtc: _readDateTime(raw, const <String>['created_at']) ??
          DateTime.now().toUtc(),
    );
  }
}

class BlockedChatUser {
  const BlockedChatUser({
    required this.blockedUserId,
    required this.displayName,
    required this.accountCode,
    this.createdAtUtc,
  });

  final String blockedUserId;
  final String displayName;
  final String accountCode;
  final DateTime? createdAtUtc;

  factory BlockedChatUser.fromJson(Map<Object?, Object?> raw) {
    final String blockedId =
        _readString(raw, const <String>['blocked_id', 'blocked_user_id']) ??
            '';
    final String shortId =
        blockedId.length >= 8 ? blockedId.substring(0, 8) : blockedId;

    return BlockedChatUser(
      blockedUserId: blockedId,
      displayName: _readString(
            raw,
            const <String>['blocked_name', 'display_name'],
          ) ??
          'لاعب محظور',
      accountCode: _readString(
            raw,
            const <String>['blocked_account_code', 'account_code'],
          ) ??
          'KOM-${shortId.toUpperCase()}',
      createdAtUtc: _readDateTime(raw, const <String>['created_at']),
    );
  }
}

class ChatState {
  const ChatState({
    this.activeChannel = ChatChannel.global,
    this.isLoading = false,
    this.isSending = false,
    this.isModerating = false,
    this.isOffline = false,
    this.messages = const <ChatMessage>[],
    this.blockedUsers = const <BlockedChatUser>[],
    this.activeDmRecipientId,
    this.activeDmRecipientCode,
    this.activeDmRecipientLabel,
    this.cooldownEndsAtUtc,
    this.muteReason,
    this.muteExpiresAtUtc,
    this.errorMessage,
    this.feedbackMessage,
  });

  final ChatChannel activeChannel;
  final bool isLoading;
  final bool isSending;
  final bool isModerating;
  final bool isOffline;
  final List<ChatMessage> messages;
  final List<BlockedChatUser> blockedUsers;
  final String? activeDmRecipientId;
  final String? activeDmRecipientCode;
  final String? activeDmRecipientLabel;
  final DateTime? cooldownEndsAtUtc;
  final String? muteReason;
  final DateTime? muteExpiresAtUtc;
  final String? errorMessage;
  final String? feedbackMessage;

  Set<String> get blockedUserIds =>
      blockedUsers.map((BlockedChatUser u) => u.blockedUserId).toSet();

  List<ChatMessage> visibleMessagesForActiveChannel(String currentUserId) {
    final Set<String> blocked = blockedUserIds;
    return messages.where((ChatMessage msg) {
      if (msg.channel != activeChannel) {
        return false;
      }
      if (blocked.contains(msg.senderId)) {
        return false;
      }
      if (activeChannel == ChatChannel.dm) {
        final String? targetId = activeDmRecipientId;
        if (targetId != null && targetId.isNotEmpty) {
          final bool sentToTarget =
              msg.senderId == currentUserId && msg.recipientId == targetId;
          final bool fromTarget =
              msg.senderId == targetId && msg.recipientId == currentUserId;
          return sentToTarget || fromTarget;
        }
        return msg.senderId == currentUserId || msg.recipientId == currentUserId;
      }
      return true;
    }).toList();
  }

  ChatMessage? get latestPublicPreview {
    final Set<String> blocked = blockedUserIds;
    for (int i = messages.length - 1; i >= 0; i--) {
      final ChatMessage msg = messages[i];
      if (!blocked.contains(msg.senderId) &&
          (msg.channel == ChatChannel.global ||
              msg.channel == ChatChannel.deals)) {
        return msg;
      }
    }
    return null;
  }

  Duration cooldownRemainingAt(DateTime serverNowUtc) {
    final DateTime? endsAt = cooldownEndsAtUtc;
    if (endsAt == null) {
      return Duration.zero;
    }
    final Duration diff = endsAt.toUtc().difference(serverNowUtc.toUtc());
    return diff.isNegative ? Duration.zero : diff;
  }

  bool isMutedAt(DateTime serverNowUtc) {
    if (muteReason == null) {
      return false;
    }
    final DateTime? expiry = muteExpiresAtUtc;
    if (expiry == null) {
      return true;
    }
    return expiry.toUtc().isAfter(serverNowUtc.toUtc());
  }

  ChatState copyWith({
    ChatChannel? activeChannel,
    bool? isLoading,
    bool? isSending,
    bool? isModerating,
    bool? isOffline,
    List<ChatMessage>? messages,
    List<BlockedChatUser>? blockedUsers,
    String? activeDmRecipientId,
    String? activeDmRecipientCode,
    String? activeDmRecipientLabel,
    bool clearDmTarget = false,
    DateTime? cooldownEndsAtUtc,
    bool clearCooldown = false,
    String? muteReason,
    DateTime? muteExpiresAtUtc,
    bool clearMute = false,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? feedbackMessage,
    bool clearFeedbackMessage = false,
  }) {
    return ChatState(
      activeChannel: activeChannel ?? this.activeChannel,
      isLoading: isLoading ?? this.isLoading,
      isSending: isSending ?? this.isSending,
      isModerating: isModerating ?? this.isModerating,
      isOffline: isOffline ?? this.isOffline,
      messages: messages ?? this.messages,
      blockedUsers: blockedUsers ?? this.blockedUsers,
      activeDmRecipientId: clearDmTarget
          ? null
          : (activeDmRecipientId ?? this.activeDmRecipientId),
      activeDmRecipientCode: clearDmTarget
          ? null
          : (activeDmRecipientCode ?? this.activeDmRecipientCode),
      activeDmRecipientLabel: clearDmTarget
          ? null
          : (activeDmRecipientLabel ?? this.activeDmRecipientLabel),
      cooldownEndsAtUtc: clearCooldown
          ? null
          : (cooldownEndsAtUtc ?? this.cooldownEndsAtUtc),
      muteReason: clearMute ? null : (muteReason ?? this.muteReason),
      muteExpiresAtUtc:
          clearMute ? null : (muteExpiresAtUtc ?? this.muteExpiresAtUtc),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearFeedbackMessage
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

Object? _firstPresent(Map<Object?, Object?> raw, List<String> keys) {
  for (final String key in keys) {
    if (raw.containsKey(key) && raw[key] != null) {
      return raw[key];
    }
  }
  return null;
}

String? _readString(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value == null) {
    return null;
  }
  final String text = value.toString().trim();
  return text.isEmpty ? null : text;
}

DateTime? _readDateTime(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is DateTime) {
    return value.toUtc();
  }
  if (value is String) {
    return DateTime.tryParse(value.trim())?.toUtc();
  }
  return null;
}
