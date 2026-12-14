import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Popup quantity selector for using multiple Hero XP Books in one action.
class HeroBulkXpDialog extends StatefulWidget {
  const HeroBulkXpDialog({
    required this.heroName,
    required this.bookItemKey,
    required this.ownedQuantity,
    required this.isArabic,
    super.key,
  });

  final String heroName;
  final String bookItemKey;
  final int ownedQuantity;
  final bool isArabic;

  static Future<int?> show(
    BuildContext context, {
    required String heroName,
    required String bookItemKey,
    required int ownedQuantity,
    required bool isArabic,
  }) {
    if (ownedQuantity <= 0) {
      return Future<int?>.value(null);
    }
    return showDialog<int>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (BuildContext _) => HeroBulkXpDialog(
        heroName: heroName,
        bookItemKey: bookItemKey,
        ownedQuantity: ownedQuantity,
        isArabic: isArabic,
      ),
    );
  }

  @override
  State<HeroBulkXpDialog> createState() => _HeroBulkXpDialogState();
}

class _HeroBulkXpDialogState extends State<HeroBulkXpDialog> {
  late int _quantity;
  late final int _maxQty;
  late final int _xpPerBook;

  @override
  void initState() {
    super.initState();
    _maxQty = widget.ownedQuantity.clamp(1, 999);
    _quantity = 1;
    _xpPerBook = widget.bookItemKey == 'hero_xp_book_large' ? 2500 : 500;
  }

  void _setQty(int next) {
    setState(() {
      _quantity = next.clamp(1, _maxQty);
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = widget.isArabic;
    final bool isLarge = widget.bookItemKey == 'hero_xp_book_large';
    final String bookTitle = isLarge
        ? (isArabic ? 'كتاب خبرة كبير (+2,500)' : 'Large XP Book (+2,500)')
        : (isArabic ? 'كتاب خبرة صغير (+500)' : 'Small XP Book (+500)');
    final int totalXp = _quantity * _xpPerBook;
    final String? assetPath = GameAssets.bagItemAsset(widget.bookItemKey);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        key: const Key('hero_bulk_xp_dialog'),
        constraints: const BoxConstraints(maxWidth: 380),
        padding: const EdgeInsetsDirectional.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0xFF1D2230),
              Color(0xFF10141D),
            ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.goldBright.withValues(alpha: 0.72),
            width: 1.4,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                if (assetPath != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset(
                      assetPath,
                      width: 40,
                      height: 40,
                      fit: BoxFit.cover,
                      errorBuilder: (BuildContext _, Object _, StackTrace? _) =>
                          const Icon(
                        LucideIcons.bookOpen,
                        color: AppColors.goldBright,
                        size: 28,
                      ),
                    ),
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        bookTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      Text(
                        isArabic
                            ? 'البطل: ${widget.heroName} — المتاح: $_maxQty'
                            : 'Hero: ${widget.heroName} — Owned: $_maxQty',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(
                    LucideIcons.x,
                    color: AppColors.textSecondary,
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Total XP preview banner
            Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      isArabic ? 'إجمالي الخبرة المكتسبة' : 'Total XP Gain',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '+${NumberFormatter.full(totalXp)} XP',
                    style: AppTypography.tabular(
                      Theme.of(context).textTheme.titleSmall!.copyWith(
                            color: const Color(0xFF38BDF8),
                            fontWeight: FontWeight.w900,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Slider
            if (_maxQty > 1)
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: AppColors.goldBright,
                  inactiveTrackColor: Colors.white12,
                  thumbColor: AppColors.goldBright,
                  overlayColor: AppColors.goldBright.withValues(alpha: 0.2),
                ),
                child: Slider(
                  key: const Key('hero_bulk_xp_slider'),
                  value: _quantity.toDouble(),
                  min: 1,
                  max: _maxQty.toDouble(),
                  divisions: _maxQty > 1 ? _maxQty - 1 : null,
                  onChanged: (double v) => _setQty(v.round()),
                ),
              ),

            // Quick step buttons: -10, -1, [qty], +1, +10, MAX
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                _stepBtn('-10', () => _setQty(_quantity - 10)),
                _stepBtn('-1', () => _setQty(_quantity - 1)),
                Container(
                  constraints: const BoxConstraints(minWidth: 54),
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF121722),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.goldBright.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Text(
                    '$_quantity',
                    textAlign: TextAlign.center,
                    style: AppTypography.tabular(
                      Theme.of(context).textTheme.titleSmall!.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w900,
                          ),
                    ),
                  ),
                ),
                _stepBtn('+1', () => _setQty(_quantity + 1)),
                _stepBtn('+10', () => _setQty(_quantity + 10)),
                _stepBtn(
                  isArabic ? 'الكل' : 'MAX',
                  () => _setQty(_maxQty),
                  highlight: true,
                ),
              ],
            ),
            const SizedBox(height: 16),

            ElevatedButton(
              key: const Key('hero_bulk_xp_confirm_btn'),
              onPressed: () => Navigator.of(context).pop(_quantity),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1F7A4C),
                foregroundColor: Colors.white,
                padding: const EdgeInsetsDirectional.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                isArabic
                    ? 'استخدام $_quantity كتاب'
                    : 'Use $_quantity Book${_quantity > 1 ? 's' : ''}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepBtn(String label, VoidCallback onTap, {bool highlight = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 8,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: highlight
              ? AppColors.goldBright.withValues(alpha: 0.22)
              : const Color(0xFF212838),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: highlight ? AppColors.goldBright : Colors.white24,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: highlight ? AppColors.goldBright : AppColors.textPrimary,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
