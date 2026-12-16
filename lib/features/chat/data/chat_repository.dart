import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/chat/domain/chat_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ChatActionException implements Exception {
  const ChatActionException({
    required this.message,
    this.isOffline = false,
    this.isMuted = false,
    this.cooldownSeconds,
  });

  final String message;
  final bool isOffline;
  final bool isMuted;
  final int? cooldownSeconds;

  @override
  String toString() => message;
}

abstract class ChatRepository {
  Future<List<ChatMessage>> fetchRecentMessages({
    required ChatChannel channel,
    int limit = 50,
  });

  Future<List<BlockedChatUser>> fetchBlockedUsers(String userId);

  Future<ChatMessage> sendMessage({
    required ChatChannel channel,
    required String body,
    String? recipientId,
    String? recipientAccountCode,
  });

  Future<void> blockUser(String blockedUserId);

  Future<void> unblockUser(String blockedUserId);

  Future<void> reportMessage({
    required String messageId,
    required ChatReportReason reason,
    String? details,
  });

  Stream<ChatMessage> watchIncomingMessages();

  Future<void> disposeRealtime();
}

class SupabaseChatRepository implements ChatRepository {
  SupabaseChatRepository(this._client);

  final SupabaseClient _client;

  RealtimeChannel? _messagesChannel;
  StreamController<ChatMessage>? _messagesController;

  @override
  Future<List<ChatMessage>> fetchRecentMessages({
    required ChatChannel channel,
    int limit = 50,
  }) async {
    try {
      final List<Object?> rows = await _client
          .from('chat_messages')
          .select()
          .eq('channel', channel.channelKey)
          .order('created_at', ascending: false)
          .limit(limit);

      final List<ChatMessage> parsed = <ChatMessage>[];
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          parsed.add(ChatMessage.fromJson(row));
        }
      }
      return parsed.reversed.toList();
    } on PostgrestException catch (error) {
      throw ChatActionException(message: error.message, isOffline: false);
    } on SocketException catch (error) {
      throw ChatActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw ChatActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw ChatActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<List<BlockedChatUser>> fetchBlockedUsers(String userId) async {
    try {
      final List<Object?> rows = await _client
          .from('chat_blocks')
          .select()
          .eq('blocker_id', userId)
          .order('created_at', ascending: false);

      final List<BlockedChatUser> blocked = <BlockedChatUser>[];
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          blocked.add(BlockedChatUser.fromJson(row));
        }
      }
      return blocked;
    } on PostgrestException catch (error) {
      throw ChatActionException(message: error.message, isOffline: false);
    } on SocketException catch (error) {
      throw ChatActionException(message: error.message, isOffline: true);
    } on Object catch (error) {
      throw ChatActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<ChatMessage> sendMessage({
    required ChatChannel channel,
    required String body,
    String? recipientId,
    String? recipientAccountCode,
  }) async {
    try {
      final Object? response = await _client.rpc<Object?>(
        'send_chat_message',
        params: <String, Object?>{
          'p_channel': channel.channelKey,
          'p_body': body,
          'p_recipient_id': recipientId,
          'p_recipient_account_code': recipientAccountCode,
        },
      );

      if (response is Map<Object?, Object?>) {
        return ChatMessage.fromJson(response);
      }
      throw const ChatActionException(
        message: 'استجابة غير متوقعة من خادم الدردشة.',
        isOffline: false,
      );
    } on ChatActionException {
      rethrow;
    } on PostgrestException catch (error) {
      final String msg = error.message;
      if (msg.startsWith('NOT_IN_ALLIANCE:')) {
        throw ChatActionException(
          message: msg.substring(16).trim(),
          isOffline: false,
        );
      }
      if (msg.startsWith('MUTED:')) {
        throw ChatActionException(
          message: msg.substring(6).trim(),
          isOffline: false,
          isMuted: true,
        );
      }
      if (msg.startsWith('COOLDOWN:')) {
        final int? secs = int.tryParse(msg.substring(9).trim());
        throw ChatActionException(
          message: secs == null
              ? 'يرجى الانتظار قليلاً قبل إرسال رسالة أخرى.'
              : 'فترة التهدئة نشطة ($secs ثوانٍ).',
          isOffline: false,
          cooldownSeconds: secs,
        );
      }
      throw ChatActionException(message: msg, isOffline: false);
    } on SocketException catch (error) {
      throw ChatActionException(message: error.message, isOffline: true);
    } on Object catch (error) {
      throw ChatActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<void> blockUser(String blockedUserId) async {
    try {
      await _client.rpc<Object?>(
        'block_chat_user',
        params: <String, Object?>{'p_blocked_user_id': blockedUserId},
      );
    } on PostgrestException catch (error) {
      throw ChatActionException(message: error.message, isOffline: false);
    } on SocketException catch (error) {
      throw ChatActionException(message: error.message, isOffline: true);
    } on Object catch (error) {
      throw ChatActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<void> unblockUser(String blockedUserId) async {
    try {
      await _client.rpc<Object?>(
        'unblock_chat_user',
        params: <String, Object?>{'p_blocked_user_id': blockedUserId},
      );
    } on PostgrestException catch (error) {
      throw ChatActionException(message: error.message, isOffline: false);
    } on SocketException catch (error) {
      throw ChatActionException(message: error.message, isOffline: true);
    } on Object catch (error) {
      throw ChatActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<void> reportMessage({
    required String messageId,
    required ChatReportReason reason,
    String? details,
  }) async {
    try {
      await _client.rpc<Object?>(
        'report_chat_message',
        params: <String, Object?>{
          'p_message_id': messageId,
          'p_reason': reason.reasonKey,
          'p_details': details,
        },
      );
    } on PostgrestException catch (error) {
      throw ChatActionException(message: error.message, isOffline: false);
    } on SocketException catch (error) {
      throw ChatActionException(message: error.message, isOffline: true);
    } on Object catch (error) {
      throw ChatActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Stream<ChatMessage> watchIncomingMessages() {
    unawaited(disposeRealtime());

    final StreamController<ChatMessage> controller =
        StreamController<ChatMessage>.broadcast();
    _messagesController = controller;

    final RealtimeChannel channel = _client.channel('kom_chat_messages_live');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'chat_messages',
          callback: (PostgresChangePayload payload) {
            if (!controller.isClosed && payload.newRecord.isNotEmpty) {
              controller.add(ChatMessage.fromJson(payload.newRecord));
            }
          },
        )
        .subscribe();

    _messagesChannel = channel;
    return controller.stream;
  }

  @override
  Future<void> disposeRealtime() async {
    final RealtimeChannel? channel = _messagesChannel;
    final StreamController<ChatMessage>? controller = _messagesController;

    _messagesChannel = null;
    _messagesController = null;

    if (channel != null) {
      await _client.removeChannel(channel);
    }
    await controller?.close();
  }
}

final Provider<ChatRepository?> chatRepositoryProvider =
    Provider<ChatRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseChatRepository(client);
  },
);
