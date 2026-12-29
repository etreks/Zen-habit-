import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/data/database/database_manager.dart';
import 'package:habit_chats/data/services/google_calendar_service.dart';
import 'package:habit_chats/data/services/notification_service.dart';
import 'package:habit_chats/ui/screens/home_screen.dart';
import 'package:habit_chats/ui/screens/recovery_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppBrand.current = AppVariant.zen;
  await NotificationService.instance.initialize();
  final initResult = await DatabaseManager.initialize();
  if (initResult.isReady && initResult.database != null) {
    final savedTheme =
        await initResult.database!.getSetting(AppTheme.themeModeSettingKey);
    AppTheme.setThemeMode(
      savedTheme == 'light' ? ThemeMode.light : ThemeMode.dark,
    );
  }
  SystemChrome.setSystemUIOverlayStyle(AppTheme.systemOverlayStyle);
  runApp(HabitChatsApp(initialResult: initResult));
}

class HabitChatsApp extends StatefulWidget {
  final DatabaseInitResult? initialResult;
  final String? directoryPath;
  final int targetSchemaVersion;
  final bool forceMigrationFailure;
  final CalendarRemoteGateway? calendarGateway;

  const HabitChatsApp({
    super.key,
    this.initialResult,
    this.directoryPath,
    this.targetSchemaVersion = 1,
    this.forceMigrationFailure = false,
    this.calendarGateway,
  });

  @override
  State<HabitChatsApp> createState() => _HabitChatsAppState();
}

class _HabitChatsAppState extends State<HabitChatsApp> {
  DatabaseInitResult? _initResult;
  GoogleCalendarService? _calendarService;
  bool _initializing = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialResult != null) {
      _applyResult(widget.initialResult!);
    } else {
      _runInitialization(forceFailure: widget.forceMigrationFailure);
    }
  }

  void _applyResult(DatabaseInitResult result) {
    _initResult = result;
    if (result.isReady && result.database != null) {
      _calendarService = GoogleCalendarService(
        db: result.database!,
        gateway: widget.calendarGateway,
      );
      unawaited(_syncSavedThemeMode(result.database!));
    } else {
      _calendarService = null;
    }
  }

  Future<void> _syncSavedThemeMode(dynamic db) async {
    try {
      final saved = await db.getSetting(AppTheme.themeModeSettingKey) as String?;
      if (AppBrand.isNow) {
        AppTheme.setThemeMode(
          saved == 'dark' ? ThemeMode.dark : ThemeMode.light,
        );
      } else {
        AppTheme.setThemeMode(
          saved == 'light' ? ThemeMode.light : ThemeMode.dark,
        );
      }
    } catch (_) {}
  }

  Future<void> _runInitialization({bool forceFailure = false}) async {
    setState(() {
      _initializing = true;
    });
    final res = await DatabaseManager.initialize(
      directoryPath: widget.directoryPath,
      targetSchemaVersion: widget.targetSchemaVersion,
      forceMigrationFailure: forceFailure,
    );
    if (mounted) {
      setState(() {
        _applyResult(res);
        _initializing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppTheme.modeNotifier,
      builder: (context, mode, _) {
        SystemChrome.setSystemUIOverlayStyle(AppTheme.systemOverlayStyle);
        return MaterialApp(
          title: AppBrand.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.currentTheme,
          home: _buildRootScreen(),
        );
      },
    );
  }

  Widget _buildRootScreen() {
    if (_initializing || _initResult == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final result = _initResult!;
    if (!result.isReady || _calendarService == null) {
      return RecoveryScreen(
        initResult: result,
        onRetry: () => _runInitialization(forceFailure: false),
      );
    }

    return HomeScreen(
      db: result.database!,
      calendarService: _calendarService!,
    );
  }
}
