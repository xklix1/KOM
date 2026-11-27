import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/features/bank/domain/bank_models.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class BankActionException implements Exception {
  const BankActionException({
    required this.message,
    this.code,
    this.isOffline = false,
    this.cooldownSeconds,
    this.isFrozen = false,
  });

  final String message;
  final String? code;
  final bool isOffline;
  final int? cooldownSeconds;
  final bool isFrozen;

  @override
  String toString() => message;
}

abstract class BankRepository {
  Future<void> registerDevice(String deviceId);

  Future<BankAccountSummary> fetchBankSummary({
    required String userId,
    required String deviceId,
    PlayerProfile? fallbackProfile,
  });

  Future<List<BankTransferRecord>> fetchTransferHistory({
    required String userId,
    int limit = 30,
  });

  Future<BankRecipientPreview> lookupRecipient({
    required String accountCode,
    required String deviceId,
  });

  Future<BankTransferResult> executeTransfer({
    required String recipientAccountCode,
    required int grossAmount,
    required String idempotencyKey,
    required String deviceId,
    String? note,
  });

  Stream<void> watchBankChanges(String userId);

  Future<void> disposeRealtime();
}

class SupabaseBankRepository implements BankRepository {
  SupabaseBankRepository(this._client);

  final SupabaseClient _client;

  RealtimeChannel? _bankChannel;
  StreamController<void>? _bankController;

  @override
  Future<void> registerDevice(String deviceId) async {
    try {
      await _client.rpc<Object?>(
        'register_player_device',
        params: <String, Object?>{'p_device_id': deviceId},
      );
    } on PostgrestException catch (error) {
      throw _mapPostgrestError(error);
    } on SocketException catch (error) {
      throw BankActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw BankActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw BankActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<BankAccountSummary> fetchBankSummary({
    required String userId,
    required String deviceId,
    PlayerProfile? fallbackProfile,
  }) async {
    try {
      final Object? response = await _client.rpc<Object?>(
        'get_bank_status',
        params: <String, Object?>{'p_device_id': deviceId},
      );

      if (response is Map<Object?, Object?>) {
        return BankAccountSummary.fromJson(
          response,
          fallbackProfile: fallbackProfile,
        );
      }
      throw const BankActionException(
        message: 'استجابة غير متوقعة من خادم البنك.',
        isOffline: false,
      );
    } on BankActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw _mapPostgrestError(error);
    } on SocketException catch (error) {
      throw BankActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw BankActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw BankActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<List<BankTransferRecord>> fetchTransferHistory({
    required String userId,
    int limit = 30,
  }) async {
    try {
      final List<Object?> rows = await _client
          .from('bank_transfers')
          .select()
          .or('sender_id.eq.$userId,recipient_id.eq.$userId')
          .order('created_at', ascending: false)
          .limit(limit);

      final List<BankTransferRecord> records = <BankTransferRecord>[];
      for (final Object? row in rows) {
        if (row is Map<Object?, Object?>) {
          records.add(BankTransferRecord.fromJson(row));
        }
      }
      return records;
    } on PostgrestException catch (error) {
      throw _mapPostgrestError(error);
    } on SocketException catch (error) {
      throw BankActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw BankActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw BankActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<BankRecipientPreview> lookupRecipient({
    required String accountCode,
    required String deviceId,
  }) async {
    try {
      final Object? response = await _client.rpc<Object?>(
        'lookup_bank_recipient',
        params: <String, Object?>{
          'p_account_code': accountCode,
          'p_device_id': deviceId,
        },
      );

      if (response is Map<Object?, Object?>) {
        return BankRecipientPreview.fromJson(response);
      }
      throw const BankActionException(
        message: 'استجابة غير متوقعة أثناء التحقق من الحساب.',
        isOffline: false,
      );
    } on BankActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw _mapPostgrestError(error);
    } on SocketException catch (error) {
      throw BankActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw BankActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw BankActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<BankTransferResult> executeTransfer({
    required String recipientAccountCode,
    required int grossAmount,
    required String idempotencyKey,
    required String deviceId,
    String? note,
  }) async {
    try {
      final Object? response = await _client.rpc<Object?>(
        'execute_bank_transfer',
        params: <String, Object?>{
          'p_recipient_account_code': recipientAccountCode,
          'p_amount': grossAmount,
          'p_idempotency_key': idempotencyKey,
          'p_device_id': deviceId,
          'p_note': note,
        },
      );

      if (response is Map<Object?, Object?>) {
        return BankTransferResult.fromJson(response);
      }
      throw const BankActionException(
        message: 'استجابة غير متوقعة من خادم التحويلات.',
        isOffline: false,
      );
    } on BankActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw _mapPostgrestError(error);
    } on SocketException catch (error) {
      throw BankActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw BankActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw BankActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Stream<void> watchBankChanges(String userId) {
    unawaited(disposeRealtime());

    final StreamController<void> controller = StreamController<void>.broadcast();
    _bankController = controller;

    final RealtimeChannel channel = _client.channel('kom_bank_live_$userId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'bank_transfers',
          callback: (PostgresChangePayload payload) {
            if (controller.isClosed || payload.newRecord.isEmpty) {
              return;
            }
            final Object? sender = payload.newRecord['sender_id'];
            final Object? recipient = payload.newRecord['recipient_id'];
            if (sender == userId || recipient == userId) {
              controller.add(null);
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'bank_transfer_settings',
          callback: (PostgresChangePayload _) {
            if (!controller.isClosed) {
              controller.add(null);
            }
          },
        )
        .subscribe();

    _bankChannel = channel;
    return controller.stream;
  }

  @override
  Future<void> disposeRealtime() async {
    final RealtimeChannel? channel = _bankChannel;
    final StreamController<void>? controller = _bankController;

    _bankChannel = null;
    _bankController = null;

    if (channel != null) {
      await _client.removeChannel(channel);
    }
    await controller?.close();
  }

  static BankActionException _mapPostgrestError(PostgrestException error) {
    final String msg = error.message.trim();

    if (msg.startsWith('TRANSFERS_DISABLED')) {
      return const BankActionException(
        code: 'TRANSFERS_DISABLED',
        message: 'خدمة التحويلات البنكية متوقفة مؤقتاً من الإدارة.',
      );
    }
    if (msg.startsWith('SENDER_FROZEN:')) {
      final String reason = msg.substring('SENDER_FROZEN:'.length).trim();
      return BankActionException(
        code: 'SENDER_FROZEN',
        isFrozen: true,
        message: reason.isEmpty
            ? 'تم تجميد التحويلات البنكية لهذا الحساب.'
            : reason,
      );
    }
    if (msg.startsWith('RECIPIENT_FROZEN')) {
      return const BankActionException(
        code: 'RECIPIENT_FROZEN',
        message: 'حساب المستلم مجمد عن استلام التحويلات حالياً.',
      );
    }
    if (msg.startsWith('SAME_DEVICE')) {
      return const BankActionException(
        code: 'SAME_DEVICE',
        message: 'يُمنع التحويل بين الحسابات المرتبطة بنفس الجهاز.',
      );
    }
    if (msg.startsWith('SAME_NETWORK')) {
      return const BankActionException(
        code: 'SAME_NETWORK',
        message: 'يُمنع التحويل بين حسابات مسجلة على نفس الشبكة مؤخراً.',
      );
    }
    if (msg.startsWith('ACCOUNT_TOO_NEW:')) {
      final List<String> parts = msg.split(':');
      final int? requiredHours = parts.length > 1 ? int.tryParse(parts[1]) : null;
      return BankActionException(
        code: 'ACCOUNT_TOO_NEW',
        message: requiredHours == null
            ? 'عمر الحساب لم يبلغ الحد الأدنى المطلوب للتحويل.'
            : 'يتطلب التحويل مرور $requiredHours ساعة على إنشاء الحساب.',
      );
    }
    if (msg.startsWith('HQ_TOO_LOW:')) {
      final List<String> parts = msg.split(':');
      final int? requiredHq = parts.length > 1 ? int.tryParse(parts[1]) : null;
      return BankActionException(
        code: 'HQ_TOO_LOW',
        message: requiredHq == null
            ? 'مستوى الشركة الأم أقل من الحد المطلوب للتحويل.'
            : 'يتطلب التحويل وصول الشركة الأم إلى المستوى $requiredHq على الأقل.',
      );
    }
    if (msg.startsWith('AMOUNT_TOO_LOW:')) {
      final int? minAmount =
          int.tryParse(msg.substring('AMOUNT_TOO_LOW:'.length).trim());
      return BankActionException(
        code: 'AMOUNT_TOO_LOW',
        message: minAmount == null
            ? 'المبلغ أقل من الحد الأدنى للتحويل.'
            : 'الحد الأدنى للتحويل هو ${NumberFormatter.full(minAmount)} كاش.',
      );
    }
    if (msg.startsWith('AMOUNT_TOO_HIGH:')) {
      final int? maxAmount =
          int.tryParse(msg.substring('AMOUNT_TOO_HIGH:'.length).trim());
      return BankActionException(
        code: 'AMOUNT_TOO_HIGH',
        message: maxAmount == null
            ? 'المبلغ يتجاوز الحد الأقصى للعملية الواحدة.'
            : 'الحد الأقصى للعملية الواحدة هو ${NumberFormatter.full(maxAmount)} كاش.',
      );
    }
    if (msg.startsWith('COOLDOWN:')) {
      final int? seconds =
          int.tryParse(msg.substring('COOLDOWN:'.length).trim());
      return BankActionException(
        code: 'COOLDOWN',
        cooldownSeconds: seconds,
        message: seconds == null
            ? 'فترة التهدئة بين التحويلات نشطة حالياً.'
            : 'يرجى الانتظار $seconds ثانية قبل تنفيذ تحويل جديد.',
      );
    }
    if (msg.startsWith('DAILY_COUNT_LIMIT:')) {
      final int? limit =
          int.tryParse(msg.substring('DAILY_COUNT_LIMIT:'.length).trim());
      return BankActionException(
        code: 'DAILY_COUNT_LIMIT',
        message: limit == null
            ? 'تم استهلاك الحد الأقصى لعدد التحويلات اليومية.'
            : 'بلغت الحد اليومي للعمليات ($limit تحويلات يومياً).',
      );
    }
    if (msg.startsWith('DAILY_SEND_CAP:')) {
      final int? remaining =
          int.tryParse(msg.substring('DAILY_SEND_CAP:'.length).trim());
      return BankActionException(
        code: 'DAILY_SEND_CAP',
        message: remaining == null
            ? 'يتجاوز المبلغ الحد اليومي المسموح للإرسال.'
            : 'المتبقي من حد الإرسال اليومي هو ${NumberFormatter.full(remaining)} كاش.',
      );
    }
    if (msg.startsWith('DAILY_RECEIVE_CAP:')) {
      final int? remaining =
          int.tryParse(msg.substring('DAILY_RECEIVE_CAP:'.length).trim());
      return BankActionException(
        code: 'DAILY_RECEIVE_CAP',
        message: remaining == null
            ? 'بلغ المستلم الحد اليومي المسموح للاستلام.'
            : 'المتبقي من حد استلام المستلم اليومي هو ${NumberFormatter.full(remaining)} كاش.',
      );
    }
    if (msg.startsWith('INSUFFICIENT_CASH')) {
      return const BankActionException(
        code: 'INSUFFICIENT_CASH',
        message: 'رصيد الكاش الحالي لا يكفي لإتمام هذا التحويل.',
      );
    }
    if (msg.startsWith('RECIPIENT_NOT_FOUND')) {
      return const BankActionException(
        code: 'RECIPIENT_NOT_FOUND',
        message: 'لم يتم العثور على حساب بهذا الرقم.',
      );
    }
    if (msg.startsWith('SELF_TRANSFER')) {
      return const BankActionException(
        code: 'SELF_TRANSFER',
        message: 'لا يمكنك التحويل إلى حسابك الشخصي.',
      );
    }
    if (msg.startsWith('NOTE_TOO_LONG')) {
      return const BankActionException(
        code: 'NOTE_TOO_LONG',
        message: 'ملاحظة التحويل يجب ألا تتجاوز 120 حرفاً.',
      );
    }

    return BankActionException(message: msg);
  }
}

final Provider<BankRepository?> bankRepositoryProvider =
    Provider<BankRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseBankRepository(client);
  },
);
