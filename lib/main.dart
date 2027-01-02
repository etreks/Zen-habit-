import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/data/database/database_manager.dart';
import 'package:habit_chats/data/services/google_calendar_service.dart';
import 'package:habit_chats/data/services/notification_service.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';
import 'package:habit_chats/ui/screens/home_screen.dart';
import 'package:habit_chats/ui/screens/onboarding_landing_screen.dart';
import 'package:habit_chats/ui/screens/recovery_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppBrand.current = AppVariant.zen;
  await NotificationService.instance.initialize();
  final initResult = await DatabaseManager.initialize();
  AppTheme.setThemeMode(ThemeMode.light);
  bool showOnboarding = false;
  if (initResult.isReady && initResult.database != null) {
    final db = initResult.database!;
    final savedScale =
        double.tryParse((await db.getSetting(AppTheme.textScaleSettingKey)) ?? '');
    if (savedScale != null) {
      AppTheme.setTextScale(savedScale);
    }
    final savedAc = await db.getSetting(AppTheme.autocorrectSettingKey);
    if (savedAc != null) {
      AppTheme.setAutocorrect(savedAc != '0');
    }
    final completed = await db.getSetting('onboarding_completed');
    if (completed != '1') {
      final hasToken =
          ((await db.getSetting(ZenAccountService.keyToken)) ?? '').trim().isNotEmpty;
      final existingSessions = await db.select(db.sessions).get();
      final existingReps = await db.select(db.repLogs).get();
      if (hasToken || existingSessions.isNotEmpty || existingReps.isNotEmpty) {
        // Existing user upgrading to v5.1.0 -> go straight to Home with zero friction
        await db.setSetting('onboarding_completed', '1');
      } else {
        showOnboarding = true;
      }
    }
  }
  SystemChrome.setSystemUIOverlayStyle(AppTheme.systemOverlayStyle);
  runApp(
    HabitChatsApp(
      initialResult: initResult,
      initialShowOnboarding: showOnboarding,
    ),
  );
}

class HabitChatsApp extends StatefulWidget {
  final DatabaseInitResult? initialResult;
  final String? directoryPath;
  final int targetSchemaVersion;
  final bool forceMigrationFailure;
  final CalendarRemoteGateway? calendarGateway;
  final bool initialShowOnboarding;

  const HabitChatsApp({
    super.key,
    this.initialResult,
    this.directoryPath,
    this.targetSchemaVersion = 1,
    this.forceMigrationFailure = false,
    this.calendarGateway,
    this.initialShowOnboarding = false,
  });

  @override
  State<HabitChatsApp> createState() => _HabitChatsAppState();
}

class _HabitChatsAppState extends State<HabitChatsApp> {
  DatabaseInitResult? _initResult;
  GoogleCalendarService? _calendarService;
  bool _initializing = false;
  late bool _showOnboarding;

  @override
  void initState() {
    super.initState();
    _showOnboarding = widget.initialShowOnboarding;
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
      unawaited(_syncSavedThemeAndScale(result.database!));
    } else {
      _calendarService = null;
    }
  }

  Future<void> _syncSavedThemeAndScale(dynamic db) async {
    try {
      final saved = await db.getSetting(AppTheme.themeModeSettingKey) as String?;
      if (AppBrand.isNow) {
        AppTheme.setThemeMode(
          saved == 'dark' ? ThemeMode.dark : ThemeMode.light,
        );
      } else {
        AppTheme.setThemeMode(ThemeMode.light);
      }
      final savedScaleRaw =
          await db.getSetting(AppTheme.textScaleSettingKey) as String?;
      final parsedScale = double.tryParse(savedScaleRaw ?? '');
      if (parsedScale != null) {
        AppTheme.setTextScale(parsedScale);
      }
      final savedAc =
          await db.getSetting(AppTheme.autocorrectSettingKey) as String?;
      if (savedAc != null) {
        AppTheme.setAutocorrect(savedAc != '0');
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
        return ValueListenableBuilder<double>(
          valueListenable: AppTheme.textScaleNotifier,
          builder: (context, textScale, _) {
            return MaterialApp(
              title: AppBrand.appName,
              debugShowCheckedModeBanner: false,
              theme: AppTheme.currentTheme,
              builder: (ctx, child) {
                final mq = MediaQuery.of(ctx);
                return MediaQuery(
                  data: mq.copyWith(
                    textScaler: TextScaler.linear(textScale),
                  ),
                  child: child ?? const SizedBox.shrink(),
                );
              },
              home: _buildRootScreen(),
            );
          },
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

    if (_showOnboarding) {
      return OnboardingLandingScreen(
        db: result.database!,
        onComplete: () {
          if (mounted) setState(() => _showOnboarding = false);
        },
      );
    }

    return HomeScreen(
      db: result.database!,
      calendarService: _calendarService!,
    );
  }
}
