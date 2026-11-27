import 'package:flutter/material.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/space/application/space_controller.dart';
import 'package:kom/features/space/domain/space_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SpaceExchangeTab extends StatelessWidget {
  const SpaceExchangeTab({
    required this.state,
    required this.controller,
    required this.serverNowUtc,
    super.key,
  });

  final SpaceState state;
  final SpaceController controller;
  final DateTime serverNowUtc;

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final PlayerSpaceStation station =
        state.station ?? PlayerSpaceStation.empty(state.userId);
    final DateTime cairoDate = SpaceCalculator.cairoTodayDate(serverNowUtc);
    final List<SpaceExchangeQuote> quotes = state.exchangeQuotes.isNotEmpty
        ? state.exchangeQuotes
        : SpaceCalculator.buildExchangeQuotes(
            cairoDate: cairoDate,
            activeManagerKey: station.activeManagerKey,
          );
    final int usedKg = SpaceCalculator.usedWarehouseKg(state.inventory);
    final int capKg = SpaceCalculator.warehouseCapacityKg(station.warehouseLevel);
    final SpaceManagerConfig? mgr =
        SpaceCatalog.managerByKey(station.activeManagerKey);
    final int sellBonusPct = mgr?.sellBonusPct ?? 0;

    return ListView(
      padding: const EdgeInsetsDirectional.all(AppSpacing.md),
      children: <Widget>[
        KomPanelCard(
          elevated: true,
          borderColor: AppColors.goldPrimary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                isArabic
                    ? 'البورصة الكونية اليومية (-25% إلى +35%)'
                    : '24h Cosmic Metal Exchange (-25% to +35%)',
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                isArabic
                    ? 'تتحدث الأسعار يومياً الساعة 00:00 بتوقيت القاهرة | سعة المستودع: ${NumberFormatter.full(usedKg)} / ${NumberFormatter.full(capKg)} كجم'
                    : 'Resets daily at 00:00 Cairo | Warehouse: ${NumberFormatter.full(usedKg)} / ${NumberFormatter.full(capKg)} kg',
                style: AppTypography.tabular(
                  textTheme.bodySmall!.copyWith(color: AppColors.textSecondary),
                ),
              ),
              if (sellBonusPct > 0) ...<Widget>[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  isArabic
                      ? 'مكافأة القائد النشط على المبيعات: +$sellBonusPct%'
                      : 'Active Commander Sell Bonus: +$sellBonusPct%',
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.statusSuccess,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        KomPanelCard(
          borderColor: AppColors.neonTechAccent,
          child: Row(
            children: <Widget>[
              const Icon(
                LucideIcons.atom,
                color: AppColors.neonTechAccent,
                size: 22,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isArabic
                          ? 'المادة المظلمة (المشتري وأوروبا)'
                          : 'Dark Matter (Jupiter & Europa)',
                      style: textTheme.titleSmall,
                    ),
                    Text(
                      isArabic
                          ? 'تُضاف مباشرة لرصيد الإمبراطورية لتطوير معدات القادة'
                          : 'Credited directly to Empire balance for Strategic Gear',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                NumberFormatter.full(state.profile?.darkMatter ?? 0),
                key: const Key('space_dark_matter_balance'),
                style: AppTypography.tabular(
                  textTheme.titleMedium!.copyWith(
                    color: AppColors.neonTechAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        for (final SpaceExchangeQuote q in quotes) ...<Widget>[
          _buildQuoteCard(
            context,
            quote: q,
            stock: state.inventory[q.resourceKey] ?? 0,
            isArabic: isArabic,
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
      ],
    );
  }

  Widget _buildQuoteCard(
    BuildContext context, {
    required SpaceExchangeQuote quote,
    required int stock,
    required bool isArabic,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isUp = quote.swingPct >= 0;
    final Color swingColor =
        isUp ? AppColors.statusSuccess : AppColors.statusDanger;
    final String swingLabel =
        '${quote.swingPct >= 0 ? '+' : ''}${quote.swingPct}%';
    final int sellHalf = stock > 1 ? (stock ~/ 2) : stock;

    return KomPanelCard(
      key: Key('exchange_card_${quote.resourceKey}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  quote.localizedName(isArabic: isArabic),
                  style: textTheme.titleSmall,
                ),
              ),
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: swingColor.withValues(alpha: 0.16),
                  borderRadius: AppRadii.chipRadius,
                ),
                child: Text(
                  swingLabel,
                  style: AppTypography.tabular(
                    textTheme.labelMedium!.copyWith(
                      color: swingColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            isArabic
                ? 'السعر اليومي: ${NumberFormatter.full(quote.effectivePriceCash)} / كجم | المخزون: ${NumberFormatter.full(stock)} كجم'
                : 'Daily Price: ${NumberFormatter.full(quote.effectivePriceCash)} / kg | Stock: ${NumberFormatter.full(stock)} kg',
            style: AppTypography.tabular(
              textTheme.bodySmall!.copyWith(color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: <Widget>[
              Expanded(
                child: KomSecondaryButton(
                  key: Key('sell_ore_half_${quote.resourceKey}'),
                  label: isArabic ? 'بيع 50%' : 'Sell 50%',
                  onPressed: state.isSubmitting || stock <= 0
                      ? null
                      : () => controller.sellResource(
                            resourceKey: quote.resourceKey,
                            quantity: sellHalf,
                          ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: KomPrimaryButton(
                  key: Key('sell_ore_all_${quote.resourceKey}'),
                  label: isArabic ? 'بيع الكل' : 'Sell All',
                  icon: LucideIcons.coins,
                  onPressed: state.isSubmitting || stock <= 0
                      ? null
                      : () => controller.sellResource(
                            resourceKey: quote.resourceKey,
                            quantity: stock,
                          ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
