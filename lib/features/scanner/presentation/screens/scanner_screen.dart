import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:vibration/vibration.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/alarm_platform_service.dart';
import '../../../../core/utils/logger.dart';
import '../../../../core/utils/obfuscation.dart';
import '../../../alarm/domain/entities/alarm.dart';
import '../../../alarm/presentation/providers/alarm_providers.dart';
import '../widgets/scanner_overlay.dart';

class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key, this.targetCode, this.alarmId});

  /// URL-decoded plain target code; the scanner compares matches against this.
  final String? targetCode;
  final int? alarmId;

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const <BarcodeFormat>[
      BarcodeFormat.qrCode,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.dataMatrix,
    ],
    detectionSpeed: DetectionSpeed.normal,
    autoStart: true,
  );

  bool _processing = false;
  bool _denied = false;
  bool _snoozing = false;
  String? _lastErrorValue;
  DateTime _lastErrorAt = DateTime.fromMillisecondsSinceEpoch(0);

  bool get _isAlarmMode => widget.alarmId != null;

  Alarm? get _ringingAlarm {
    if (!_isAlarmMode) return null;
    final Iterable<Alarm> matches = ref
        .read(alarmRepositoryProvider)
        .getAll()
        .where((Alarm a) => a.numericId == widget.alarmId);
    return matches.isEmpty ? null : matches.first;
  }

  @override
  void initState() {
    super.initState();
    if (_isAlarmMode) {
      WakelockPlus.enable();
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
    _ensurePermission();
  }

  Future<void> _ensurePermission() async {
    final PermissionStatus s = await Permission.camera.request();
    if (!s.isGranted && mounted) {
      setState(() => _denied = true);
    }
  }

  Future<void> _onSnoozePressed() async {
    if (!_isAlarmMode || _snoozing || _processing) return;
    setState(() => _snoozing = true);
    final SnoozeResult result = await ref
        .read(alarmControllerProvider.notifier)
        .snoozeByNumericId(widget.alarmId!);

    if (!mounted) return;

    switch (result.status) {
      case SnoozeStatus.scheduled:
        await Vibration.vibrate(duration: 60);
        if (!mounted) return;
        final String pretty = TimeOfDay.fromDateTime(result.when!).format(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Snoozed until $pretty (${result.usedSnoozes}/${result.maxSnoozes}).',
            ),
          ),
        );
        context.go('/');
        return;
      case SnoozeStatus.limitReached:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Snooze limit reached — scan your code to dismiss.'),
            backgroundColor: AppColors.danger,
          ),
        );
        break;
      case SnoozeStatus.disabled:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Snooze is disabled for this alarm.'),
            backgroundColor: AppColors.danger,
          ),
        );
        break;
      case SnoozeStatus.notFound:
        AppLogger.w('Snooze requested for unknown alarm ${widget.alarmId}');
        break;
    }
    setState(() => _snoozing = false);
  }

  @override
  void dispose() {
    if (_isAlarmMode) {
      WakelockPlus.disable();
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_processing) return;
    final String? value = capture.barcodes.firstOrNull?.rawValue;
    if (value == null || value.isEmpty) return;

    AppLogger.i('scan fp=${CodeObfuscator.fingerprint(value)}');

    // Capture mode (no target provided): return the scanned value so the
    // caller (alarm edit screen) can store it as the dismiss code.
    if (widget.targetCode == null) {
      _processing = true;
      await Vibration.vibrate(duration: 60);
      if (!mounted) return;
      context.pop(value);
      return;
    }

    final String target = Uri.decodeComponent(widget.targetCode!);
    if (CodeObfuscator.matches(target, value)) {
      _processing = true;
      await Vibration.vibrate(duration: 80);
      if (_isAlarmMode) {
        await AlarmPlatformService.instance.stopRinging(widget.alarmId!);
        if (!mounted) return;
        context.go('/');
      } else {
        if (!mounted) return;
        context.pop(true);
      }
    } else {
      final DateTime now = DateTime.now();
      if (value == _lastErrorValue && now.difference(_lastErrorAt).inSeconds < 2) {
        return;
      }
      _lastErrorValue = value;
      _lastErrorAt = now;
      await Vibration.vibrate(pattern: <int>[0, 80, 60, 80]);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Wrong code — alarm continues. Try the right one.'),
          backgroundColor: AppColors.danger,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_denied) return _DeniedView(onRetry: _ensurePermission);

    return PopScope(
      canPop: !_isAlarmMode,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: <Widget>[
            MobileScanner(controller: _controller, onDetect: _onDetect),
            const ScannerOverlay(),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: <Widget>[
                    if (_isAlarmMode)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.danger,
                          borderRadius: BorderRadius.circular(40),
                        ),
                        child: Row(
                          children: const <Widget>[
                            Icon(Icons.notifications_active,
                                color: Colors.white, size: 16),
                            SizedBox(width: 6),
                            Text('ALARM RINGING',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1,
                                )),
                          ],
                        ),
                      )
                    else
                      IconButton(
                        onPressed: () => context.pop(),
                        icon: const Icon(Icons.close, color: Colors.white),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black54,
                        ),
                      ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => _controller.toggleTorch(),
                      icon: const Icon(Icons.flash_on, color: Colors.white),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: () => _controller.switchCamera(),
                      icon: const Icon(Icons.cameraswitch, color: Colors.white),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 56,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (_isAlarmMode) _SnoozeButton(
                    alarm: _ringingAlarm,
                    busy: _snoozing,
                    onPressed: _onSnoozePressed,
                  ),
                  if (_isAlarmMode) const SizedBox(height: 14),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.55),
                        borderRadius: BorderRadius.circular(40),
                      ),
                      child: Text(
                        widget.targetCode == null
                            ? 'Scan any QR / barcode — becomes your dismiss code'
                            : _isAlarmMode
                                ? 'Scan your code to stop the alarm'
                                : 'Scan the same QR / barcode to dismiss',
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeniedView extends StatelessWidget {
  const _DeniedView({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const Icon(Icons.no_photography_outlined, size: 64, color: AppColors.danger),
              const SizedBox(height: 16),
              const Text(
                'Camera permission required',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                'WakeScan Pro needs the camera to scan your QR / barcode and stop the alarm.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => openAppSettings(),
                child: const Text('Open settings'),
              ),
              TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        ),
      ),
    );
  }
}

class _SnoozeButton extends StatelessWidget {
  const _SnoozeButton({required this.alarm, required this.busy, required this.onPressed});

  final Alarm? alarm;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final int used = alarm?.usedSnoozes ?? 0;
    final int max = alarm?.maxSnoozes ?? 0;
    final int minutes = alarm?.snoozeMinutes ?? 0;
    final bool exhausted = alarm != null && max > 0 && used >= max;
    final bool disabled = alarm == null || max <= 0 || exhausted || busy;

    final String label = alarm == null
        ? 'Snooze'
        : max <= 0
            ? 'Snooze disabled'
            : exhausted
                ? 'No snoozes left'
                : 'Snooze $minutes min  •  ${max - used} left';

    return Center(
      child: Opacity(
        opacity: disabled ? 0.55 : 1,
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(40),
          child: InkWell(
            borderRadius: BorderRadius.circular(40),
            onTap: disabled ? null : onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (busy)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    const Icon(Icons.snooze_rounded, color: Colors.black87, size: 20),
                  const SizedBox(width: 10),
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.black87,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
