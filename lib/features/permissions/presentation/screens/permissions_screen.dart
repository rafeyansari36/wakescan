import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/app_permission.dart';
import '../providers/permissions_provider.dart';
import '../widgets/permission_tile.dart';

class PermissionsScreen extends ConsumerStatefulWidget {
  const PermissionsScreen({super.key});

  @override
  ConsumerState<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends ConsumerState<PermissionsScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(permissionsControllerProvider.notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<PermissionStateInfo> states = ref.watch(permissionsControllerProvider);
    final PermissionsController controller =
        ref.read(permissionsControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Permissions')),
      body: RefreshIndicator(
        onRefresh: controller.refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            for (final AppPermission p in kAppPermissions)
              PermissionTile(
                permission: p,
                granted: states
                        .where((PermissionStateInfo s) => s.kind == p.kind)
                        .firstOrNull
                        ?.granted ??
                    false,
                onTap: () => controller.request(p.kind),
              ),
          ],
        ),
      ),
    );
  }
}
