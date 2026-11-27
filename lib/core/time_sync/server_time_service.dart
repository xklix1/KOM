import 'package:flutter_riverpod/flutter_riverpod.dart';

class ServerTimeState {
  const ServerTimeState({
    this.offset = Duration.zero,
    this.isSynced = false,
    this.lastSyncedServerUtc,
  });

  final Duration offset;
  final bool isSynced;
  final DateTime? lastSyncedServerUtc;

  ServerTimeState copyWith({
    Duration? offset,
    bool? isSynced,
    DateTime? lastSyncedServerUtc,
  }) {
    return ServerTimeState(
      offset: offset ?? this.offset,
      isSynced: isSynced ?? this.isSynced,
      lastSyncedServerUtc: lastSyncedServerUtc ?? this.lastSyncedServerUtc,
    );
  }
}

class ServerTimeSync extends StateNotifier<ServerTimeState> {
  ServerTimeSync({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now,
        super(const ServerTimeState());

  final DateTime Function() _clock;

  void syncWithServerUtc(DateTime serverUtc, {DateTime? deviceUtcNow}) {
    final DateTime normalizedServer = serverUtc.toUtc();
    final DateTime referenceDevice = (deviceUtcNow ?? _clock()).toUtc();
    final Duration computedOffset = normalizedServer.difference(
      referenceDevice,
    );

    state = ServerTimeState(
      offset: computedOffset,
      isSynced: true,
      lastSyncedServerUtc: normalizedServer,
    );
  }

  DateTime get nowUtc => _clock().toUtc().add(state.offset);

  Duration remainingUntil(DateTime targetUtc) {
    final Duration diff = targetUtc.toUtc().difference(nowUtc);
    return diff.isNegative ? Duration.zero : diff;
  }

  void reset() {
    state = const ServerTimeState();
  }
}

String formatCountdown(Duration remaining, {required bool isArabic}) {
  final Duration safe = remaining.isNegative ? Duration.zero : remaining;
  final int days = safe.inDays;
  final int hours = safe.inHours % 24;
  final int minutes = safe.inMinutes % 60;
  final int seconds = safe.inSeconds % 60;

  final String hh = hours.toString().padLeft(2, '0');
  final String mm = minutes.toString().padLeft(2, '0');
  final String ss = seconds.toString().padLeft(2, '0');

  if (days > 0) {
    final String daySuffix = isArabic ? 'يوم' : 'd';
    return '$days $daySuffix $hh:$mm:$ss';
  }
  return '$hh:$mm:$ss';
}

final StateNotifierProvider<ServerTimeSync, ServerTimeState> serverTimeProvider =
    StateNotifierProvider<ServerTimeSync, ServerTimeState>(
  (Ref ref) => ServerTimeSync(),
);
