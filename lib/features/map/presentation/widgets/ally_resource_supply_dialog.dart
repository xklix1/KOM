import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/aaa_popup_frame.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/map/domain/world_map_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AllyResourceSupplyDialog extends ConsumerStatefulWidget {
  const AllyResourceSupplyDialog({
    required this.targetCoord,
    required this.targetName,
    required this.isArabic,
    super.key,
  });

  final MapCoord targetCoord;
  final String targetName;
  final bool isArabic;

  static Future<void> show(
    BuildContext context, {
    required MapCoord targetCoord,
    required String targetName,
    required bool isArabic,
  }) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext _) => AllyResourceSupplyDialog(
        targetCoord: targetCoord,
        targetName: targetName,
        isArabic: isArabic,
      ),
    );
  }

  @override
  ConsumerState<AllyResourceSupplyDialog> createState() =>
      _AllyResourceSupplyDialogState();
}

class _AllyResourceSupplyDialogState
    extends ConsumerState<AllyResourceSupplyDialog> {
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  int _hqLevel = 1;
  int _maxCargo = 100000;
  int _dailyUsed = 0;
  int _dailyMax = 10;
  int _taxPercent = 15;
  int _travelSeconds = 30;
  String _receiverName = '';

  int _availCash = 0;
  int _availFood = 0;
  int _availIron = 0;
  int _availOil = 0;

  int _sendCash = 0;
  int _sendFood = 0;
  int _sendIron = 0;
  int _sendOil = 0;

  int get _totalSelected => _sendCash + _sendFood + _sendIron + _sendOil;
  int get _remainingCargo => math.max(0, _maxCargo - _totalSelected);

  @override
  void initState() {
    super.initState();
    _receiverName = widget.targetName;
    unawaited(_loadStatus());
  }

  Future<void> _loadStatus() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final dynamic res = await Supabase.instance.client.rpc<dynamic>(
        'get_ally_supply_status',
        params: <String, dynamic>{
          'p_target_x': widget.targetCoord.x,
          'p_target_y': widget.targetCoord.y,
        },
      );
      if (!mounted) return;
      if (res is Map<String, dynamic>) {
        setState(() {
          _hqLevel = (res['hq_level'] as num?)?.toInt() ?? 1;
          _maxCargo = (res['max_per_convoy'] as num?)?.toInt() ?? 100000;
          _dailyUsed = (res['daily_used'] as num?)?.toInt() ?? 0;
          _dailyMax = (res['daily_max'] as num?)?.toInt() ?? 10;
          _taxPercent = (res['tax_percent'] as num?)?.toInt() ?? 15;
          _travelSeconds = (res['travel_seconds'] as num?)?.toInt() ?? 30;
          _receiverName =
              (res['receiver_name'] ?? widget.targetName).toString();
          _availCash = (res['sender_cash'] as num?)?.toInt() ?? 0;
          _availFood = (res['sender_food'] as num?)?.toInt() ?? 0;
          _availIron = (res['sender_iron'] as num?)?.toInt() ?? 0;
          _availOil = (res['sender_oil'] as num?)?.toInt() ?? 0;
          _loading = false;
        });
      } else {
        setState(() => _loading = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is PostgrestException
            ? e.message
            : e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _dispatch() async {
    if (_totalSelected <= 0 || _submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final dynamic res = await Supabase.instance.client.rpc<dynamic>(
        'dispatch_ally_resource_supply',
        params: <String, dynamic>{
          'p_target_x': widget.targetCoord.x,
          'p_target_y': widget.targetCoord.y,
          'p_cash': _sendCash,
          'p_food': _sendFood,
          'p_iron': _sendIron,
          'p_oil': _sendOil,
        },
      );
      unawaited(ref.read(hqControllerProvider.notifier).refreshCity());
      if (!mounted) return;
      final int secs = res is Map<String, dynamic>
          ? ((res['travel_seconds'] as num?)?.toInt() ?? _travelSeconds)
          : _travelSeconds;
      final NavigatorState nav = Navigator.of(context);
      final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
      nav.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF14281D),
            content: Text(
              widget.isArabic
                  ? '🚚 انطلقت قافلة الإمداد إلى $_receiverName! ستصل خلال ${_formatDuration(secs)}.'
                  : '🚚 Supply convoy dispatched to $_receiverName! Arrives in ${_formatDuration(secs)}.',
            ),
          ),
        );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e is PostgrestException
            ? e.message
            : e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  String _formatDuration(int seconds) {
    final int m = seconds ~/ 60;
    final int s = seconds % 60;
    if (m == 0) return widget.isArabic ? '$s ثانية' : '${s}s';
    if (s == 0) return widget.isArabic ? '$m دقيقة' : '${m}m';
    return widget.isArabic ? '$m د $s ث' : '${m}m ${s}s';
  }

  Widget _buildResourceSlider({
    required String label,
    required IconData icon,
    required Color color,
    required int available,
    required int current,
    required ValueChanged<int> onChanged,
  }) {
    final int maxAllowed = math.min(available, current + _remainingCargo);
    final double sliderMax = math.max(1.0, maxAllowed.toDouble());
    final double sliderVal = current.toDouble().clamp(0.0, sliderMax);
    final int netDelivered = (current * (100 - _taxPercent) / 100).floor();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF101827),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Text(
                '${NumberFormatter.compact(current)} / ${NumberFormatter.compact(available)}',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (current > 0) ...<Widget>[
                const SizedBox(width: 6),
                Text(
                  '(→ ${NumberFormatter.compact(netDelivered)})',
                  style: const TextStyle(
                    color: Color(0xFF52D17C),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            ),
            child: Slider(
              value: maxAllowed <= 0 ? 0 : sliderVal,
              min: 0,
              max: sliderMax,
              activeColor: color,
              inactiveColor: const Color(0xFF233046),
              onChanged: maxAllowed <= 0
                  ? null
                  : (double v) {
                      final int stepped = ((v / 1000).round() * 1000)
                          .clamp(0, maxAllowed);
                      onChanged(stepped == 0 && v > 0 ? v.round() : stepped);
                    },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAr = widget.isArabic;
    final bool lockedByHq = !_loading && _hqLevel < 5;
    final bool dailyFull = !_loading && _dailyUsed >= _dailyMax;

    return AaaPopupFrame(
      title: isAr ? 'قافلة إمداد الموارد' : 'Resource Supply Convoy',
      maxWidth: 460,
      child: _loading
          ? const Padding(
              padding: EdgeInsets.all(28),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.goldBright),
              ),
            )
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (_error != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.statusDanger.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.statusDanger),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),

                  // Target & Quota Summary
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131D2E),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.goldPrimary.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            const Icon(
                              LucideIcons.truck,
                              size: 16,
                              color: AppColors.goldBright,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                isAr
                                    ? 'إلى: $_receiverName ${widget.targetCoord.formatted}'
                                    : 'To: $_receiverName ${widget.targetCoord.formatted}',
                                style: const TextStyle(
                                  color: AppColors.goldBright,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: <Widget>[
                            Text(
                              isAr
                                  ? '⏱ المسير: ${_formatDuration(_travelSeconds)}'
                                  : '⏱ Travel: ${_formatDuration(_travelSeconds)}',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                            Text(
                              isAr
                                  ? '📦 القوافل اليومية: $_dailyUsed/$_dailyMax'
                                  : '📦 Daily: $_dailyUsed/$_dailyMax',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                            Text(
                              isAr
                                  ? '💰 الضريبة: $_taxPercent%'
                                  : '💰 Tax: $_taxPercent%',
                              style: const TextStyle(
                                color: Color(0xFFFFB703),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(5),
                          child: LinearProgressIndicator(
                            value: _maxCargo <= 0
                                ? 0
                                : (_totalSelected / _maxCargo).clamp(0.0, 1.0),
                            minHeight: 6,
                            backgroundColor: const Color(0xFF212E44),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.goldBright,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isAr
                              ? 'الحمولة: ${NumberFormatter.compact(_totalSelected)} / ${NumberFormatter.compact(_maxCargo)} (شركة أم Lv.$_hqLevel)'
                              : 'Cargo: ${NumberFormatter.compact(_totalSelected)} / ${NumberFormatter.compact(_maxCargo)} (HQ Lv.$_hqLevel)',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),
                  if (lockedByHq)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        isAr
                            ? '🔒 يجب تطوير الشركة الأم إلى المستوى 5 على الأقل لإرسال قوافل موارد للحلفاء.'
                            : '🔒 Parent HQ Lv.5 required to send resource convoys.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.statusDanger,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    )
                  else ...<Widget>[
                    _buildResourceSlider(
                      label: isAr ? 'كاش' : 'Cash',
                      icon: LucideIcons.coins,
                      color: AppColors.goldBright,
                      available: _availCash,
                      current: _sendCash,
                      onChanged: (int v) => setState(() => _sendCash = v),
                    ),
                    _buildResourceSlider(
                      label: isAr ? 'غذاء' : 'Food',
                      icon: LucideIcons.wheat,
                      color: const Color(0xFF52D17C),
                      available: _availFood,
                      current: _sendFood,
                      onChanged: (int v) => setState(() => _sendFood = v),
                    ),
                    _buildResourceSlider(
                      label: isAr ? 'حديد' : 'Iron',
                      icon: LucideIcons.anvil,
                      color: const Color(0xFF60A5FA),
                      available: _availIron,
                      current: _sendIron,
                      onChanged: (int v) => setState(() => _sendIron = v),
                    ),
                    _buildResourceSlider(
                      label: isAr ? 'بترول' : 'Oil',
                      icon: LucideIcons.droplet,
                      color: const Color(0xFFC084FC),
                      available: _availOil,
                      current: _sendOil,
                      onChanged: (int v) => setState(() => _sendOil = v),
                    ),
                    const SizedBox(height: 6),
                    ElevatedButton.icon(
                      key: const Key('confirm_ally_supply_button'),
                      onPressed: (_totalSelected <= 0 ||
                              _submitting ||
                              dailyFull)
                          ? null
                          : _dispatch,
                      icon: const Icon(LucideIcons.send, size: 16),
                      label: Text(
                        _submitting
                            ? (isAr ? 'جارٍ الإرسال...' : 'Dispatching...')
                            : (isAr
                                ? 'إرسال القافلة (${NumberFormatter.compact(_totalSelected)})'
                                : 'Send Convoy (${NumberFormatter.compact(_totalSelected)})'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.goldPrimary,
                        foregroundColor: const Color(0xFF120E06),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
