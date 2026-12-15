import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/alliance/domain/alliance_models.dart';
import 'package:kom/features/alliance/domain/alliance_war_models.dart';
import 'package:kom/features/alliance/domain/sovereign_projects.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AllianceActionException implements Exception {
  const AllianceActionException({
    required this.message,
    this.code,
    this.isOffline = false,
  });

  final String message;
  final String? code;
  final bool isOffline;

  @override
  String toString() => message;
}

class AllianceSnapshot {
  const AllianceSnapshot({
    required this.profile,
    required this.myAlliance,
    required this.members,
    required this.directory,
    required this.projectConfigs,
    required this.projects,
    required this.contributions,
    required this.globalConfig,
  });

  final PlayerProfile profile;
  final AllianceInfo? myAlliance;
  final List<AllianceMember> members;
  final List<AllianceInfo> directory;
  final List<SovereignProjectConfig> projectConfigs;
  final Map<String, AllianceSovereignProject> projects;
  final Map<String, List<SovereignProjectContribution>> contributions;
  final EconomyGlobalConfig globalConfig;
}

abstract class AllianceRepository {
  Future<AllianceSnapshot> fetchAllianceSnapshot({
    required String userId,
    PlayerProfile? fallbackProfile,
  });

  Future<AllianceMutationResult> createAlliance({
    required String name,
    required String tag,
    required String description,
    required String idempotencyKey,
  });

  Future<AllianceMutationResult> joinAlliance({
    required String allianceId,
    required String idempotencyKey,
  });

  Future<AllianceMutationResult> leaveAlliance({
    required String idempotencyKey,
  });

  Future<AllianceMutationResult> donateToTreasury({
    required int cashAmount,
    required int darkMatterAmount,
    required String idempotencyKey,
  });

  Future<AllianceMutationResult> contributeSovereignProject({
    required String projectKey,
    required int cashAmount,
    required int darkMatterAmount,
    required String idempotencyKey,
  });

  Future<AllianceMutationResult> claimSovereignDividend({
    required String projectKey,
    required String idempotencyKey,
  });

  Future<AllianceMutationResult> setMemberRank({
    required String targetUserId,
    required AllianceRole newRank,
  });

  Future<AllianceMutationResult> transferLeadership({
    required String targetUserId,
  });

  Future<AllianceMutationResult> kickMember({
    required String targetUserId,
  });

  Future<AllianceMutationResult> updateAnnouncement({
    required String description,
  });

  Stream<void> watchAllianceChanges(String userId, String? allianceId);

  Future<void> disposeRealtime();
}

abstract class Phase3AllianceRepository {
  Future<AllianceWarHubSnapshot> fetchWarHub();
  Future<void> buildAllianceBase({required int x, required int y});
  Future<void> declareAllianceWar(String targetAllianceId);
  Future<int> attackAllianceBase(String targetAllianceId);
}

class SupabaseAllianceRepository
    implements AllianceRepository, Phase3AllianceRepository {
  SupabaseAllianceRepository(this._client);

  final SupabaseClient _client;

  RealtimeChannel? _allianceChannel;
  StreamController<void>? _allianceController;

  @override
  Future<AllianceSnapshot> fetchAllianceSnapshot({
    required String userId,
    PlayerProfile? fallbackProfile,
  }) async {
    try {
      final PlayerProfile profile =
          await _fetchProfile(userId, fallbackProfile: fallbackProfile);
      final EconomyGlobalConfig globalConfig = await _fetchGlobalConfig();
      final List<SovereignProjectConfig> projectConfigs =
          await _fetchProjectConfigs();

      String? resolvedAllianceId = profile.allianceId;
      if (resolvedAllianceId == null || resolvedAllianceId.isEmpty) {
        resolvedAllianceId = await _fetchMembershipAllianceId(userId);
      }

      AllianceInfo? myAlliance;
      List<AllianceMember> members = const <AllianceMember>[];
      List<AllianceInfo> directory = const <AllianceInfo>[];
      Map<String, AllianceSovereignProject> projects =
          const <String, AllianceSovereignProject>{};
      Map<String, List<SovereignProjectContribution>> contributions =
          const <String, List<SovereignProjectContribution>>{};

      if (resolvedAllianceId != null && resolvedAllianceId.isNotEmpty) {
        myAlliance = await _fetchAllianceById(resolvedAllianceId);
        if (myAlliance != null) {
          final List<Object> details = await Future.wait<Object>(<Future<Object>>[
            _fetchMembers(resolvedAllianceId),
            _fetchProjects(resolvedAllianceId),
            _fetchContributions(resolvedAllianceId),
          ]);
          members = details[0] as List<AllianceMember>;
          projects = details[1] as Map<String, AllianceSovereignProject>;
          contributions =
              details[2] as Map<String, List<SovereignProjectContribution>>;
          if (members.isNotEmpty) {
            final int liveTotalPower = members.fold<int>(
              0,
              (int sum, AllianceMember m) => sum + m.powerScore,
            );
            myAlliance = myAlliance.copyWith(
              totalPower: liveTotalPower,
              memberCount: members.length,
            );
          }
        }
      }

      if (myAlliance == null) {
        directory = await _fetchDirectory();
      }

      return AllianceSnapshot(
        profile: profile.copyWith(
          allianceId: myAlliance?.id,
          clearAllianceId: myAlliance == null,
        ),
        myAlliance: myAlliance,
        members: members,
        directory: directory,
        projectConfigs: projectConfigs,
        projects: projects,
        contributions: contributions,
        globalConfig: globalConfig,
      );
    } on AllianceActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw _mapPostgrestError(error);
    } on SocketException catch (error) {
      throw AllianceActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw AllianceActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw AllianceActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<AllianceMutationResult> createAlliance({
    required String name,
    required String tag,
    required String description,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'create_alliance',
        params: <String, Object?>{
          'p_name': name,
          'p_tag': tag,
          'p_description': description,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر تأسيس التحالف على الخادم.',
      );

  @override
  Future<AllianceMutationResult> joinAlliance({
    required String allianceId,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'join_alliance',
        params: <String, Object?>{
          'p_alliance_id': allianceId,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر الانضمام إلى التحالف.',
      );

  @override
  Future<AllianceMutationResult> leaveAlliance({
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'leave_alliance',
        params: <String, Object?>{
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر مغادرة التحالف.',
      );

  @override
  Future<AllianceMutationResult> donateToTreasury({
    required int cashAmount,
    required int darkMatterAmount,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'donate_to_alliance_treasury',
        params: <String, Object?>{
          'p_cash_amount': cashAmount,
          'p_dark_matter_amount': darkMatterAmount,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر تحويل المساهمة لخزينة التحالف.',
      );

  @override
  Future<AllianceMutationResult> contributeSovereignProject({
    required String projectKey,
    required int cashAmount,
    required int darkMatterAmount,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'contribute_sovereign_project',
        params: <String, Object?>{
          'p_project_key': projectKey,
          'p_cash_amount': cashAmount,
          'p_dark_matter_amount': darkMatterAmount,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر إرسال التمويل للمشروع السيادي.',
      );

  @override
  Future<AllianceMutationResult> claimSovereignDividend({
    required String projectKey,
    required String idempotencyKey,
  }) =>
      _invokeRpc(
        rpcName: 'claim_sovereign_dividend',
        params: <String, Object?>{
          'p_project_key': projectKey,
          'p_idempotency_key': idempotencyKey,
        },
        fallbackError: 'تعذر تحصيل أرباح المساهمين.',
      );

  Future<AllianceMutationResult> _invokeRpc({
    required String rpcName,
    required Map<String, Object?> params,
    required String fallbackError,
  }) async {
    try {
      final Object? response = await _client.rpc<Object?>(
        rpcName,
        params: params,
      );
      if (response is Map<Object?, Object?>) {
        return AllianceMutationResult.fromJson(response);
      }
      throw AllianceActionException(message: fallbackError, isOffline: false);
    } on AllianceActionException {
      rethrow;
    } on PostgrestException catch (error) {
      throw _mapPostgrestError(error);
    } on SocketException catch (error) {
      throw AllianceActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw AllianceActionException(
        message: error.message ?? 'Connection timed out',
        isOffline: true,
      );
    } on Object catch (error) {
      throw AllianceActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Stream<void> watchAllianceChanges(String userId, String? allianceId) {
    unawaited(disposeRealtime());

    final StreamController<void> controller = StreamController<void>.broadcast();
    _allianceController = controller;

    final String channelKey =
        'alliance_${userId}_${allianceId ?? 'none'}';
    RealtimeChannel channel = _client.channel(channelKey).onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'alliance_members',
          callback: (PostgresChangePayload _) {
            if (!controller.isClosed) {
              controller.add(null);
            }
          },
        );

    if (allianceId != null && allianceId.isNotEmpty) {
      channel = channel
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'alliances',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'id',
              value: allianceId,
            ),
            callback: (PostgresChangePayload _) {
              if (!controller.isClosed) {
                controller.add(null);
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'alliance_sovereign_projects',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'alliance_id',
              value: allianceId,
            ),
            callback: (PostgresChangePayload _) {
              if (!controller.isClosed) {
                controller.add(null);
              }
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'sovereign_project_contributions',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'alliance_id',
              value: allianceId,
            ),
            callback: (PostgresChangePayload _) {
              if (!controller.isClosed) {
                controller.add(null);
              }
            },
          );
    } else {
      channel = channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'alliances',
        callback: (PostgresChangePayload _) {
          if (!controller.isClosed) {
            controller.add(null);
          }
        },
      );
    }

    channel.subscribe();
    _allianceChannel = channel;
    return controller.stream;
  }

  @override
  Future<void> disposeRealtime() async {
    final RealtimeChannel? channel = _allianceChannel;
    final StreamController<void>? controller = _allianceController;

    _allianceChannel = null;
    _allianceController = null;

    if (channel != null) {
      await _client.removeChannel(channel);
    }
    await controller?.close();
  }

  Future<PlayerProfile> _fetchProfile(
    String userId, {
    PlayerProfile? fallbackProfile,
  }) async {
    Map<Object?, Object?>? row;
    try {
      row = await _client
          .from('player_profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
    } on PostgrestException {
      row = await _client
          .from('player_profiles')
          .select()
          .eq('user_id', userId)
          .maybeSingle();
    }

    if (row == null) {
      if (fallbackProfile != null) {
        return fallbackProfile;
      }
      throw const AllianceActionException(
        message: 'تعذر العثور على ملف اللاعب.',
        isOffline: false,
      );
    }
    return PlayerProfile.fromJson(row);
  }

  Future<EconomyGlobalConfig> _fetchGlobalConfig() async {
    try {
      final Map<Object?, Object?>? row = await _client
          .from('economy_global_config')
          .select()
          .eq('id', 1)
          .maybeSingle();
      if (row != null) {
        return EconomyGlobalConfig.fromJson(row);
      }
    } on Object {
      // Fallback to canonical defaults if table isn't migrated yet.
    }
    return EconomyGlobalConfig.defaults;
  }

  Future<List<SovereignProjectConfig>> _fetchProjectConfigs() async {
    try {
      final List<Object?> rows = await _client
          .from('sovereign_project_configs')
          .select()
          .eq('enabled', true)
          .order('sort_order', ascending: true);
      final List<SovereignProjectConfig> configs = <SovereignProjectConfig>[];
      for (final Object? item in rows) {
        if (item is Map<Object?, Object?>) {
          final SovereignProjectConfig cfg =
              SovereignProjectConfig.fromJson(item);
          if (cfg.projectKey.isNotEmpty) {
            configs.add(cfg);
          }
        }
      }
      if (configs.isNotEmpty) {
        return configs;
      }
    } on Object {
      // Fallback to canonical catalog defaults.
    }
    return SovereignProjectCatalog.defaults;
  }

  Future<String?> _fetchMembershipAllianceId(String userId) async {
    try {
      final Map<Object?, Object?>? row = await _client
          .from('alliance_members')
          .select('alliance_id')
          .eq('user_id', userId)
          .maybeSingle();
      final Object? rawId = row?['alliance_id'];
      if (rawId is String && rawId.trim().isNotEmpty) {
        return rawId.trim();
      }
    } on Object {
      // Ignore if migration hasn't run yet.
    }
    return null;
  }

  Future<AllianceInfo?> _fetchAllianceById(String allianceId) async {
    final Map<Object?, Object?>? row = await _client
        .from('alliances')
        .select()
        .eq('id', allianceId)
        .maybeSingle();
    if (row == null) {
      return null;
    }
    return AllianceInfo.fromJson(row);
  }

  Future<List<AllianceInfo>> _fetchDirectory() async {
    try {
      final List<Object?> rows = await _client
          .from('alliances')
          .select()
          .eq('is_open', true)
          .order('total_power', ascending: false)
          .limit(30);
      final List<AllianceInfo> result = <AllianceInfo>[];
      for (final Object? item in rows) {
        if (item is Map<Object?, Object?>) {
          result.add(AllianceInfo.fromJson(item));
        }
      }
      return result;
    } on Object {
      return const <AllianceInfo>[];
    }
  }

  Future<List<AllianceMember>> _fetchMembers(String allianceId) async {
    final List<Object?> rows = await _client
        .from('alliance_members')
        .select()
        .eq('alliance_id', allianceId)
        .order('power_score', ascending: false);
    final List<AllianceMember> members = <AllianceMember>[];
    for (final Object? item in rows) {
      if (item is Map<Object?, Object?>) {
        members.add(AllianceMember.fromJson(item));
      }
    }
    if (members.isEmpty) {
      return members;
    }

    // Enrich with live power_score & company_name from player_profiles
    try {
      final List<String> ids = members
          .map((AllianceMember m) => m.userId)
          .where((String id) => id.isNotEmpty)
          .toList();
      if (ids.isNotEmpty) {
        final List<Object?> profRows = await _client
            .from('player_profiles')
            .select('id, power_score, company_name, display_name')
            .inFilter('id', ids);
        final Map<String, ({int power, String? name})> liveMap =
            <String, ({int power, String? name})>{};
        for (final Object? raw in profRows) {
          if (raw is Map<Object?, Object?>) {
            final String? pid = raw['id'] as String?;
            if (pid == null || pid.isEmpty) continue;
            final Object? rawPwr = raw['power_score'];
            final int pwr = rawPwr is num ? rawPwr.toInt() : 0;
            final String? cname = (raw['company_name'] as String?)?.trim();
            final String? dname = (raw['display_name'] as String?)?.trim();
            final String? bestName = (cname != null && cname.isNotEmpty)
                ? cname
                : ((dname != null && dname.isNotEmpty) ? dname : null);
            liveMap[pid] = (power: pwr, name: bestName);
          }
        }
        if (liveMap.isNotEmpty) {
          final List<AllianceMember> enriched = members.map((AllianceMember m) {
            final ({int power, String? name})? live = liveMap[m.userId];
            if (live == null) return m;
            return AllianceMember(
              allianceId: m.allianceId,
              userId: m.userId,
              displayName: live.name ?? m.displayName,
              accountCode: m.accountCode,
              powerScore: live.power > 0 ? live.power : m.powerScore,
              role: m.role,
              contributedCash: m.contributedCash,
              contributedDarkMatter: m.contributedDarkMatter,
              joinedAt: m.joinedAt,
            );
          }).toList()
            ..sort(
              (AllianceMember a, AllianceMember b) =>
                  b.powerScore.compareTo(a.powerScore),
            );
          return enriched;
        }
      }
    } on Object {
      // Fallback to alliance_members snapshot if profiles RLS restricts read.
    }
    return members;
  }

  Future<Map<String, AllianceSovereignProject>> _fetchProjects(
    String allianceId,
  ) async {
    final List<Object?> rows = await _client
        .from('alliance_sovereign_projects')
        .select()
        .eq('alliance_id', allianceId);
    final Map<String, AllianceSovereignProject> map =
        <String, AllianceSovereignProject>{};
    for (final Object? item in rows) {
      if (item is Map<Object?, Object?>) {
        final AllianceSovereignProject p =
            AllianceSovereignProject.fromJson(item);
        if (p.projectKey.isNotEmpty) {
          map[p.projectKey] = p;
        }
      }
    }
    return map;
  }

  Future<Map<String, List<SovereignProjectContribution>>> _fetchContributions(
    String allianceId,
  ) async {
    final List<Object?> rows = await _client
        .from('sovereign_project_contributions')
        .select()
        .eq('alliance_id', allianceId);
    final Map<String, List<SovereignProjectContribution>> grouped =
        <String, List<SovereignProjectContribution>>{};
    for (final Object? item in rows) {
      if (item is Map<Object?, Object?>) {
        final SovereignProjectContribution c =
            SovereignProjectContribution.fromJson(item);
        if (c.projectKey.isNotEmpty) {
          grouped
              .putIfAbsent(
                c.projectKey,
                () => <SovereignProjectContribution>[],
              )
              .add(c);
        }
      }
    }
    return grouped;
  }

  static AllianceActionException _mapPostgrestError(PostgrestException error) {
    final String msg = error.message.trim();
    return AllianceActionException(
      message: _translateError(msg),
      code: error.code,
      isOffline: false,
    );
  }

  static String _translateError(String raw) {
    final String msg = raw.trim();
    if (msg.startsWith('INVALID_ALLIANCE_NAME')) {
      return 'يجب أن يكون اسم التحالف بين 3 و40 حرفا.';
    }
    if (msg.startsWith('INVALID_ALLIANCE_TAG')) {
      return 'يجب أن يكون رمز التحالف من 2 إلى 5 أحرف أو أرقام إنجليزية كبيرة.';
    }
    if (msg.startsWith('ALREADY_IN_ALLIANCE')) {
      return 'أنت منضم بالفعل إلى تحالف نشط.';
    }
    if (msg.startsWith('ALLIANCE_TAG_TAKEN')) {
      return 'رمز التحالف مستخدم بالفعل؛ اختر رمزا آخر.';
    }
    if (msg.startsWith('ALLIANCE_NOT_FOUND')) {
      return 'التحالف المطلوب غير موجود أو تم حله.';
    }
    if (msg.startsWith('ALLIANCE_CLOSED')) {
      return 'هذا التحالف مغلق حاليا أمام الطلبات المباشرة.';
    }
    if (msg.startsWith('ALLIANCE_FULL')) {
      return 'اكتمل الحد الأقصى لأعضاء هذا التحالف.';
    }
    if (msg.startsWith('NOT_IN_ALLIANCE')) {
      return 'يجب الانضمام إلى تحالف أو تأسيس تحالف أولا.';
    }
    if (msg.startsWith('INVALID_DONATION_AMOUNT')) {
      return 'حدد كمية صالحة من الكاش أو المادة المظلمة للمساهمة.';
    }
    if (msg.startsWith('INSUFFICIENT_CASH')) {
      return 'رصيد الكاش الحالي غير كافٍ لإتمام هذه العملية.';
    }
    if (msg.startsWith('INSUFFICIENT_DARK_MATTER')) {
      return 'رصيد المادة المظلمة غير كافٍ لإتمام هذه المساهمة.';
    }
    if (msg.startsWith('INSUFFICIENT_ALLIANCE_MEMBERS')) {
      return 'عدد أعضاء التحالف الحالي أقل من الحد المطلوب لهذا المشروع السيادي.';
    }
    if (msg.startsWith('INSUFFICIENT_HQ_LEVEL')) {
      return 'مستوى الشركة الأم لديك أقل من المستوى المطلوب للمشاركة في هذا المشروع.';
    }
    if (msg.startsWith('PROJECT_ALREADY_ACTIVE')) {
      return 'اكتمل تمويل هذا المشروع السيادي وأصبح نشطا بالفعل.';
    }
    if (msg.startsWith('PROJECT_NOT_ACTIVE')) {
      return 'لا يزال هذا المشروع في مرحلة التمويل التعاوني.';
    }
    if (msg.startsWith('NO_PROJECT_CONTRIBUTION')) {
      return 'يستحق عوائد المشروع السيادي الأعضاء المساهمون في تمويله فقط.';
    }
    if (msg.startsWith('NOTHING_TO_CLAIM')) {
      return 'لا توجد أرباح سيادية جاهزة للتحصيل حاليا.';
    }
    if (msg.startsWith('INVALID_PROJECT_KEY')) {
      return 'معرّف المشروع السيادي غير معتمد في الخادم.';
    }
    if (msg.startsWith('LEADER_MUST_TRANSFER')) {
      return 'لا يمكن لزعيم التحالف (R5) المغادرة قبل نقل القيادة لعضو آخر أولاً.';
    }
    if (msg.startsWith('INSUFFICIENT_RANK')) {
      return 'رتبتك الحالية داخل التحالف لا تتيح تنفيذ هذا الإجراء.';
    }
    if (msg.startsWith('LEADER_ONLY')) {
      return 'هذا الإجراء مخصص لزعيم التحالف (R5) فقط.';
    }
    if (msg.startsWith('MEMBER_NOT_FOUND')) {
      return 'اللاعب المحدد لم يعد عضواً في التحالف.';
    }
    if (msg.contains('PGRST202') ||
        msg.contains('Could not find the function') ||
        msg.contains('does not exist')) {
      return 'نظام التحالفات غير محدث في قاعدة البيانات — يرجى تطبيق ملف ترقية Step 6.28 في Supabase.';
    }
    return msg;
  }

  @override
  Future<AllianceMutationResult> setMemberRank({
    required String targetUserId,
    required AllianceRole newRank,
  }) =>
      _invokeRpc(
        rpcName: 'set_alliance_member_rank',
        params: <String, Object?>{
          'p_target_user_id': targetUserId,
          'p_new_rank': newRank.dbValue,
        },
        fallbackError: 'تعذر تعديل رتبة العضو داخل التحالف.',
      );

  @override
  Future<AllianceMutationResult> transferLeadership({
    required String targetUserId,
  }) =>
      _invokeRpc(
        rpcName: 'transfer_alliance_leadership',
        params: <String, Object?>{'p_target_user_id': targetUserId},
        fallbackError: 'تعذر نقل قيادة التحالف.',
      );

  @override
  Future<AllianceMutationResult> kickMember({
    required String targetUserId,
  }) =>
      _invokeRpc(
        rpcName: 'kick_alliance_member',
        params: <String, Object?>{'p_target_user_id': targetUserId},
        fallbackError: 'تعذر طرد العضو من التحالف.',
      );

  @override
  Future<AllianceMutationResult> updateAnnouncement({
    required String description,
  }) =>
      _invokeRpc(
        rpcName: 'update_alliance_announcement',
        params: <String, Object?>{'p_description': description},
        fallbackError: 'تعذر تحديث إعلان التحالف.',
      );

  @override
  Future<AllianceWarHubSnapshot> fetchWarHub() async {
    try {
      final Object? raw = await _client.rpc<Object?>('get_alliance_war_hub');
      if (raw is! Map<Object?, Object?>) {
        return const AllianceWarHubSnapshot();
      }
      return AllianceWarHubSnapshot.fromJson(raw);
    } on PostgrestException catch (error) {
      throw AllianceActionException(message: _translateError(error.message));
    } on SocketException {
      throw const AllianceActionException(
        message: 'لا يوجد اتصال بالخادم.',
        isOffline: true,
      );
    } on TimeoutException {
      throw const AllianceActionException(
        message: 'انتهت مهلة الاتصال بالخادم.',
        isOffline: true,
      );
    }
  }

  @override
  Future<void> buildAllianceBase({required int x, required int y}) async {
    try {
      await _client.rpc<Object?>(
        'build_alliance_base',
        params: <String, Object?>{'p_x': x, 'p_y': y},
      );
    } on PostgrestException catch (error) {
      throw AllianceActionException(message: _translateError(error.message));
    }
  }

  @override
  Future<void> declareAllianceWar(String targetAllianceId) async {
    try {
      await _client.rpc<Object?>(
        'declare_alliance_war',
        params: <String, Object?>{'p_target_alliance_id': targetAllianceId},
      );
    } on PostgrestException catch (error) {
      throw AllianceActionException(message: _translateError(error.message));
    }
  }

  @override
  Future<int> attackAllianceBase(String targetAllianceId) async {
    try {
      final Object? raw = await _client.rpc<Object?>(
        'attack_alliance_base',
        params: <String, Object?>{'p_target_alliance_id': targetAllianceId},
      );
      if (raw is Map<Object?, Object?>) {
        final Object? dmg = raw['damage_dealt'];
        if (dmg is num) return dmg.toInt();
      }
      return 0;
    } on PostgrestException catch (error) {
      throw AllianceActionException(message: _translateError(error.message));
    }
  }
}

final Provider<AllianceRepository?> allianceRepositoryProvider =
    Provider<AllianceRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseAllianceRepository(client);
  },
);
