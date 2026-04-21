import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/storage_service.dart';
import '../../../permissions/domain/entities/app_permission.dart';
import '../../../permissions/presentation/providers/permissions_provider.dart';
import '../../../permissions/presentation/widgets/permission_tile.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with WidgetsBindingObserver {
  final PageController _controller = PageController();
  int _page = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(permissionsControllerProvider.notifier).refresh();
    }
  }

  void _next() {
    if (_page < 2) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finish();
    }
  }

  Future<void> _finish() async {
    await StorageService.instance.setOnboardingComplete(true);
    if (!mounted) return;
    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (int p) => setState(() => _page = p),
                children: <Widget>[
                  _IntroPage(
                    icon: Icons.qr_code_scanner_rounded,
                    title: 'Wake up by scanning',
                    body:
                        'WakeScan won\'t stop until you scan a QR or barcode. Place it across the room and force yourself out of bed.',
                  ),
                  _IntroPage(
                    icon: Icons.shield_outlined,
                    title: 'Reliable, even when sleeping',
                    body:
                        'We use exact alarms, foreground services and a full-screen activity over the lock screen — your alarm will fire on time.',
                    accent: 'Force-stopping the app from system settings will disable alarms until you reopen WakeScan.',
                  ),
                  _PermissionsPage(),
                ],
              ),
            ),
            _Indicators(page: _page, total: 3),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: <Widget>[
                  if (_page > 0)
                    TextButton(
                      onPressed: () => _controller.previousPage(
                        duration: const Duration(milliseconds: 320),
                        curve: Curves.easeOutCubic,
                      ),
                      child: const Text('Back'),
                    ),
                  const Spacer(),
                  const SizedBox(width: 8),
                  Consumer(
                    builder: (BuildContext c, WidgetRef r, _) {
                      if (_page != 2) {
                        return FilledButton(onPressed: _next, child: const Text('Next'));
                      }
                      r.watch(permissionsControllerProvider);
                      final bool ready =
                          r.read(permissionsControllerProvider.notifier).allRequiredGranted;
                      return FilledButton(
                        onPressed: ready ? _finish : null,
                        child: Text(ready ? 'Start' : 'Grant required perms'),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _IntroPage extends StatelessWidget {
  const _IntroPage({
    required this.icon,
    required this.title,
    required this.body,
    this.accent,
  });
  final IconData icon;
  final String title;
  final String body;
  final String? accent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.primaryGradient,
            ),
            child: Icon(icon, color: Colors.white, size: 64),
          ),
          const SizedBox(height: 32),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 16),
          ),
          if (accent != null) ...<Widget>[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.warning.withOpacity(0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.warning.withOpacity(0.4)),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.warning_amber_rounded, color: AppColors.warning),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(accent!,
                        style: const TextStyle(color: AppColors.warning, fontSize: 12)),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PermissionsPage extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<PermissionStateInfo> states = ref.watch(permissionsControllerProvider);
    final PermissionsController ctrl = ref.read(permissionsControllerProvider.notifier);

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
      children: <Widget>[
        const Text(
          'Grant permissions',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        const Text(
          'WakeScan needs these to fire alarms reliably and let you scan to dismiss.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 20),
        for (final AppPermission p in kAppPermissions)
          PermissionTile(
            permission: p,
            granted: states
                    .where((PermissionStateInfo s) => s.kind == p.kind)
                    .firstOrNull
                    ?.granted ??
                false,
            onTap: () => ctrl.request(p.kind),
          ),
      ],
    );
  }
}

class _Indicators extends StatelessWidget {
  const _Indicators({required this.page, required this.total});
  final int page;
  final int total;
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List<Widget>.generate(total, (int i) {
        final bool active = i == page;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: active ? 28 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: active ? AppColors.primary : Colors.white24,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }
}
