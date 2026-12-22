import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/utils/number_formatter.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/gear/application/gear_controller.dart';
import 'package:kom/features/gear/application/player_name_controller.dart';
import 'package:kom/features/gear/domain/player_name_models.dart';
import 'package:kom/features/hq/application/hq_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class PlayerNameDialog extends ConsumerStatefulWidget {
  const PlayerNameDialog({
    required this.profile,
    this.isMandatoryOnboarding = false,
    super.key,
  });

  final PlayerProfile profile;
  final bool isMandatoryOnboarding;

  static Future<PlayerNameUpdateResult?> show(
    BuildContext context, {
    required PlayerProfile profile,
    bool isMandatoryOnboarding = false,
  }) {
    return showDialog<PlayerNameUpdateResult>(
      context: context,
      barrierDismissible: !isMandatoryOnboarding,
      builder: (BuildContext _) => PlayerNameDialog(
        profile: profile,
        isMandatoryOnboarding: isMandatoryOnboarding,
      ),
    );
  }

  @override
  ConsumerState<PlayerNameDialog> createState() => _PlayerNameDialogState();
}

class _PlayerNameDialogState extends ConsumerState<PlayerNameDialog> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    if (!widget.isMandatoryOnboarding &&
        !PlayerNameValidator.isDefaultOrEmptyName(widget.profile.displayName)) {
      _controller.text = widget.profile.displayName;
    }
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted) {
        ref.read(playerNameControllerProvider.notifier).clearMessages();
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onNameChanged(String raw, bool isArabic) {
    setState(() {});
    _debounce?.cancel();
    ref.read(playerNameControllerProvider.notifier).clearMessages();

    final String clean = PlayerNameValidator.normalizeWhitespace(raw);
    if (PlayerNameValidator.validate(clean, isArabic: isArabic) != null) {
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) {
        return;
      }
      unawaited(
        ref
            .read(playerNameControllerProvider.notifier)
            .checkAvailability(clean),
      );
    });
  }

  void _suggestRandomName(bool isArabic) {
    _debounce?.cancel();
    ref.read(playerNameControllerProvider.notifier).clearMessages();
    final String suggestion = PlayerNameValidator.suggestRandomName(
      isArabic: isArabic,
    );
    _controller.value = TextEditingValue(
      text: suggestion,
      selection: TextSelection.collapsed(offset: suggestion.length),
    );
    setState(() {});
    unawaited(
      ref
          .read(playerNameControllerProvider.notifier)
          .checkAvailability(suggestion),
    );
  }

  Future<void> _submit(bool isArabic) async {
    _debounce?.cancel();
    final PlayerNameUpdateResult? result = await ref
        .read(playerNameControllerProvider.notifier)
        .submitPlayerName(
          newName: _controller.text,
          isArabic: isArabic,
        );
    if (result != null && mounted) {
      Navigator.of(context).pop(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;
    final PlayerNameState nameState = ref.watch(playerNameControllerProvider);
    final PlayerProfile liveProfile = ref.watch(gearControllerProvider).profile ??
        ref.watch(hqControllerProvider).profile ??
        widget.profile;

    final int costBullion = liveProfile.nextNameChangeBullionCost;
    final bool isFree = costBullion == 0;
    final bool hasEnoughBullion = isFree || liveProfile.bullion >= costBullion;

    final String rawInput = _controller.text;
    final String cleanInput = PlayerNameValidator.normalizeWhitespace(rawInput);
    final String? localError = rawInput.trim().isEmpty
        ? null
        : PlayerNameValidator.validate(cleanInput, isArabic: isArabic);

    final bool sameAsCurrent = !liveProfile.needsInitialNameSelection &&
        PlayerNameValidator.normalizedKey(cleanInput) ==
            PlayerNameValidator.normalizedKey(liveProfile.displayName);

    final NameAvailabilityResult? avail = nameState.availability;
    final bool availMatchesInput = avail != null &&
        PlayerNameValidator.normalizedKey(avail.cleanName) ==
            PlayerNameValidator.normalizedKey(cleanInput);

    final bool canSubmit = !nameState.isSubmitting &&
        cleanInput.isNotEmpty &&
        localError == null &&
        !sameAsCurrent &&
        hasEnoughBullion &&
        (!availMatchesInput || avail.available);

    return PopScope(
      canPop: !widget.isMandatoryOnboarding,
      child: Dialog(
        key: const Key('player_name_dialog'),
        backgroundColor: AppColors.hudPanelElevated,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.cardRadius,
          side: BorderSide(color: AppColors.goldPrimary, width: 1.4),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: AppSpacing.pagePadding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsetsDirectional.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.goldPrimary.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.goldBright.withValues(alpha: 0.6),
                        ),
                      ),
                      child: const Icon(
                        LucideIcons.crown,
                        color: AppColors.goldBright,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        widget.isMandatoryOnboarding
                            ? (isArabic
                                ? 'اختر اسم القائد والإمبراطورية'
                                : 'Choose Your Commander Name')
                            : (isArabic
                                ? 'تغيير اسم اللاعب'
                                : 'Change Player Name'),
                        style: textTheme.titleMedium?.copyWith(
                          color: AppColors.goldBright,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (!widget.isMandatoryOnboarding)
                      IconButton(
                        onPressed: nameState.isSubmitting
                            ? null
                            : () => Navigator.of(context).pop(),
                        icon: const Icon(LucideIcons.x),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  widget.isMandatoryOnboarding
                      ? (isArabic
                          ? 'مرحباً بك في إمبراطورية العرب! اختر اسماً فريداً يظهر به اسمك في المدينة والخريطة والشات والتحالف.'
                          : 'Welcome to Arab Empire! Pick a unique name shown across the city, world map, chat, and alliances.')
                      : (isArabic
                          ? 'سيتم تحديث اسمك الموحد فوراً في المدينة والبروفايل والخريطة والتحالف.'
                          : 'Your unified name will update immediately across City HUD, Profile, World Map, and Alliances.'),
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (!widget.isMandatoryOnboarding) ...<Widget>[
                  Text(
                    isArabic
                        ? 'الاسم الحالي: ${liveProfile.displayName}'
                        : 'Current Name: ${liveProfile.displayName}',
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        key: const Key('player_name_input_field'),
                        controller: _controller,
                        maxLength: PlayerNameValidator.maxLength,
                        textInputAction: TextInputAction.done,
                        onChanged: (String v) => _onNameChanged(v, isArabic),
                        onSubmitted: (_) {
                          if (canSubmit) {
                            unawaited(_submit(isArabic));
                          }
                        },
                        decoration: InputDecoration(
                          labelText: isArabic
                              ? 'اسم اللاعب / القائد'
                              : 'Player / Commander Name',
                          hintText: isArabic ? 'السلطان سيف' : 'ApexTitan',
                          prefixIcon: const Icon(LucideIcons.userRound),
                          counterText:
                              '${cleanInput.length}/${PlayerNameValidator.maxLength}',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Tooltip(
                      message: isArabic ? 'اقتراح اسم عشوائي' : 'Suggest Name',
                      child: InkWell(
                        key: const Key('player_name_random_button'),
                        onTap: nameState.isSubmitting
                            ? null
                            : () => _suggestRandomName(isArabic),
                        borderRadius: AppRadii.cardRadius,
                        child: Container(
                          height: 52,
                          width: 48,
                          alignment: AlignmentDirectional.center,
                          decoration: BoxDecoration(
                            color: AppColors.bgCityGround,
                            borderRadius: AppRadii.cardRadius,
                            border: Border.all(
                              color: AppColors.borderGoldDark,
                            ),
                          ),
                          child: const Icon(
                            LucideIcons.dices,
                            color: AppColors.goldBright,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                if (localError != null)
                  _StatusLine(
                    icon: LucideIcons.circleAlert,
                    text: localError,
                    color: AppColors.statusDanger,
                  )
                else if (sameAsCurrent && cleanInput.isNotEmpty)
                  _StatusLine(
                    icon: LucideIcons.info,
                    text: isArabic
                        ? 'الاسم مطابق لاسمك الحالي.'
                        : 'Matches your current name.',
                    color: AppColors.textSecondary,
                  )
                else if (nameState.isChecking)
                  _StatusLine(
                    icon: LucideIcons.loader,
                    text: isArabic
                        ? 'جارٍ التحقق من توفر الاسم...'
                        : 'Checking name availability...',
                    color: AppColors.neonTechAccent,
                  )
                else if (availMatchesInput)
                  _StatusLine(
                    icon: avail.available
                        ? LucideIcons.circleCheck
                        : LucideIcons.circleX,
                    text: avail.message,
                    color: avail.available
                        ? AppColors.statusSuccess
                        : AppColors.statusDanger,
                  ),
                if (nameState.errorMessage != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  KomPanelCard(
                    padding: AppSpacing.compactPadding,
                    borderColor: AppColors.statusDanger,
                    startAccentColor: AppColors.statusDanger,
                    child: Text(
                      nameState.errorMessage!,
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.statusDanger,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                KomPanelCard(
                  padding: AppSpacing.compactPadding,
                  borderColor: isFree
                      ? AppColors.statusSuccess
                      : (hasEnoughBullion
                          ? AppColors.goldPrimary
                          : AppColors.statusDanger),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        isFree ? LucideIcons.sparkles : LucideIcons.coins,
                        size: 18,
                        color: isFree
                            ? AppColors.statusSuccess
                            : (hasEnoughBullion
                                ? AppColors.goldBright
                                : AppColors.statusDanger),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          isFree
                              ? (isArabic
                                  ? 'التكلفة: مجاني (الاختيار الأول)'
                                  : 'Cost: FREE (First Choice)')
                              : (isArabic
                                  ? 'التكلفة: $costBullion سبيكة ذهبية | رصيدك: ${NumberFormatter.full(liveProfile.bullion)}'
                                  : 'Cost: $costBullion Bullion | Balance: ${NumberFormatter.full(liveProfile.bullion)}'),
                          style: AppTypography.tabular(
                            textTheme.labelMedium!.copyWith(
                              color: isFree
                                  ? AppColors.statusSuccess
                                  : (hasEnoughBullion
                                      ? AppColors.goldBright
                                      : AppColors.statusDanger),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                KomPrimaryButton(
                  key: const Key('player_name_confirm_button'),
                  label: nameState.isSubmitting
                      ? (isArabic ? 'جارٍ الاعتماد...' : 'Saving...')
                      : isFree
                          ? (isArabic ? 'اعتماد الاسم مجاناً' : 'Confirm Name')
                          : (isArabic
                              ? 'تغيير الاسم ($costBullion سبيكة)'
                              : 'Rename ($costBullion Bullion)'),
                  icon: nameState.isSubmitting ? null : LucideIcons.circleCheck,
                  isExpanded: true,
                  onPressed: canSubmit ? () => _submit(isArabic) : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
