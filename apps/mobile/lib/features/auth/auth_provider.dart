import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/network/api_client.dart';

class UserProfile {
  final String id;
  final String email;
  final String name;
  final String role; // ADMIN | SITE_MANAGER
  final String status;
  final String? phone;
  final List<dynamic> siteAccess;

  UserProfile({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    required this.status,
    this.phone,
    this.siteAccess = const [],
  });

  bool get isAdmin => role == 'ADMIN';
  bool get isSiteManager => role == 'SITE_MANAGER';

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      name: json['name']?.toString() ?? 'User',
      role: json['role']?.toString() ?? 'ADMIN',
      status: json['status']?.toString() ?? 'ACTIVE',
      phone: json['phone']?.toString(),
      siteAccess: (json['siteAccess'] as List?) ?? const [],
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'name': name,
        'role': role,
        'status': status,
        'phone': phone,
        'siteAccess': siteAccess,
      };
}

class AuthState {
  final UserProfile? user;
  final bool isLoading;
  final String? error;

  const AuthState({
    this.user,
    this.isLoading = false,
    this.error,
  });

  bool get isAuthenticated => user != null;
}

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier();
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(ThemeMode.system) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final val = prefs.getString('bk_theme_mode');
    if (val == 'dark') state = ThemeMode.dark;
    if (val == 'light') state = ThemeMode.light;
  }

  Future<void> toggle() async {
    final next = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('bk_theme_mode', next == ThemeMode.dark ? 'dark' : 'light');
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref);
});

class AuthNotifier extends StateNotifier<AuthState> {
  final Ref _ref;

  AuthNotifier(this._ref) : super(const AuthState(isLoading: true)) {
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString('bk_user_profile');
      final session = Supabase.instance.client.auth.currentSession;

      if (session != null && cached != null) {
        final profile = UserProfile.fromJson(jsonDecode(cached) as Map<String, dynamic>);
        state = AuthState(user: profile, isLoading: false);
        // Refresh profile silently
        refreshProfile(profile.email);
        return;
      }
    } catch (_) {}
    state = const AuthState(isLoading: false);
  }

  Future<void> refreshProfile(String email) async {
    try {
      final api = _ref.read(apiClientProvider);
      final data = await api.get('/api/users/profile', query: {'email': email});
      if (data is Map<String, dynamic>) {
        final profile = UserProfile.fromJson(data);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('bk_user_profile', jsonEncode(profile.toJson()));
        state = AuthState(user: profile, isLoading: false);
      }
    } catch (_) {}
  }

  Future<bool> signIn(String email, String password) async {
    state = const AuthState(isLoading: true);
    try {
      final api = _ref.read(apiClientProvider);
      final profileData = await api.get('/api/users/profile', query: {'email': email.trim()});

      if (profileData is! Map<String, dynamic>) {
        throw Exception('You are not authorized to access this ERP.');
      }

      final profile = UserProfile.fromJson(profileData);
      if (profile.status == 'INACTIVE') {
        throw Exception('Your account is deactivated. Contact administrator.');
      }

      await Supabase.instance.client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('bk_user_profile', jsonEncode(profile.toJson()));
      state = AuthState(user: profile, isLoading: false);
      return true;
    } catch (e) {
      state = AuthState(isLoading: false, error: e.toString().replaceFirst('Exception: ', ''));
      return false;
    }
  }

  Future<String?> sendPasswordReset(String email) async {
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(email.trim());
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<void> signOut() async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('bk_user_profile');
    state = const AuthState(user: null, isLoading: false);
  }
}
