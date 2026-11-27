import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/network/supabase_provider.dart';
import 'package:kom/features/auth/domain/auth_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class AuthRepository {
  AuthSessionInfo? getCurrentSession();

  Future<AuthActionResult> signInWithEmail({
    required String email,
    required String password,
  });

  Future<AuthActionResult> signUpWithEmail({
    required String email,
    required String password,
    required String companyName,
  });

  Future<AuthActionResult> signInAsGuest();

  Future<AuthActionResult> linkGuestAccount({
    required String email,
    required String password,
  });

  Future<void> sendPasswordReset({required String email});

  Future<void> signOut();
}

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);

  final SupabaseClient _client;

  @override
  AuthSessionInfo? getCurrentSession() {
    final Session? session = _client.auth.currentSession;
    final User? user = session?.user ?? _client.auth.currentUser;
    if (user == null) {
      return null;
    }
    final Object? rawName = user.userMetadata?['company_name'];
    return AuthSessionInfo(
      userId: user.id,
      email: user.email,
      isAnonymous: user.isAnonymous,
      companyName: rawName is String ? rawName.trim() : null,
    );
  }

  @override
  Future<AuthActionResult> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final AuthResponse response = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final User? user = response.user ?? _client.auth.currentUser;
      if (user == null) {
        throw const AuthActionException(
          message: 'تعذر استرجاع جلسة الحساب بعد تسجيل الدخول.',
        );
      }
      return AuthActionResult(
        userId: user.id,
        email: user.email,
        isAnonymous: user.isAnonymous,
      );
    } on AuthActionException {
      rethrow;
    } on AuthException catch (error) {
      throw AuthActionException(
        message: _translateAuthError(error.message),
        code: error.code,
      );
    } on SocketException catch (error) {
      throw AuthActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw AuthActionException(
        message: error.message ?? 'انتهت مهلة الاتصال بالخادم.',
        isOffline: true,
      );
    } on Object catch (error) {
      throw AuthActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<AuthActionResult> signUpWithEmail({
    required String email,
    required String password,
    required String companyName,
  }) async {
    try {
      final AuthResponse response = await _client.auth.signUp(
        email: email.trim(),
        password: password,
        data: <String, Object?>{'company_name': companyName.trim()},
      );
      final User? user = response.user ?? _client.auth.currentUser;
      if (user == null) {
        throw const AuthActionException(
          message: 'تعذر إتمام إنشاء الحساب في الخادم.',
        );
      }
      final bool hasActiveSession =
          response.session != null || _client.auth.currentSession != null;
      return AuthActionResult(
        userId: user.id,
        email: user.email ?? email.trim(),
        isAnonymous: user.isAnonymous,
        requiresEmailConfirmation: !hasActiveSession,
      );
    } on AuthActionException {
      rethrow;
    } on AuthException catch (error) {
      throw AuthActionException(
        message: _translateAuthError(error.message),
        code: error.code,
      );
    } on SocketException catch (error) {
      throw AuthActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw AuthActionException(
        message: error.message ?? 'انتهت مهلة الاتصال بالخادم.',
        isOffline: true,
      );
    } on Object catch (error) {
      throw AuthActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<AuthActionResult> signInAsGuest() async {
    try {
      final AuthResponse response = await _client.auth.signInAnonymously();
      final User? user = response.user ?? _client.auth.currentUser;
      if (user == null) {
        throw const AuthActionException(
          message: 'تعذر بدء جلسة الضيف على الخادم.',
        );
      }
      return AuthActionResult(
        userId: user.id,
        email: user.email,
        isAnonymous: true,
      );
    } on AuthActionException {
      rethrow;
    } on AuthException catch (error) {
      throw AuthActionException(
        message: _translateAuthError(error.message),
        code: error.code,
      );
    } on SocketException catch (error) {
      throw AuthActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw AuthActionException(
        message: error.message ?? 'انتهت مهلة الاتصال بالخادم.',
        isOffline: true,
      );
    } on Object catch (error) {
      throw AuthActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<AuthActionResult> linkGuestAccount({
    required String email,
    required String password,
  }) async {
    try {
      final UserResponse response = await _client.auth.updateUser(
        UserAttributes(
          email: email.trim(),
          password: password,
        ),
      );
      final User? user = response.user ?? _client.auth.currentUser;
      if (user == null) {
        throw const AuthActionException(
          message: 'تعذر ربط حساب الضيف بالبريد الإلكتروني.',
        );
      }
      return AuthActionResult(
        userId: user.id,
        email: user.email ?? email.trim(),
        isAnonymous: user.isAnonymous,
      );
    } on AuthActionException {
      rethrow;
    } on AuthException catch (error) {
      throw AuthActionException(
        message: _translateAuthError(error.message),
        code: error.code,
      );
    } on SocketException catch (error) {
      throw AuthActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw AuthActionException(
        message: error.message ?? 'انتهت مهلة الاتصال بالخادم.',
        isOffline: true,
      );
    } on Object catch (error) {
      throw AuthActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {
    try {
      await _client.auth.resetPasswordForEmail(email.trim());
    } on AuthException catch (error) {
      throw AuthActionException(
        message: _translateAuthError(error.message),
        code: error.code,
      );
    } on SocketException catch (error) {
      throw AuthActionException(message: error.message, isOffline: true);
    } on TimeoutException catch (error) {
      throw AuthActionException(
        message: error.message ?? 'انتهت مهلة الاتصال بالخادم.',
        isOffline: true,
      );
    } on Object catch (error) {
      throw AuthActionException(message: error.toString(), isOffline: true);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } on AuthException catch (error) {
      throw AuthActionException(
        message: _translateAuthError(error.message),
        code: error.code,
      );
    } on SocketException catch (error) {
      throw AuthActionException(message: error.message, isOffline: true);
    } on Object catch (error) {
      throw AuthActionException(message: error.toString(), isOffline: true);
    }
  }

  static String _translateAuthError(String raw) {
    final String lower = raw.trim().toLowerCase();
    if (lower.contains('invalid login credentials') ||
        lower.contains('invalid_credentials')) {
      return 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
    }
    if (lower.contains('user already registered') ||
        lower.contains('already been registered')) {
      return 'هذا البريد الإلكتروني مسجل بالفعل — يمكنك تسجيل الدخول مباشرة.';
    }
    if (lower.contains('email not confirmed')) {
      return 'يرجى تأكيد البريد الإلكتروني عبر الرابط المرسل قبل تسجيل الدخول.';
    }
    if (lower.contains('password should be at least')) {
      return 'يجب أن تتكون كلمة المرور من 6 أحرف على الأقل.';
    }
    if (lower.contains('anonymous sign-ins are disabled')) {
      return 'الدخول كضيف غير مفعل حاليا في إعدادات الخادم — أنشئ حسابا بالبريد الإلكتروني.';
    }
    if (lower.contains('rate limit') || lower.contains('too many requests')) {
      return 'تم إرسال عدة محاولات متتالية؛ يرجى الانتظار قليلا ثم المحاولة مرة أخرى.';
    }
    if (lower.contains('invalid email') || lower.contains('unable to validate email')) {
      return 'صيغة البريد الإلكتروني غير مقبولة من الخادم.';
    }
    return raw.trim();
  }
}

final Provider<AuthRepository?> authRepositoryProvider =
    Provider<AuthRepository?>(
  (Ref ref) {
    final SupabaseClient? client = ref.watch(supabaseClientProvider);
    if (client == null) {
      return null;
    }
    return SupabaseAuthRepository(client);
  },
);
