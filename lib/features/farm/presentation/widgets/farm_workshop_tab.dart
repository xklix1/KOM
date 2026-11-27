import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/farm/application/farm_controller.dart';
import 'package:kom/features/farm/domain/farm_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class FarmWorkshopTab extends ConsumerWidget {
  const FarmWorkshopTab({
    required this.state,
    required this.isArabic,
    super.key,
  });

  final FarmState state;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool busy = state.isSubmitting;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        KomPanelCard(
          padding: AppSpacing.compactPadding,
          borderColor: AppColors.neonTechAccent,
          startAccentColor: AppColors.neonTechAccent,
          child: Text(
            isArabic
                ? 'معمل الإنتاج الفوري: يحوّل المحاصيل الخام لحظياً دون وقت انتظار بربحية مضافة (+17% إلى +18.3%)، ويضغط 3 إلى 5 وحدات خام في وحدة مصنّعة واحدة لتوفير مساحة الصومعة.'
                : 'Agro-Processing Workshop: Instant zero-wait conversion (+17% to +18.3% value added), compressing 3-5 raw units into 1 processed unit to save Silo capacity.',
            style: textTheme.bodySmall?.copyWith(color: AppColors.textPrimary),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        for (final FarmRecipeConfig recipe in state.recipes) ...<Widget>[
          _RecipeCard(
            recipe: recipe,
            rawOwned: state.inventory[recipe.inputItemKey] ?? 0,
            processedOwned: state.inventory[recipe.recipeKey] ?? 0,
            crops: state.crops,
            busy: busy,
            isArabic: isArabic,
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
      ],
    );
  }
}

class _RecipeCard extends ConsumerWidget {
  const _RecipeCard({
    required this.recipe,
    required this.rawOwned,
    required this.processedOwned,
    required this.crops,
    required this.busy,
    required this.isArabic,
  });

  final FarmRecipeConfig recipe;
  final int rawOwned;
  final int processedOwned;
  final List<FarmCropConfig> crops;
  final bool busy;
  final bool isArabic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int maxBatches = rawOwned ~/ recipe.inputQty;
    final double valueAddedPct = FarmCalculator.recipeValueAddedPct(
      recipe: recipe,
      crops: crops,
    );
    final String rawName = FarmCalculator.itemDisplayName(
      recipe.inputItemKey,
      isArabic: isArabic,
      crops: crops,
    );

    return KomPanelCard(
      padding: AppSpacing.compactPadding,
      borderColor: maxBatches > 0
          ? AppColors.goldPrimary
          : AppColors.borderGoldDark.withValues(alpha: 0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                LucideIcons.factory,
                size: 18,
                color: AppColors.goldBright,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  recipe.localizedName(isArabic: isArabic),
                  style: textTheme.titleSmall,
                ),
              ),
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: AppColors.statusSuccess.withValues(alpha: 0.16),
                  borderRadius: AppRadii.chipRadius,
                  border: Border.all(
                    color: AppColors.statusSuccess.withValues(alpha: 0.65),
                  ),
                ),
                child: Text(
                  '+${valueAddedPct.toStringAsFixed(1)}%',
                  style: AppTypography.tabular(
                    textTheme.labelSmall!.copyWith(
                      color: AppColors.statusSuccess,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isArabic
                ? '${recipe.inputQty} x $rawName -> ${recipe.outputQty} منتج (${NumberFormatter.full(recipe.unitSellCash)} كاش)'
                : '${recipe.inputQty} x $rawName -> ${recipe.outputQty} output (${NumberFormatter.full(recipe.unitSellCash)} Cash)',
            style: AppTypography.tabular(
              textTheme.labelMedium!.copyWith(color: AppColors.neonTechAccent),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            isArabic
                ? 'في الصومعة: خام $rawOwned | مصنّع $processedOwned | دفعات جاهزة: $maxBatches'
                : 'In Silo: Raw $rawOwned | Processed $processedOwned | Ready batches: $maxBatches',
            style: AppTypography.tabular(
              textTheme.labelSmall!.copyWith(color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: <Widget>[
              Expanded(
                child: KomSecondaryButton(
                  key: Key('recipe_convert_1_${recipe.recipeKey}'),
                  label: isArabic ? 'تحويل x1' : 'Craft x1',
                  onPressed: !busy && maxBatches >= 1
                      ? () => unawaited(
                            ref
                                .read(farmControllerProvider.notifier)
                                .processRecipe(recipe.recipeKey, batches: 1),
                          )
                      : null,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: KomPrimaryButton(
                  key: Key('recipe_convert_all_${recipe.recipeKey}'),
                  label: isArabic
                      ? 'تحويل الكل ($maxBatches)'
                      : 'Craft All ($maxBatches)',
                  onPressed: !busy && maxBatches >= 1
                      ? () => unawaited(
                            ref
                                .read(farmControllerProvider.notifier)
                                .processRecipe(
                                  recipe.recipeKey,
                                  batches: maxBatches,
                                ),
                          )
                      : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
