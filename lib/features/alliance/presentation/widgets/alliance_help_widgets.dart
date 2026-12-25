import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/features/alliance/presentation/widgets/alliance_simplified_tabs.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AllianceHelpRequestItem {
  const AllianceHelpRequestItem({
    required this.id,
    required this.requesterId,
    required this.requesterName,
    required this.helpType,
    required this.targetId,
    required this.targetLabel,
    required this.helpsReceived,
    required this.maxHelps,
    required this.canHelp,
  });

  factory AllianceHelpRequestItem.fromJson(Map<String, dynamic> j) {
    return AllianceHelpRequestItem(
      id: (j['id'] ?? '').toString(),
      requesterId: (j['requester_id'] ?? '').toString(),
      requesterName: (j['requester_name'] ?? 'قائد').toString(),
      helpType: (j['help_type'] ?? 'build').toString(),
      targetId: (j['target_id'] ?? '').toString(),
      targetLabel: (j['target_label'] ?? '').toString(),
      helpsReceived: (j['helps_received'] as num?)?.toInt() ?? 0,
      maxHelps: (j['max_helps'] as num?)?.toInt() ?? 5,
      canHelp: j['can_help'] == true,
    );
  }

  final String id;
  final String requesterId;
  final String requesterName;
  final String helpType;
  final String targetId;
  final String targetLabel;
  final int helpsReceived;
  final int maxHelps;
  final bool canHelp;

  String typeLabel(bool isArabic) {
    return switch (helpType) {
      'build' => isArabic ? 'بناء' : 'Build',
      'research' => isArabic ? 'أبحاث' : 'Research',
      'heal' => isArabic ? 'علاج' : 'Heal',
      _ => helpType,
    };
  }
}

class AllianceHelpState {
  const AllianceHelpState({
    this.inAlliance = false,
    this.helpableCount = 0,
    this.dailyPointsEarned = 0,
    this.dailyPointsMax = 500,
    this.requests = const <AllianceHelpRequestItem>[],
    this.isSubmitting = false,
  });

  final bool inAlliance;
  final int helpableCount;
  final int dailyPointsEarned;
  final int dailyPointsMax;
  final List<AllianceHelpRequestItem> requests;
  final bool isSubmitting;

  AllianceHelpState copyWith({
    bool? inAlliance,
    int? helpableCount,
    int? dailyPointsEarned,
    int? dailyPointsMax,
    List<AllianceHelpRequestItem>? requests,
    bool? isSubmitting,
  }) {
    return AllianceHelpState(
      inAlliance: inAlliance ?? this.inAlliance,
      helpableCount: helpableCount ?? this.helpableCount,
      dailyPointsEarned: dailyPointsEarned ?? this.dailyPointsEarned,
      dailyPointsMax: dailyPointsMax ?? this.dailyPointsMax,
      requests: requests ?? this.requests,
      isSubmitting: isSubmitting ?? this.isSubmitting,
    );
  }
}

class AllianceHelpController extends Notifier<AllianceHelpState> {
  @override
  AllianceHelpState build() => const AllianceHelpState();

  SupabaseClient? _safeClient() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  Future<void> refresh() async {
    final SupabaseClient? client = _safeClient();
    if (client == null || client.auth.currentUser == null) {
      return;
    }
    try {
      final dynamic res =
          await client.rpc<dynamic>('get_alliance_help_requests');
      if (res is Map<String, dynamic>) {
        final List<dynamic> rawList =
            (res['requests'] as List<dynamic>?) ?? const <dynamic>[];
        state = state.copyWith(
          inAlliance: res['in_alliance'] == true,
          helpableCount: (res['helpable_count'] as num?)?.toInt() ?? 0,
          dailyPointsEarned:
              (res['daily_help_points_earned'] as num?)?.toInt() ?? 0,
          dailyPointsMax: (res['daily_help_points_max'] as num?)?.toInt() ?? 500,
          requests: rawList
              .whereType<Map<String, dynamic>>()
              .map(AllianceHelpRequestItem.fromJson)
              .toList(growable: false),
        );
      }
    } catch (_) {
      // Silent fallback when offline or in unit tests
    }
  }

  Future<String> requestHelp({
    required String helpType,
    required String targetId,
    required String targetLabel,
  }) async {
    final SupabaseClient? client = _safeClient();
    if (client == null) {
      return 'غير متصل بالسيرفر حالياً.';
    }
    state = state.copyWith(isSubmitting: true);
    try {
      final dynamic res = await client.rpc<dynamic>(
        'request_alliance_help',
        params: <String, dynamic>{
          'p_help_type': helpType,
          'p_target_id': targetId,
          'p_target_label': targetLabel,
        },
      );
      await refresh();
      state = state.copyWith(isSubmitting: false);
      if (res is Map<String, dynamic> && res['already_requested'] == true) {
        return 'تم إرسال طلب المساعدة للتحالف مسبقاً!';
      }
      return 'تم إرسال طلب مساعدة التحالف بنجاح! 🤝';
    } catch (e) {
      state = state.copyWith(isSubmitting: false);
      if (e is PostgrestException) {
        return e.message;
      }
      return e.toString().replaceFirst('Exception: ', '');
    }
  }

  Future<({int helped, int points, String message})> helpAll() async {
    final SupabaseClient? client = _safeClient();
    if (client == null) {
      return (helped: 0, points: 0, message: 'غير متصل بالسيرفر.');
    }
    state = state.copyWith(isSubmitting: true);
    try {
      final dynamic res =
          await client.rpc<dynamic>('help_all_alliance_members');
      await refresh();
      unawaited(ref.read(allianceHubExtraProvider.notifier).refresh());
      state = state.copyWith(isSubmitting: false);
      if (res is Map<String, dynamic>) {
        final int helped = (res['helped_count'] as num?)?.toInt() ?? 0;
        final int pts = (res['points_awarded'] as num?)?.toInt() ?? 0;
        if (helped == 0) {
          return (
            helped: 0,
            points: 0,
            message: 'لا توجد طلبات مساعدة متاحة حالياً.',
          );
        }
        final String msg = pts > 0
            ? '🤝 تمت مساعدة $helped حليف (+$pts نقطة تبرع)!'
            : '🤝 تمت مساعدة $helped حليف بنجاح!';
        return (helped: helped, points: pts, message: msg);
      }
      return (helped: 0, points: 0, message: 'تم تحديث المساعدات.');
    } catch (e) {
      state = state.copyWith(isSubmitting: false);
      final String msg = e is PostgrestException
          ? e.message
          : e.toString().replaceFirst('Exception: ', '');
      return (helped: 0, points: 0, message: msg);
    }
  }
}

final NotifierProvider<AllianceHelpController, AllianceHelpState>
    allianceHelpProvider =
    NotifierProvider<AllianceHelpController, AllianceHelpState>(
  AllianceHelpController.new,
);

/// Compact floating 1-tap "Help All" orb shown in City HUD when allies need help
class AllianceHelpFloatingOrb extends StatelessWidget {
  const AllianceHelpFloatingOrb({super.key});

  @override
  Widget build(BuildContext context) {
    final bool hasProviderScope =
        context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() !=
                null ||
            context.findAncestorWidgetOfExactType<ProviderScope>() != null;
    if (!hasProviderScope) {
      return const SizedBox.shrink();
    }
    return const _AllianceHelpFloatingOrbInner();
  }
}

class _AllianceHelpFloatingOrbInner extends ConsumerStatefulWidget {
  const _AllianceHelpFloatingOrbInner();

  @override
  ConsumerState<_AllianceHelpFloatingOrbInner> createState() =>
      _AllianceHelpFloatingOrbState();
}

class _AllianceHelpFloatingOrbState
    extends ConsumerState<_AllianceHelpFloatingOrbInner> {
  Timer? _poller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ref.read(allianceHelpProvider.notifier).refresh());
      }
    });
    _poller = Timer.periodic(const Duration(seconds: 25), (_) {
      if (mounted) {
        unawaited(ref.read(allianceHelpProvider.notifier).refresh());
      }
    });
  }

  @override
  void dispose() {
    _poller?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AllianceHelpState helpState = ref.watch(allianceHelpProvider);
    if (!helpState.inAlliance || helpState.helpableCount <= 0) {
      return const SizedBox.shrink();
    }
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Tooltip(
      message: isArabic ? 'مساعدة أصدقاء التحالف' : 'Help Alliance Members',
      child: InkWell(
        key: const Key('hud_alliance_help_orb'),
        borderRadius: BorderRadius.circular(24),
        onTap: helpState.isSubmitting
            ? null
            : () async {
                final ({int helped, int points, String message}) result =
                    await ref.read(allianceHelpProvider.notifier).helpAll();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(result.message),
                    behavior: SnackBarBehavior.floating,
                    backgroundColor: const Color(0xFF14281D),
                  ),
                );
              },
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[Color(0xFF1E8E5A), Color(0xFF0E472D)],
                ),
                border: Border.all(color: AppColors.goldBright, width: 1.8),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: const Color(0xFF22C55E).withValues(alpha: 0.45),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const Icon(
                    LucideIcons.heartHandshake,
                    color: Color(0xFFFFF4D2),
                    size: 18,
                  ),
                  Text(
                    isArabic ? 'مساعدة' : 'Help',
                    style: const TextStyle(
                      color: Color(0xFFFFF4D2),
                      fontSize: 8.5,
                      fontWeight: FontWeight.w900,
                      height: 1.0,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: -4,
              right: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFFDC2626),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white, width: 1),
                ),
                child: Text(
                  '${helpState.helpableCount}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Inline card inside Alliance Screen (Members tab) showing pending help requests + Help All button
class AllianceHelpSectionCard extends ConsumerStatefulWidget {
  const AllianceHelpSectionCard({
    required this.isArabic,
    super.key,
  });

  final bool isArabic;

  @override
  ConsumerState<AllianceHelpSectionCard> createState() =>
      _AllianceHelpSectionCardState();
}

class _AllianceHelpSectionCardState
    extends ConsumerState<AllianceHelpSectionCard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ref.read(allianceHelpProvider.notifier).refresh());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AllianceHelpState help = ref.watch(allianceHelpProvider);
    if (!help.inAlliance) {
      return const SizedBox.shrink();
    }
    final bool isAr = widget.isArabic;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF10241D), Color(0xFF0C1522)],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: help.helpableCount > 0
              ? const Color(0xFF22C55E).withValues(alpha: 0.75)
              : const Color(0xFF28354B),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                LucideIcons.heartHandshake,
                color: Color(0xFF52D17C),
                size: 18,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isAr
                          ? 'مساعدة التحالف (${help.requests.length} طلب نشط)'
                          : 'Alliance Help (${help.requests.length} active)',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      isAr
                          ? 'نقاط المساعدة اليومية: ${help.dailyPointsEarned} / ${help.dailyPointsMax}'
                          : 'Daily Help Points: ${help.dailyPointsEarned} / ${help.dailyPointsMax}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              if (help.helpableCount > 0)
                ElevatedButton.icon(
                  onPressed: help.isSubmitting
                      ? null
                      : () async {
                          final ({int helped, int points, String message}) res =
                              await ref
                                  .read(allianceHelpProvider.notifier)
                                  .helpAll();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(res.message),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                  icon: const Icon(LucideIcons.sparkles, size: 13),
                  label: Text(
                    isAr
                        ? 'مساعدة الكل (${help.helpableCount})'
                        : 'Help All (${help.helpableCount})',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF22C55E),
                    foregroundColor: const Color(0xFF06160D),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
            ],
          ),
          if (help.requests.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            for (final AllianceHelpRequestItem r in help.requests.take(4))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1D352B),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        r.typeLabel(isAr),
                        style: const TextStyle(
                          color: Color(0xFF52D17C),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${r.requesterName}: ${r.targetLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${r.helpsReceived}/${r.maxHelps}',
                      style: const TextStyle(
                        color: AppColors.goldBright,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
