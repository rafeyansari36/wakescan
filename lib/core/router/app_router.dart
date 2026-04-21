import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../services/alarm_platform_service.dart';
import '../services/storage_service.dart';
import '../utils/logger.dart';
import '../../features/alarm/presentation/screens/alarm_edit_screen.dart';
import '../../features/alarm/presentation/screens/dashboard_screen.dart';
import '../../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../../features/scanner/presentation/screens/scanner_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';

final Provider<GoRouter> appRouterProvider = Provider<GoRouter>((Ref ref) {
  final bool onboardingDone = StorageService.instance.onboardingComplete;
  final GoRouter router = GoRouter(
    initialLocation: onboardingDone ? '/' : '/onboarding',
    routes: <RouteBase>[
      GoRoute(
        path: '/onboarding',
        builder: (BuildContext c, GoRouterState s) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/',
        builder: (BuildContext c, GoRouterState s) => const DashboardScreen(),
        routes: <RouteBase>[
          GoRoute(
            path: 'edit',
            builder: (BuildContext c, GoRouterState s) =>
                AlarmEditScreen(alarmId: s.uri.queryParameters['id']),
          ),
          GoRoute(
            path: 'settings',
            builder: (BuildContext c, GoRouterState s) => const SettingsScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/scan',
        builder: (BuildContext c, GoRouterState s) => ScannerScreen(
          targetCode: s.uri.queryParameters['target'],
          alarmId: int.tryParse(s.uri.queryParameters['alarmId'] ?? ''),
        ),
      ),
    ],
  );

  // Watch native alarm events at the app level. Whenever the native side
  // reports TRIGGERED, jump straight to the scanner — no intermediate UI.
  final _AlarmRouter alarmRouter = _AlarmRouter(router);
  alarmRouter.start();
  ref.onDispose(alarmRouter.dispose);

  return router;
});

/// Bridges [AlarmPlatformService.events] into the router so the app navigates
/// directly to the scanner the instant an alarm fires, regardless of which
/// screen is currently showing or whether the app was just cold-started.
class _AlarmRouter {
  _AlarmRouter(this._router);
  final GoRouter _router;
  StreamSubscription<AlarmEvent>? _sub;

  void start() {
    _sub = AlarmPlatformService.instance.events.listen((AlarmEvent e) {
      if (e.type == AlarmEventType.triggered) {
        _routeToScanner(e.alarmId);
      }
    });
    // Drain any TRIGGERED that arrived before we subscribed (cold start).
    final int? pending = AlarmPlatformService.instance.consumePendingTrigger();
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _routeToScanner(pending));
    }
  }

  Future<void> _routeToScanner(int alarmId) async {
    final String? code = await StorageService.instance.getScanCode();
    if (code == null || code.isEmpty) {
      AppLogger.w('Alarm $alarmId fired but no dismiss code stored — emergency stop');
      await AlarmPlatformService.instance.stopRinging(alarmId);
      return;
    }
    final String location =
        '/scan?target=${Uri.encodeComponent(code)}&alarmId=$alarmId';
    AppLogger.i('Routing to scanner for alarm $alarmId');
    _router.go(location);
  }

  void dispose() {
    _sub?.cancel();
  }
}
