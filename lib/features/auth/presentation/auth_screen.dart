import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/constants/app_constants.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/theme/locale_provider.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/auth/application/auth_controller.dart';
import 'package:kom/features/boot/presentation/widgets/night_skyline_backdrop.dart';
import 'package:kom/features/gear/domain/player_name_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final TextEditingController _companyController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  int _selectedTab = 0;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _companyController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _switchTab(int index) {
    if (_selectedTab == index) {
      return;
    }
    ref.read(authControllerProvider.notifier).clearMessages();
    setState(() {
      _selectedTab = index;
    });
  }

  Future<void> _submitSignIn(bool isArabic) async {
    await ref.read(authControllerProvider.notifier).signIn(
          email: _emailController.text,
          password: _passwordController.text,
          isArabic: isArabic,
        );
  }

  Future<void> _submitSignUp(bool isArabic) async {
    await ref.read(authControllerProvider.notifier).signUp(
          companyName: _companyController.text,
          email: _emailController.text,
          password: _passwordController.text,
          confirmPassword: _confirmPasswordController.text,
          isArabic: isArabic,
        );
  }

  Future<void> _showPasswordResetDialog(bool isArabic) async {
    final String? email = await showDialog<String>(
      context: context,
      builder: (BuildContext _) => _PasswordResetDialog(
        initialEmail: _emailController.text.trim(),
        isArabic: isArabic,
      ),
    );

    if (email != null) {
      await ref.read(authControllerProvider.notifier).sendPasswordReset(
            email: email,
            isArabic: isArabic,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(
      authControllerProvider,
      (AuthState? previous, AuthState next) {
        if (next.pendingEmailConfirmation &&
            !(previous?.pendingEmailConfirmation ?? false)) {
          if (next.prefilledEmail != null && next.prefilledEmail!.isNotEmpty) {
            _emailController.text = next.prefilledEmail!;
          }
          if (mounted) {
            setState(() {
              _selectedTab = 0;
            });
          }
        }
      },
    );

    final AuthState authState = ref.watch(authControllerProvider);
    final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const NightSkylineBackdrop(),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: AppSpacing.pagePadding,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton.icon(
                          key: const Key('auth_locale_toggle'),
                          onPressed: () {
                            ref.read(localeProvider.notifier).state = isArabic
                                ? AppConstants.englishLocale
                                : AppConstants.arabicLocale;
                          },
                          icon: const Icon(
                            LucideIcons.languages,
                            size: 16,
                            color: AppColors.goldBright,
                          ),
                          label: Text(
                            isArabic ? 'EN' : 'AR',
                            style: textTheme.labelLarge?.copyWith(
                              color: AppColors.goldBright,
                            ),
                          ),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: <Color>[
                                  AppColors.goldPrimary.withValues(alpha: 0.25),
                                  AppColors.hudPanelDark,
                                ],
                              ),
                              border: Border.all(
                                color: AppColors.goldPrimary,
                                width: 2,
                              ),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: AppColors.goldPrimary
                                      .withValues(alpha: 0.25),
                                  blurRadius: 20,
                                ),
                              ],
                            ),
                            child: const Icon(
                              LucideIcons.crown,
                              color: AppColors.goldBright,
                              size: 32,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            isArabic ? 'إمبراطورية العرب' : 'Arab Empire',
                            style: textTheme.headlineMedium?.copyWith(
                              color: AppColors.goldBright,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            isArabic
                                ? 'بوابة المستثمرين والقادة'
                                : 'Executive Command Access',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.neonTechAccent,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      KomPanelCard(
                        elevated: true,
                        borderColor: AppColors.borderGoldDark,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsetsDirectional.all(4),
                              decoration: BoxDecoration(
                                color: AppColors.bgNightSky,
                                borderRadius: AppRadii.cardRadius,
                                border: Border.all(
                                  color: AppColors.borderGoldDark,
                                ),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: _AuthTabButton(
                                      key: const Key('auth_tab_sign_in'),
                                      label: isArabic
                                          ? 'تسجيل الدخول'
                                          : 'Sign In',
                                      selected: _selectedTab == 0,
                                      onTap: () => _switchTab(0),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: _AuthTabButton(
                                      key: const Key('auth_tab_sign_up'),
                                      label: isArabic
                                          ? 'إنشاء حساب'
                                          : 'Create Account',
                                      selected: _selectedTab == 1,
                                      onTap: () => _switchTab(1),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            if (authState.errorMessage != null) ...<Widget>[
                              _AuthMessageBanner(
                                message: authState.errorMessage!,
                                isError: true,
                              ),
                              const SizedBox(height: AppSpacing.md),
                            ],
                            if (authState.feedbackMessage != null) ...<Widget>[
                              _AuthMessageBanner(
                                message: authState.feedbackMessage!,
                                isError: false,
                              ),
                              const SizedBox(height: AppSpacing.md),
                            ],
                            if (_selectedTab == 1) ...<Widget>[
                              TextField(
                                key: const Key('auth_company_field'),
                                controller: _companyController,
                                maxLength: PlayerNameValidator.maxLength,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: isArabic
                                      ? 'اسم اللاعب / القائد'
                                      : 'Player / Commander Name',
                                  hintText:
                                      isArabic ? 'السلطان سيف' : 'ApexTitan',
                                  prefixIcon: const Icon(LucideIcons.userRound),
                                  suffixIcon: IconButton(
                                    key: const Key('auth_random_name_button'),
                                    tooltip: isArabic
                                        ? 'اقتراح اسم عشوائي'
                                        : 'Suggest Name',
                                    onPressed: authState.isSubmitting
                                        ? null
                                        : () {
                                            final String suggested =
                                                PlayerNameValidator
                                                    .suggestRandomName(
                                              isArabic: isArabic,
                                            );
                                            _companyController.value =
                                                TextEditingValue(
                                              text: suggested,
                                              selection: TextSelection.collapsed(
                                                offset: suggested.length,
                                              ),
                                            );
                                          },
                                    icon: const Icon(
                                      LucideIcons.dices,
                                      color: AppColors.goldBright,
                                    ),
                                  ),
                                  counterText: '',
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                            ],
                            TextField(
                              key: const Key('auth_email_field'),
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              decoration: InputDecoration(
                                labelText: isArabic
                                    ? 'البريد الإلكتروني'
                                    : 'Email Address',
                                hintText: 'executive@company.com',
                                prefixIcon: const Icon(LucideIcons.mail),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            TextField(
                              key: const Key('auth_password_field'),
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              textInputAction: _selectedTab == 0
                                  ? TextInputAction.done
                                  : TextInputAction.next,
                              onSubmitted: _selectedTab == 0 &&
                                      !authState.isSubmitting
                                  ? (String _) =>
                                      unawaited(_submitSignIn(isArabic))
                                  : null,
                              decoration: InputDecoration(
                                labelText:
                                    isArabic ? 'كلمة المرور' : 'Password',
                                prefixIcon: const Icon(LucideIcons.lock),
                                suffixIcon: IconButton(
                                  tooltip: isArabic
                                      ? 'إظهار أو إخفاء كلمة المرور'
                                      : 'Toggle password visibility',
                                  onPressed: () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                                  icon: Icon(
                                    _obscurePassword
                                        ? LucideIcons.eye
                                        : LucideIcons.eyeOff,
                                  ),
                                ),
                              ),
                            ),
                            if (_selectedTab == 1) ...<Widget>[
                              const SizedBox(height: AppSpacing.xs),
                              TextField(
                                key: const Key('auth_confirm_password_field'),
                                controller: _confirmPasswordController,
                                obscureText: _obscureConfirmPassword,
                                textInputAction: TextInputAction.done,
                                onSubmitted: !authState.isSubmitting
                                    ? (String _) =>
                                        unawaited(_submitSignUp(isArabic))
                                    : null,
                                decoration: InputDecoration(
                                  labelText: isArabic
                                      ? 'تأكيد كلمة المرور'
                                      : 'Confirm Password',
                                  prefixIcon:
                                      const Icon(LucideIcons.shieldCheck),
                                  suffixIcon: IconButton(
                                    tooltip: isArabic
                                        ? 'إظهار أو إخفاء كلمة المرور'
                                        : 'Toggle password visibility',
                                    onPressed: () {
                                      setState(() {
                                        _obscureConfirmPassword =
                                            !_obscureConfirmPassword;
                                      });
                                    },
                                    icon: Icon(
                                      _obscureConfirmPassword
                                          ? LucideIcons.eye
                                          : LucideIcons.eyeOff,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            if (_selectedTab == 0) ...<Widget>[
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: TextButton(
                                  key: const Key('auth_forgot_password_button'),
                                  onPressed: authState.isSubmitting
                                      ? null
                                      : () => unawaited(
                                            _showPasswordResetDialog(isArabic),
                                          ),
                                  child: Text(
                                    isArabic
                                        ? 'نسيت كلمة المرور؟'
                                        : 'Forgot password?',
                                  ),
                                ),
                              ),
                            ] else
                              const SizedBox(height: AppSpacing.md),
                            if (_selectedTab == 0)
                              KomPrimaryButton(
                                key: const Key('auth_sign_in_button'),
                                label: authState.isSubmitting
                                    ? (isArabic
                                        ? 'جارٍ تسجيل الدخول...'
                                        : 'Signing In...')
                                    : (isArabic ? 'تسجيل الدخول' : 'Sign In'),
                                icon: LucideIcons.logIn,
                                isExpanded: true,
                                onPressed: authState.isSubmitting
                                    ? null
                                    : () => unawaited(_submitSignIn(isArabic)),
                              )
                            else
                              KomPrimaryButton(
                                key: const Key('auth_sign_up_button'),
                                label: authState.isSubmitting
                                    ? (isArabic
                                        ? 'جارٍ إنشاء الحساب...'
                                        : 'Creating Account...')
                                    : (isArabic
                                        ? 'إنشاء حساب جديد'
                                        : 'Create Account'),
                                icon: LucideIcons.userPlus,
                                isExpanded: true,
                                onPressed: authState.isSubmitting
                                    ? null
                                    : () => unawaited(_submitSignUp(isArabic)),
                              ),
                            const SizedBox(height: AppSpacing.md),
                            Row(
                              children: <Widget>[
                                const Expanded(child: Divider()),
                                Padding(
                                  padding: const EdgeInsetsDirectional.symmetric(
                                    horizontal: AppSpacing.xs,
                                  ),
                                  child: Text(
                                    isArabic ? 'أو' : 'OR',
                                    style: textTheme.labelSmall,
                                  ),
                                ),
                                const Expanded(child: Divider()),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            KomSecondaryButton(
                              key: const Key('auth_guest_button'),
                              label: isArabic
                                  ? 'الدخول كضيف (تجربة سريعة)'
                                  : 'Play as Guest',
                              icon: LucideIcons.sparkles,
                              isExpanded: true,
                              onPressed: authState.isSubmitting
                                  ? null
                                  : () => unawaited(
                                        ref
                                            .read(authControllerProvider.notifier)
                                            .signInAsGuest(),
                                      ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthTabButton extends StatelessWidget {
  const _AuthTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color fg = selected ? AppColors.bgNightSky : AppColors.textPrimary;
    return Material(
      color: selected ? AppColors.goldBright : Colors.transparent,
      borderRadius: AppRadii.chipRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.chipRadius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget - 4,
          ),
          child: Center(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthMessageBanner extends StatelessWidget {
  const _AuthMessageBanner({
    required this.message,
    required this.isError,
  });

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final Color accent =
        isError ? AppColors.statusDanger : AppColors.statusSuccess;
    return Container(
      padding: AppSpacing.compactPadding,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: AppRadii.chipRadius,
        border: Border.all(color: accent.withValues(alpha: 0.75)),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            isError ? LucideIcons.circleAlert : LucideIcons.circleCheck,
            size: 16,
            color: accent,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.textPrimary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PasswordResetDialog extends StatefulWidget {
  const _PasswordResetDialog({
    required this.initialEmail,
    required this.isArabic,
  });

  final String initialEmail;
  final bool isArabic;

  @override
  State<_PasswordResetDialog> createState() => _PasswordResetDialogState();
}

class _PasswordResetDialogState extends State<_PasswordResetDialog> {
  late final TextEditingController _emailCtrl =
      TextEditingController(text: widget.initialEmail);

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = widget.isArabic;
    return AlertDialog(
      backgroundColor: AppColors.hudPanelElevated,
      title: Text(isArabic ? 'استعادة كلمة المرور' : 'Reset Password'),
      content: TextField(
        key: const Key('auth_reset_email_field'),
        controller: _emailCtrl,
        keyboardType: TextInputType.emailAddress,
        decoration: InputDecoration(
          labelText: isArabic ? 'البريد الإلكتروني' : 'Email Address',
          hintText: 'executive@company.com',
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(isArabic ? 'إلغاء' : 'Cancel'),
        ),
        KomPrimaryButton(
          key: const Key('auth_reset_confirm_button'),
          label: isArabic ? 'إرسال الرابط' : 'Send Reset Link',
          onPressed: () => Navigator.of(context).pop(_emailCtrl.text),
        ),
      ],
    );
  }
}
