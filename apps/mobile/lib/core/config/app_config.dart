import 'package:flutter/foundation.dart';

class AppConfig {
  static const String appVersion = 'v1.0.4 (Build 2)';
  static const String developerName = 'Ajay Kushwaha';
  static const String developerUrl = 'https://ajaykushwaha.me';
  static const String companyName = 'B.K. Engineering Works';
  static const String companyTagline = 'Industrial Erection, Piping & Structural Fabrication';
  static const String companyGstin = '29LOWPS6575M1Z6';
  static const String companyAddress = 'No.06/1, Indira Nagar, Koppa, Mandya, Karnataka-571425';
  static const String companyPhone = '9890990036';
  static const String companyEmail = 'bksinghakbk9890@gmail.com';

  // Same Supabase project as apps/web/.env
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://fmbrnvsrzmbaqwqsrafg.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_mKw9NEOcydBG7I4lT8aA0g_TxIb1YUq',
  );

  static String get defaultApiBaseUrl {
    const envUrl = String.fromEnvironment('API_BASE_URL');
    if (envUrl.isNotEmpty) return envUrl;
    if (kIsWeb) return 'http://localhost:3000';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://127.0.0.1:3000';
    }
    return 'http://localhost:3000';
  }
}
