import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'db/catalog_service.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'supabase_config.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseAnonKey,
  );
  runApp(const AutoClickApp());
}

class AutoClickApp extends StatelessWidget {
  const AutoClickApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'АвтоКлик',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const _StartupGate(),
    );
  }
}

/// Перед показом интерфейса:
/// 1) при первом запуске на пустой базе — заполняет Supabase демо-данными;
/// 2) проверяет, проходил ли пользователь онбординг ранее.
class _StartupGate extends StatelessWidget {
  const _StartupGate();

  Future<bool> _prepare() async {
    await CatalogService.instance.seedIfEmpty();
    final prefs = await SharedPreferences.getInstance();
    // true = галочка «больше не показывать» была поставлена
    // Сбрасываем старое значение если оно было записано без галочки
    final seen = prefs.getBool('onboarding_seen') ?? false;
    return seen;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _prepare(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            backgroundColor: AppColors.graphite,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Не удалось подключиться к Supabase.\n'
                  'Проверь supabaseUrl и supabaseAnonKey в lib/supabase_config.dart\n'
                  'и что в проекте Supabase созданы таблицы (см. README.md).\n\n'
                  '${snapshot.error}',
                  style: const TextStyle(color: Colors.white70),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Scaffold(
            backgroundColor: AppColors.graphite,
            body: Center(child: CircularProgressIndicator(color: AppColors.accentOrange)),
          );
        }
        return snapshot.data! ? const HomeScreen() : const OnboardingScreen();
      },
    );
  }
}
