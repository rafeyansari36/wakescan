import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/alarm_platform_service.dart';
import '../../../../core/services/storage_service.dart';
import '../../../../core/utils/logger.dart';
import '../../data/models/alarm_model.dart';
import '../../domain/entities/alarm.dart';
import '../providers/alarm_providers.dart';
import '../widgets/day_selector.dart';

class AlarmEditScreen extends ConsumerStatefulWidget {
  const AlarmEditScreen({super.key, this.alarmId});
  final String? alarmId;

  @override
  ConsumerState<AlarmEditScreen> createState() => _AlarmEditScreenState();
}

class _AlarmEditScreenState extends ConsumerState<AlarmEditScreen> {
  late TimeOfDay _time;
  late TextEditingController _labelCtrl;
  String? _scanCode;
  Set<int> _days = <int>{};
  AlarmRepeatMode _mode = AlarmRepeatMode.once;
  bool _vibrate = true;
  int _maxSnoozes = 3;
  int _snoozeMinutes = 5;
  double _volume = 1.0;
  String? _soundUri;
  String? _soundLabel;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _time = TimeOfDay.now();
    _labelCtrl = TextEditingController();
    _hydrate();
  }

  Future<void> _hydrate() async {
    final String? existingCode = await StorageService.instance.getScanCode();
    if (mounted && existingCode != null) {
      setState(() => _scanCode = existingCode);
    }

    if (widget.alarmId != null) {
      final Alarm? a = ref.read(alarmRepositoryProvider).getById(widget.alarmId!);
      if (a != null && mounted) {
        setState(() {
          _time = TimeOfDay(hour: a.hour, minute: a.minute);
          _labelCtrl.text = a.label;
          _days = <int>{...a.repeatDays};
          _mode = a.repeatMode;
          _vibrate = a.vibrate;
          _maxSnoozes = a.maxSnoozes;
          _snoozeMinutes = a.snoozeMinutes;
          _volume = a.volume;
          _soundUri = a.soundUri;
          _soundLabel = a.soundLabel;
        });
      }
    }
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  Future<void> _captureCode() async {
    final String? captured = await context.push<String>('/scan');
    if (captured == null || captured.isEmpty) return;
    await StorageService.instance.saveScanCode(captured);
    if (!mounted) return;
    setState(() => _scanCode = captured);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Dismiss code captured.')),
    );
  }

  Future<void> _save() async {
    if (_scanCode == null || _scanCode!.isEmpty) {
      _toast('Scan a QR / barcode first — any physical code works.');
      return;
    }
    setState(() => _busy = true);
    final Set<int> days = _mode == AlarmRepeatMode.custom ? _days : <int>{};
    await ref.read(alarmControllerProvider.notifier).createOrUpdate(
          id: widget.alarmId,
          hour: _time.hour,
          minute: _time.minute,
          label: _labelCtrl.text.trim().isEmpty ? 'Alarm' : _labelCtrl.text.trim(),
          mode: _mode,
          repeatDays: days,
          vibrate: _vibrate,
          maxSnoozes: _maxSnoozes,
          snoozeMinutes: _snoozeMinutes,
          volume: _volume,
          soundUri: _soundUri,
          soundLabel: _soundLabel,
        );
    AppLogger.i('alarm saved');
    if (!mounted) return;
    setState(() => _busy = false);
    context.pop();
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pickTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _time,
    );
    if (picked != null) setState(() => _time = picked);
  }

  Future<void> _pickSound() async {
    final _SoundChoice? choice = await showModalBottomSheet<_SoundChoice>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.notifications_active_outlined),
              title: const Text('System default alarm'),
              subtitle: const Text('Your phone\'s built-in alarm tone'),
              onTap: () => Navigator.of(ctx).pop(_SoundChoice.systemDefault),
            ),
            ListTile(
              leading: const Icon(Icons.music_note_outlined),
              title: const Text('Pick from device ringtones'),
              subtitle: const Text('Choose from installed ringtones and alarms'),
              onTap: () => Navigator.of(ctx).pop(_SoundChoice.ringtone),
            ),
            ListTile(
              leading: const Icon(Icons.folder_open_outlined),
              title: const Text('Choose audio file from device'),
              subtitle: const Text('Pick any MP3, M4A, or WAV on your phone'),
              onTap: () => Navigator.of(ctx).pop(_SoundChoice.audioFile),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (choice == null) return;

    switch (choice) {
      case _SoundChoice.systemDefault:
        setState(() {
          _soundUri = null;
          _soundLabel = null;
        });
        return;
      case _SoundChoice.ringtone:
        final PickedSound? picked =
            await AlarmPlatformService.instance.pickSystemRingtone();
        if (picked == null || !mounted) return;
        setState(() {
          _soundUri = picked.uri;
          _soundLabel = picked.title;
        });
        return;
      case _SoundChoice.audioFile:
        final PickedSound? picked =
            await AlarmPlatformService.instance.pickAudioFile();
        if (picked == null || !mounted) return;
        setState(() {
          _soundUri = picked.uri;
          _soundLabel = picked.title;
        });
        return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.alarmId == null ? 'New alarm' : 'Edit alarm'),
        actions: <Widget>[
          if (widget.alarmId != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await ref.read(alarmControllerProvider.notifier).delete(widget.alarmId!);
                if (mounted) context.pop();
              },
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _TimePickerCard(time: _time, onTap: _pickTime),
            const SizedBox(height: 20),
            TextField(
              controller: _labelCtrl,
              decoration: const InputDecoration(
                labelText: 'Label',
                hintText: 'Wake up',
              ),
            ),
            const SizedBox(height: 20),
            const _SectionLabel('Repeat'),
            SegmentedButton<AlarmRepeatMode>(
              segments: const <ButtonSegment<AlarmRepeatMode>>[
                ButtonSegment<AlarmRepeatMode>(value: AlarmRepeatMode.once, label: Text('Once')),
                ButtonSegment<AlarmRepeatMode>(value: AlarmRepeatMode.daily, label: Text('Daily')),
                ButtonSegment<AlarmRepeatMode>(value: AlarmRepeatMode.custom, label: Text('Custom')),
              ],
              selected: <AlarmRepeatMode>{_mode},
              onSelectionChanged: (Set<AlarmRepeatMode> s) =>
                  setState(() => _mode = s.first),
            ),
            if (_mode == AlarmRepeatMode.custom) ...<Widget>[
              const SizedBox(height: 16),
              DaySelector(
                selected: _days,
                onChanged: (Set<int> s) => setState(() => _days = s),
              ),
            ],
            const SizedBox(height: 24),
            const _SectionLabel('Dismiss code'),
            _ScanCodeTile(
              code: _scanCode,
              onTap: _captureCode,
            ),
            const SizedBox(height: 6),
            const Text(
              'Scan any physical QR / barcode — a shampoo bottle, book, package, printed code — and keep it across the room. You\'ll have to scan the same one to stop the alarm.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: 24),
            const _SectionLabel('Behavior'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _vibrate,
              onChanged: (bool v) => setState(() => _vibrate = v),
              title: const Text('Vibrate'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Max snoozes'),
              subtitle: Text(
                _maxSnoozes == 0
                    ? 'Snooze disabled — must scan to stop'
                    : 'Tap snooze up to $_maxSnoozes times while ringing',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
              trailing: DropdownButton<int>(
                value: _maxSnoozes,
                onChanged: (int? v) => setState(() => _maxSnoozes = v ?? 3),
                items: <int>[0, 1, 2, 3, 5, 10]
                    .map((int i) => DropdownMenuItem<int>(
                          value: i,
                          child: Text('$i'),
                        ))
                    .toList(),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Snooze length'),
              subtitle: const Text(
                'How long between snooze and re-ringing',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
              trailing: DropdownButton<int>(
                value: _snoozeMinutes,
                onChanged: _maxSnoozes == 0
                    ? null
                    : (int? v) => setState(() => _snoozeMinutes = v ?? 5),
                items: <int>[1, 3, 5, 10, 15, 30]
                    .map((int i) => DropdownMenuItem<int>(
                          value: i,
                          child: Text('$i min'),
                        ))
                    .toList(),
              ),
            ),
            const SizedBox(height: 16),
            const _SectionLabel('Sound'),
            _SoundTile(
              label: _soundLabel,
              onTap: _pickSound,
            ),
            const SizedBox(height: 16),
            const Text('Volume'),
            Slider(
              value: _volume,
              onChanged: (double v) => setState(() => _volume = v),
              divisions: 10,
              label: '${(_volume * 100).round()}%',
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : _save,
                icon: _busy
                    ? const SizedBox(
                        width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.save_outlined),
                label: const Text('Save alarm'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _SoundChoice { systemDefault, ringtone, audioFile }

class _SoundTile extends StatelessWidget {
  const _SoundTile({required this.label, required this.onTap});
  final String? label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isDefault = label == null || label!.isEmpty;
    return Material(
      color: AppColors.cardDark,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.music_note_rounded, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Alarm sound',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isDefault ? 'System default alarm' : label!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Text(
                'Change',
                style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w600,
            )),
      );
}

class _TimePickerCard extends StatelessWidget {
  const _TimePickerCard({required this.time, required this.onTap});
  final TimeOfDay time;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final String label = time.format(context);
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 32),
        decoration: BoxDecoration(
          gradient: AppColors.primaryGradient,
          borderRadius: BorderRadius.circular(24),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 64,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: -2,
          ),
        ),
      ),
    );
  }
}

class _ScanCodeTile extends StatelessWidget {
  const _ScanCodeTile({required this.code, required this.onTap});
  final String? code;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool hasCode = code != null && code!.isNotEmpty;
    return Material(
      color: AppColors.cardDark,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: (hasCode ? AppColors.success : AppColors.primary)
                      .withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  hasCode ? Icons.check_rounded : Icons.qr_code_scanner_rounded,
                  color: hasCode ? AppColors.success : AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      hasCode ? 'Code captured' : 'Scan a code',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasCode ? _mask(code!) : 'Point at any QR / barcode',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                hasCode ? 'Rescan' : 'Scan',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _mask(String s) {
    if (s.length <= 6) return '••••${s.substring(s.length - 2)}';
    return '••••${s.substring(s.length - 4)}  (${s.length} chars)';
  }
}
