import 'package:flutter/material.dart';
import 'package:kom/core/economy/resource_bundle.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';

class ResourceCostStrip extends StatelessWidget {
  const ResourceCostStrip({
    required this.cost,
    required this.balance,
    required this.isArabic,
    this.compact = false,
    super.key,
  });

  final ResourceBundle cost;
  final ResourceBundle balance;
  final bool isArabic;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final List<({GameResourceType type, int amount})> items = cost.nonZeroEntries;
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: items.map((({GameResourceType type, int amount}) entry) {
        final int have = balance.amountOf(entry.type);
        final bool affordable = have >= entry.amount;
        final Color fg =
            affordable ? entry.type.accentColor : AppColors.statusDanger;
        final String formatted = compact
            ? NumberFormatter.compact(entry.amount)
            : NumberFormatter.full(entry.amount);
        return Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 8,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: (affordable ? entry.type.accentColor : AppColors.statusDanger)
                .withValues(alpha: 0.12),
            borderRadius: AppRadii.chipRadius,
            border: Border.all(
              color: fg.withValues(alpha: affordable ? 0.55 : 0.9),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(entry.type.icon, size: 13, color: fg),
              const SizedBox(width: 4),
              Text(
                '${entry.type.label(isArabic: isArabic)}: $formatted',
                style: AppTypography.tabular(
                  textTheme.labelSmall!.copyWith(
                    color: affordable
                        ? AppColors.textPrimary
                        : AppColors.statusDanger,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
