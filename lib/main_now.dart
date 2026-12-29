import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/data/database/database_manager.dart';
import 'package:habit_chats/data/services/notification_service.dart';
import 'package:habit_chats/main.dart';

/// Entrypoint for the `Now` flavor ("Live life where it happens").
/// Shares 100% of Zen's database, backup format, and features with a calm
/// editorial typography system (Inter + Cormorant Garamond Italic) and a
/// Spotify-inspired Now Playing focus experience.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppBrand.current = AppVariant.now;
  await NotificationService.instance.initialize();
  final initResult = await DatabaseManager.initialize();
  if (initResult.isReady && initResult.database != null) {
    final savedTheme =
        await initResult.database!.getSetting(AppTheme.themeModeSettingKey);
    // Default fresh Now installs to warm off-white light mode; users can toggle
    // anytime to the deep #070707 + #FFEED4 dark sanctuary.
    AppTheme.setThemeMode(
      savedTheme == 'dark' ? ThemeMode.dark : ThemeMode.light,
    );
  } else {
    AppTheme.setThemeMode(ThemeMode.light);
  }
  SystemChrome.setSystemUIOverlayStyle(AppTheme.systemOverlayStyle);
  runApp(HabitChatsApp(initialResult: initResult));
}
