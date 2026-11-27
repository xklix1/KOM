import 'package:kom/features/boot/domain/boot_models.dart';

class BankTaxBreakdown {
  const BankTaxBreakdown({
    required this.grossAmount,
    required this.taxBps,
    required this.taxBurned,
    required this.netAmount,
  });

  final int grossAmount;
  final int taxBps;
  final int taxBurned;
  final int netAmount;

  String get taxPercentText {
    final double percent = taxBps / 100.0;
    if (percent == percent.roundToDouble()) {
      return '${percent.toInt()}%';
    }
    return '${percent.toStringAsFixed(1)}%';
  }
}

class BankTransferRules {
  const BankTransferRules({
    required this.isEnabled,
    required this.minAccountAgeHours,
    required this.minHqLevel,
    required this.minTransferAmount,
    required this.maxSingleTransferAmount,
    required this.taxBps,
    required this.dailySendCap,
    required this.dailyReceiveCap,
    required this.dailyTransferCountLimit,
    required this.transferCooldownSeconds,
    required this.enforceDeviceProtection,
    required this.enforceIpProtection,
  });

  const BankTransferRules.defaults()
      : isEnabled = true,
        minAccountAgeHours = 24,
        minHqLevel = 3,
        minTransferAmount = 500,
        maxSingleTransferAmount = 500000,
        taxBps = 800,
        dailySendCap = 1000000,
        dailyReceiveCap = 1000000,
        dailyTransferCountLimit = 5,
        transferCooldownSeconds = 300,
        enforceDeviceProtection = true,
        enforceIpProtection = true;

  final bool isEnabled;
  final int minAccountAgeHours;
  final int minHqLevel;
  final int minTransferAmount;
  final int maxSingleTransferAmount;
  final int taxBps;
  final int dailySendCap;
  final int dailyReceiveCap;
  final int dailyTransferCountLimit;
  final int transferCooldownSeconds;
  final bool enforceDeviceProtection;
  final bool enforceIpProtection;

  BankTaxBreakdown calculateBreakdown(int grossAmount) {
    if (grossAmount <= 0) {
      return BankTaxBreakdown(
        grossAmount: 0,
        taxBps: taxBps,
        taxBurned: 0,
        netAmount: 0,
      );
    }
    final int taxBurned =
        taxBps <= 0 ? 0 : ((grossAmount * taxBps) + 9999) ~/ 10000;
    final int netAmount =
        grossAmount > taxBurned ? grossAmount - taxBurned : 0;
    return BankTaxBreakdown(
      grossAmount: grossAmount,
      taxBps: taxBps,
      taxBurned: taxBurned,
      netAmount: netAmount,
    );
  }

  String get taxPercentText {
    final double percent = taxBps / 100.0;
    if (percent == percent.roundToDouble()) {
      return '${percent.toInt()}%';
    }
    return '${percent.toStringAsFixed(1)}%';
  }

  factory BankTransferRules.fromJson(Map<Object?, Object?> raw) {
    return BankTransferRules(
      isEnabled: _readBool(raw, const <String>['is_enabled']) ?? true,
      minAccountAgeHours:
          _readInt(raw, const <String>['min_account_age_hours']) ?? 24,
      minHqLevel: _readInt(raw, const <String>['min_hq_level']) ?? 3,
      minTransferAmount:
          _readInt(raw, const <String>['min_transfer_amount']) ?? 500,
      maxSingleTransferAmount:
          _readInt(raw, const <String>['max_single_transfer_amount']) ?? 500000,
      taxBps: _readInt(raw, const <String>['tax_bps']) ?? 800,
      dailySendCap: _readInt(raw, const <String>['daily_send_cap']) ?? 1000000,
      dailyReceiveCap:
          _readInt(raw, const <String>['daily_receive_cap']) ?? 1000000,
      dailyTransferCountLimit:
          _readInt(raw, const <String>['daily_transfer_count_limit']) ?? 5,
      transferCooldownSeconds:
          _readInt(raw, const <String>['transfer_cooldown_seconds']) ?? 300,
      enforceDeviceProtection:
          _readBool(raw, const <String>['enforce_device_protection']) ?? true,
      enforceIpProtection:
          _readBool(raw, const <String>['enforce_ip_protection']) ?? true,
    );
  }
}

class BankRecipientPreview {
  const BankRecipientPreview({
    required this.recipientId,
    required this.displayName,
    required this.accountCode,
    required this.hqLevel,
    required this.avatarId,
    required this.frameKey,
    required this.dailyReceiveRemaining,
    required this.isSameDevice,
    required this.isRecipientFrozen,
  });

  final String recipientId;
  final String displayName;
  final String accountCode;
  final int hqLevel;
  final String avatarId;
  final String frameKey;
  final int dailyReceiveRemaining;
  final bool isSameDevice;
  final bool isRecipientFrozen;

  bool get isBlocked => isSameDevice || isRecipientFrozen;

  factory BankRecipientPreview.fromJson(Map<Object?, Object?> raw) {
    return BankRecipientPreview(
      recipientId: _readString(raw, const <String>['recipient_id']) ?? '',
      displayName:
          _readString(raw, const <String>['display_name', 'company_name']) ??
              'شركة ناشئة',
      accountCode:
          (_readString(raw, const <String>['account_code']) ?? 'KOM-0000')
              .toUpperCase(),
      hqLevel: _readInt(raw, const <String>['hq_level']) ?? 1,
      avatarId: _readString(raw, const <String>['avatar_id']) ?? 'exec_gold',
      frameKey: _readString(raw, const <String>['frame_key']) ?? 'bronze_edge',
      dailyReceiveRemaining:
          _readInt(raw, const <String>['daily_receive_remaining']) ?? 0,
      isSameDevice: _readBool(raw, const <String>['is_same_device']) ?? false,
      isRecipientFrozen:
          _readBool(raw, const <String>['is_recipient_frozen']) ?? false,
    );
  }
}

class BankTransferRecord {
  const BankTransferRecord({
    required this.id,
    required this.idempotencyKey,
    required this.senderId,
    required this.senderName,
    required this.senderAccountCode,
    required this.recipientId,
    required this.recipientName,
    required this.recipientAccountCode,
    required this.grossAmount,
    required this.taxBps,
    required this.taxBurned,
    required this.netAmount,
    required this.status,
    required this.createdAtUtc,
    this.note,
  });

  final String id;
  final String idempotencyKey;
  final String senderId;
  final String senderName;
  final String senderAccountCode;
  final String recipientId;
  final String recipientName;
  final String recipientAccountCode;
  final int grossAmount;
  final int taxBps;
  final int taxBurned;
  final int netAmount;
  final String? note;
  final String status;
  final DateTime createdAtUtc;

  bool isOutgoingFor(String userId) => senderId == userId;

  factory BankTransferRecord.fromJson(Map<Object?, Object?> raw) {
    return BankTransferRecord(
      id: _readString(raw, const <String>['id']) ?? '',
      idempotencyKey:
          _readString(raw, const <String>['idempotency_key']) ?? '',
      senderId: _readString(raw, const <String>['sender_id']) ?? '',
      senderName:
          _readString(raw, const <String>['sender_name']) ?? 'شركة ناشئة',
      senderAccountCode:
          _readString(raw, const <String>['sender_account_code']) ?? '',
      recipientId: _readString(raw, const <String>['recipient_id']) ?? '',
      recipientName:
          _readString(raw, const <String>['recipient_name']) ?? 'شركة ناشئة',
      recipientAccountCode:
          _readString(raw, const <String>['recipient_account_code']) ?? '',
      grossAmount: _readInt(raw, const <String>['gross_amount']) ?? 0,
      taxBps: _readInt(raw, const <String>['tax_bps']) ?? 0,
      taxBurned: _readInt(raw, const <String>['tax_burned']) ?? 0,
      netAmount: _readInt(raw, const <String>['net_amount']) ?? 0,
      note: _readString(raw, const <String>['note']),
      status: _readString(raw, const <String>['status']) ?? 'completed',
      createdAtUtc: _readDateTime(raw, const <String>['created_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

class BankAccountSummary {
  const BankAccountSummary({
    required this.profile,
    required this.rules,
    required this.accountAgeHours,
    required this.dailySentAmount,
    required this.dailySendCount,
    required this.dailyReceivedAmount,
    required this.isFrozen,
    this.cooldownEndsAtUtc,
    this.freezeReason,
    this.freezeExpiresAtUtc,
  });

  final PlayerProfile profile;
  final BankTransferRules rules;
  final int accountAgeHours;
  final int dailySentAmount;
  final int dailySendCount;
  final int dailyReceivedAmount;
  final DateTime? cooldownEndsAtUtc;
  final bool isFrozen;
  final String? freezeReason;
  final DateTime? freezeExpiresAtUtc;

  int get dailySendRemaining {
    final int rem = rules.dailySendCap - dailySentAmount;
    return rem < 0 ? 0 : rem;
  }

  int get dailyReceiveRemaining {
    final int rem = rules.dailyReceiveCap - dailyReceivedAmount;
    return rem < 0 ? 0 : rem;
  }

  int get dailyCountRemaining {
    final int rem = rules.dailyTransferCountLimit - dailySendCount;
    return rem < 0 ? 0 : rem;
  }

  bool get meetsAgeRequirement => accountAgeHours >= rules.minAccountAgeHours;

  bool get meetsHqRequirement => profile.hqLevel >= rules.minHqLevel;

  Duration cooldownRemainingAt(DateTime nowUtc) {
    final DateTime? target = cooldownEndsAtUtc;
    if (target == null) {
      return Duration.zero;
    }
    final Duration diff = target.toUtc().difference(nowUtc.toUtc());
    return diff.isNegative ? Duration.zero : diff;
  }

  bool canSendAt(DateTime nowUtc) {
    return rules.isEnabled &&
        !isFrozen &&
        meetsAgeRequirement &&
        meetsHqRequirement &&
        dailyCountRemaining > 0 &&
        dailySendRemaining >= rules.minTransferAmount &&
        cooldownRemainingAt(nowUtc) == Duration.zero;
  }

  BankAccountSummary copyWith({
    PlayerProfile? profile,
    BankTransferRules? rules,
    int? accountAgeHours,
    int? dailySentAmount,
    int? dailySendCount,
    int? dailyReceivedAmount,
    DateTime? cooldownEndsAtUtc,
    bool clearCooldownEndsAt = false,
    bool? isFrozen,
    String? freezeReason,
    bool clearFreezeReason = false,
    DateTime? freezeExpiresAtUtc,
    bool clearFreezeExpiresAt = false,
  }) {
    return BankAccountSummary(
      profile: profile ?? this.profile,
      rules: rules ?? this.rules,
      accountAgeHours: accountAgeHours ?? this.accountAgeHours,
      dailySentAmount: dailySentAmount ?? this.dailySentAmount,
      dailySendCount: dailySendCount ?? this.dailySendCount,
      dailyReceivedAmount: dailyReceivedAmount ?? this.dailyReceivedAmount,
      cooldownEndsAtUtc: clearCooldownEndsAt
          ? null
          : (cooldownEndsAtUtc ?? this.cooldownEndsAtUtc),
      isFrozen: isFrozen ?? this.isFrozen,
      freezeReason:
          clearFreezeReason ? null : (freezeReason ?? this.freezeReason),
      freezeExpiresAtUtc: clearFreezeExpiresAt
          ? null
          : (freezeExpiresAtUtc ?? this.freezeExpiresAtUtc),
    );
  }

  factory BankAccountSummary.fromJson(
    Map<Object?, Object?> raw, {
    PlayerProfile? fallbackProfile,
  }) {
    final Object? profileObj = raw['profile'];
    final PlayerProfile parsedProfile = profileObj is Map<Object?, Object?>
        ? PlayerProfile.fromJson(profileObj)
        : (fallbackProfile ??
            const PlayerProfile(
              id: '',
              accountCode: 'KOM-0000',
              displayName: 'شركة ناشئة',
              hqLevel: 1,
              cash: 0,
              bullion: 0,
              powerScore: 0,
            ));

    final Object? settingsObj = raw['settings'];
    final BankTransferRules parsedRules = settingsObj is Map<Object?, Object?>
        ? BankTransferRules.fromJson(settingsObj)
        : const BankTransferRules.defaults();

    return BankAccountSummary(
      profile: parsedProfile,
      rules: parsedRules,
      accountAgeHours: _readInt(raw, const <String>['account_age_hours']) ?? 0,
      dailySentAmount: _readInt(raw, const <String>['daily_sent_amount']) ?? 0,
      dailySendCount: _readInt(raw, const <String>['daily_send_count']) ?? 0,
      dailyReceivedAmount:
          _readInt(raw, const <String>['daily_received_amount']) ?? 0,
      cooldownEndsAtUtc: _readDateTime(raw, const <String>['cooldown_ends_at']),
      isFrozen: _readBool(raw, const <String>['is_frozen']) ?? false,
      freezeReason: _readString(raw, const <String>['freeze_reason']),
      freezeExpiresAtUtc:
          _readDateTime(raw, const <String>['freeze_expires_at']),
    );
  }
}

class BankTransferResult {
  const BankTransferResult({
    required this.transfer,
    required this.senderCashAfter,
    required this.taxBurned,
    required this.netAmount,
    required this.serverNowUtc,
  });

  final BankTransferRecord transfer;
  final int senderCashAfter;
  final int taxBurned;
  final int netAmount;
  final DateTime serverNowUtc;

  factory BankTransferResult.fromJson(Map<Object?, Object?> raw) {
    final Object? transferObj = raw['transfer'];
    final BankTransferRecord parsedTransfer =
        transferObj is Map<Object?, Object?>
            ? BankTransferRecord.fromJson(transferObj)
            : BankTransferRecord.fromJson(raw);

    return BankTransferResult(
      transfer: parsedTransfer,
      senderCashAfter:
          _readInt(raw, const <String>['sender_cash_after']) ?? 0,
      taxBurned:
          _readInt(raw, const <String>['tax_burned']) ?? parsedTransfer.taxBurned,
      netAmount:
          _readInt(raw, const <String>['net_amount']) ?? parsedTransfer.netAmount,
      serverNowUtc: _readDateTime(raw, const <String>['server_now_utc']) ??
          parsedTransfer.createdAtUtc,
    );
  }
}

class BankState {
  const BankState({
    this.isLoading = false,
    this.isLookingUpRecipient = false,
    this.isSubmitting = false,
    this.isOffline = false,
    this.summary,
    this.recipientPreview,
    this.history = const <BankTransferRecord>[],
    this.errorMessage,
    this.feedbackMessage,
  });

  final bool isLoading;
  final bool isLookingUpRecipient;
  final bool isSubmitting;
  final bool isOffline;
  final BankAccountSummary? summary;
  final BankRecipientPreview? recipientPreview;
  final List<BankTransferRecord> history;
  final String? errorMessage;
  final String? feedbackMessage;

  BankState copyWith({
    bool? isLoading,
    bool? isLookingUpRecipient,
    bool? isSubmitting,
    bool? isOffline,
    BankAccountSummary? summary,
    BankRecipientPreview? recipientPreview,
    bool clearRecipientPreview = false,
    List<BankTransferRecord>? history,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? feedbackMessage,
    bool clearFeedbackMessage = false,
  }) {
    return BankState(
      isLoading: isLoading ?? this.isLoading,
      isLookingUpRecipient:
          isLookingUpRecipient ?? this.isLookingUpRecipient,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isOffline: isOffline ?? this.isOffline,
      summary: summary ?? this.summary,
      recipientPreview: clearRecipientPreview
          ? null
          : (recipientPreview ?? this.recipientPreview),
      history: history ?? this.history,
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

bool? _readBool(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  if (value is String) {
    final String lower = value.trim().toLowerCase();
    if (lower == 'true' || lower == '1') {
      return true;
    }
    if (lower == 'false' || lower == '0') {
      return false;
    }
  }
  return null;
}

int? _readInt(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value.trim()) ?? double.tryParse(value.trim())?.toInt();
  }
  return null;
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
