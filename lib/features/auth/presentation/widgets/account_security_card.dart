import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/theme/app_theme.dart';
import 'package:kom/core/widgets/kom_buttons.dart';
import 'package:kom/core/widgets/kom_panel_card.dart';
import 'package:kom/features/auth/application/auth_controller.dart';
import 'package:kom/features/auth/domain/auth_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AccountSecurityCard extends ConsumerWidget {
  const AccountSecurityCard({
    required this.isArabic,
    super.key,
  });

  final bool isArabic;

  Future<void> _showLinkDialog(BuildContext context, WidgetRef ref) async {
    final ({String email, String password})? creds =
        await showDialog<({String email, String password})>(
      context: context,
      builder: (BuildContext _) => _LinkGuestDialog(isArabic: isArabic),
    );

    if (creds != null) {
      await ref.read(authControllerProvider.notifier).linkGuestAccount(
            email: creds.email,
            password: creds.password,
            isArabic: isArabic,
          );
    }
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.hudPanelElevated,
          title: Text(isArabic ? 'تسجيل الخروج' : 'Sign Out?'),
          content: Text(
            isArabic
                ? 'سيتم تسجيل الخروج من هذا الحساب والعودة إلى شاشة الدخول.'
                : 'You will sign out of this account and return to the sign-in screen.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(isArabic ? 'تراجع' : 'Cancel'),
            ),
            KomSecondaryButton(
              key: const Key('confirm_sign_out_button'),
              label: isArabic ? 'تسجيل الخروج' : 'Sign Out',
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await ref.read(authControllerProvider.notifier).signOut();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AuthState authState = ref.watch(authControllerProvider);
    final AuthSessionInfo? session = authState.session;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isGuest = session?.isGuest ?? true;

    return KomPanelCard(
      key: const Key('account_security_card'),
      borderColor: isGuest ? AppColors.statusWarning : AppColors.goldPrimary,
      startAccentColor:
          isGuest ? AppColors.statusWarning : AppColors.statusSuccess,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                isGuest ? LucideIcons.shieldAlert : LucideIcons.shieldCheck,
                size: 18,
                color: isGuest
                    ? AppColors.statusWarning
                    : AppColors.statusSuccess,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  isArabic ? 'أمان الحساب والجلسة' : 'Account Security',
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.goldBright,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            isGuest
                ? (isArabic
                    ? 'حساب ضيف مؤقت — اربطه ببريد إلكتروني لحماية تقدمك.'
                    : 'Temporary guest session — link an email to secure your progress.')
                : (isArabic
                    ? 'الحساب موثّق ومرتبط بالبريد: ${session!.email}'
                    : 'Verified email account: ${session!.email}'),
            style: textTheme.bodySmall,
          ),
          if (authState.errorMessage != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              authState.errorMessage!,
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.statusDanger,
              ),
            ),
          ],
          if (authState.feedbackMessage != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              authState.feedbackMessage!,
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.statusSuccess,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          if (isGuest) ...<Widget>[
            KomPrimaryButton(
              key: const Key('link_guest_account_button'),
              label: isArabic
                  ? 'ربط الحساب ببريد إلكتروني'
                  : 'Link Email & Password',
              icon: LucideIcons.link,
              isExpanded: true,
              onPressed: authState.isSubmitting
                  ? null
                  : () => unawaited(_showLinkDialog(context, ref)),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          KomSecondaryButton(
            key: const Key('sign_out_button'),
            label: isArabic ? 'تسجيل الخروج' : 'Sign Out',
            icon: LucideIcons.logOut,
            isExpanded: true,
            onPressed: authState.isSubmitting
                ? null
                : () => unawaited(_confirmSignOut(context, ref)),
          ),
        ],
      ),
    );
  }
}

class _LinkGuestDialog extends StatefulWidget {
  const _LinkGuestDialog({required this.isArabic});

  final bool isArabic;

  @override
  State<_LinkGuestDialog> createState() => _LinkGuestDialogState();
}

class _LinkGuestDialogState extends State<_LinkGuestDialog> {
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isArabic = widget.isArabic;
    return AlertDialog(
      backgroundColor: AppColors.hudPanelElevated,
      title: Text(
        isArabic ? 'ربط حساب الضيف ببريد إلكتروني' : 'Link Guest Account',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TextField(
            key: const Key('link_email_field'),
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: isArabic ? 'البريد الإلكتروني' : 'Email Address',
              hintText: 'executive@company.com',
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          TextField(
            key: const Key('link_password_field'),
            controller: _passCtrl,
            obscureText: true,
            decoration: InputDecoration(
              labelText: isArabic ? 'كلمة المرور' : 'Password',
            ),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(isArabic ? 'إلغاء' : 'Cancel'),
        ),
        KomPrimaryButton(
          key: const Key('link_confirm_button'),
          label: isArabic ? 'حفظ وربط الحساب' : 'Link Account',
          onPressed: () => Navigator.of(context).pop(
            (email: _emailCtrl.text, password: _passCtrl.text),
          ),
        ),
      ],
    );
  }
}
