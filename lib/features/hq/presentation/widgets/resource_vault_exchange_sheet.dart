import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/time_sync/server_time_service.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:kom/features/hq/domain/hq_models.dart';
import 'package:kom/features/hq/domain/operating_economy.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ResourceVaultExchangeSheet extends ConsumerStatefulWidget {
  const ResourceVaultExchangeSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.hudPanelElevated,
      builder: (BuildContext _) => const ResourceVaultExchangeSheet(),
    );
  }

  @override
  ConsumerState<ResourceVaultExchangeSheet> createState() =>
      _ResourceVaultExchangeSheetState();
}

class _ResourceVaultExchangeSheetState
    extends ConsumerState<ResourceVaultExchangeSheet> {
  GameResourceType _selectedResource = GameResourceType.food;
  bool _isBuy = true;
  final TextEditingController _amountController =
      TextEditingController(text: '1000');

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  int get _parsedAmount =>
      (int.tryParse(_amountController.text.trim()) ?? 0).clamp(0, 50000000);

  @override
  Widget build(BuildContext context) {
    final HqState hqState = ref.watch(hqControllerProvider);
    ref.watch(serverTimeProvider);
    final DateTime nowUtc = ref.read(serverTimeProvider.notifier).nowUtc;
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;

    final PlayerProfile? profile = hqState.profile;
    final ResourceBundle balances =
        profile?.resources ?? ResourceBundle.zero;
    final CityOperatingTotals cityTotals = hqState.cityOperatingTotalsAt(nowUtc);
    final ResourceBundle rates = cityTotals.hourlyRates;
    final ResourceBundle safeCaps =
        ResourceEconomyCatalog.safeCapsForStorageLevel(hqState.storageLevel);

    final int amount = _parsedAmount;
    final int quoteCash = _isBuy
        ? _selectedResource.buyCashCost(amount)
        : _selectedResource.sellCashProceeds(amount);
    final bool canAffordQuote = amount > 0 &&
        (_isBuy
            ? balances.cash >= quoteCash
            : balances.amountOf(_selectedResource) >= amount);
    final bool canSubmit = canAffordQuote && !hqState.isAnyMutationBusy;

    return SafeArea(
      key: const Key('resource_vault_sheet'),
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: const BoxDecoration(
                    color: AppColors.borderGoldDark,
                    borderRadius: AppRadii.pillRadius,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: <Widget>[
                  const Icon(
                    LucideIcons.vault,
                    color: AppColors.goldBright,
                    size: 22,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isArabic
                          ? 'خزانة الموارد وسوق التبديل'
                          : 'Resource Vault & Instant Exchange',
                      style: textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              // 1. All 4 Resources Overview + Storage Safe Protection
              ...GameResourceType.values.map((GameResourceType type) {
                final int have = balances.amountOf(type);
                final int rate = rates.amountOf(type);
                final int cap = safeCaps.amountOf(type);
                final int exposed = have > cap ? have - cap : 0;
                final double fillRatio =
                    cap > 0 ? (have / cap).clamp(0.0, 1.0) : 0.0;

                return Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: 8),
                  child: KomPanelCard(
                    startAccentColor: type.accentColor,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Icon(type.icon, size: 17, color: type.accentColor),
                            const SizedBox(width: 6),
                            Text(
                              type.label(isArabic: isArabic),
                              style: textTheme.titleSmall?.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              NumberFormatter.full(have),
                              style: AppTypography.tabular(
                                textTheme.titleMedium!.copyWith(
                                  color: type.accentColor,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: fillRatio,
                          minHeight: 5,
                          backgroundColor: AppColors.bgNightSky,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            exposed > 0
                                ? AppColors.statusWarning
                                : AppColors.statusSuccess,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            Text(
                              isArabic
                                  ? 'إنتاج: +${NumberFormatter.compact(rate)}/س'
                                  : 'Rate: +${NumberFormatter.compact(rate)}/hr',
                              style: AppTypography.tabular(
                                textTheme.labelSmall!.copyWith(
                                  color: AppColors.statusSuccess,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              isArabic
                                  ? 'حماية المخزن: ${NumberFormatter.compact(cap)}${exposed > 0 ? ' · مكشوف ${NumberFormatter.compact(exposed)}' : ' · محمي بالكامل'}'
                                  : 'Safe Cap: ${NumberFormatter.compact(cap)}${exposed > 0 ? ' · Exposed ${NumberFormatter.compact(exposed)}' : ' · Protected'}',
                              style: AppTypography.tabular(
                                textTheme.labelSmall!.copyWith(
                                  color: exposed > 0
                                      ? AppColors.statusWarning
                                      : AppColors.neonTechAccent,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: AppSpacing.xs),
              // 2. Instant Exchange (15% market fee)
              KomPanelCard(
                elevated: true,
                borderColor: AppColors.goldPrimary,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      isArabic
                          ? 'سوق التبديل الفوري (رسوم 15%)'
                          : 'Instant Resource Exchange (15% Spread)',
                      style: textTheme.titleMedium?.copyWith(
                        color: AppColors.goldBright,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: ChoiceChip(
                            key: const Key('exchange_mode_buy'),
                            selected: _isBuy,
                            label: Text(
                              isArabic ? 'شراء بالكاش' : 'Buy with Cash',
                            ),
                            onSelected: (_) => setState(() => _isBuy = true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ChoiceChip(
                            key: const Key('exchange_mode_sell'),
                            selected: !_isBuy,
                            label: Text(
                              isArabic ? 'بيع مقابل كاش' : 'Sell for Cash',
                            ),
                            onSelected: (_) => setState(() => _isBuy = false),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: const <GameResourceType>[
                        GameResourceType.food,
                        GameResourceType.iron,
                        GameResourceType.oil,
                      ].map((GameResourceType t) {
                        final bool selected = _selectedResource == t;
                        return ChoiceChip(
                          key: Key('exchange_resource_${t.key}'),
                          selected: selected,
                          avatar: Icon(t.icon, size: 15, color: t.accentColor),
                          label: Text(
                            '${t.label(isArabic: isArabic)} (${t.baseCashValue}x)',
                          ),
                          onSelected: (_) =>
                              setState(() => _selectedResource = t),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            key: const Key('exchange_amount_input'),
                            controller: _amountController,
                            keyboardType: TextInputType.number,
                            inputFormatters: <TextInputFormatter>[
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: isArabic ? 'الكمية' : 'Amount',
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        for (final int preset in const <int>[1000, 5000, 25000])
                          Padding(
                            padding: const EdgeInsetsDirectional.only(start: 4),
                            child: OutlinedButton(
                              onPressed: () {
                                _amountController.text = preset.toString();
                                setState(() {});
                              },
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: 8,
                                ),
                              ),
                              child: Text(NumberFormatter.compact(preset)),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      _isBuy
                          ? (isArabic
                              ? 'التكلفة الإجمالية: ${NumberFormatter.full(quoteCash)} كاش'
                              : 'Total Cash Cost: ${NumberFormatter.full(quoteCash)} Cash')
                          : (isArabic
                              ? 'ستحصل على: ${NumberFormatter.full(quoteCash)} كاش'
                              : 'You Receive: ${NumberFormatter.full(quoteCash)} Cash'),
                      style: AppTypography.tabular(
                        textTheme.titleSmall!.copyWith(
                          color: canAffordQuote
                              ? AppColors.goldBright
                              : AppColors.statusDanger,
                        ),
                      ),
                    ),
                    if (hqState.errorMessage != null) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        hqState.errorMessage!,
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.statusDanger,
                        ),
                      ),
                    ],
                    if (hqState.feedbackMessage != null) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        hqState.feedbackMessage!,
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.statusSuccess,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    KomPrimaryButton(
                      key: const Key('exchange_submit_button'),
                      label: hqState.isOperatingActionBusy
                          ? (isArabic ? 'جارٍ التنفيذ...' : 'Processing...')
                          : (_isBuy
                              ? (isArabic ? 'شراء فوري' : 'Instant Buy')
                              : (isArabic ? 'بيع فوري' : 'Instant Sell')),
                      icon: LucideIcons.arrowLeftRight,
                      onPressed: canSubmit
                          ? () => unawaited(
                                ref
                                    .read(hqControllerProvider.notifier)
                                    .exchangeResource(
                                      direction: _isBuy ? 'buy' : 'sell',
                                      resourceType: _selectedResource,
                                      amount: amount,
                                    ),
                              )
                          : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
