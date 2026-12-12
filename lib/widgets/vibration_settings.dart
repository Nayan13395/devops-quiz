import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/game_vibration_service.dart';

class VibrationSettings extends StatefulWidget {
  const VibrationSettings({super.key});

  @override
  State<VibrationSettings> createState() => _VibrationSettingsState();
}

class _VibrationSettingsState extends State<VibrationSettings> {
  bool _enabled = true;
  bool _loading = true;
  bool _saving = false;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final enabled = await GameVibrationService.isEnabled();
      if (mounted) setState(() => _enabled = enabled);
    } catch (error, stack) {
      debugPrint('Reading vibration preference failed: $error\n$stack');
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggle(bool enabled) async {
    if (_saving || _loading) return;
    setState(() => _saving = true);
    try {
      await GameVibrationService.setEnabled(enabled);
      if (mounted) setState(() => _enabled = enabled);
      if (enabled) await GameVibrationService.vibrateCorrectAnswer();
    } catch (error, stack) {
      debugPrint('Updating vibration preference failed: $error\n$stack');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.vibrationSettingError),
          ),
        );
        await _load();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile.adaptive(
          key: const ValueKey('settings-vibration'),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 6,
          ),
          secondary: Icon(
            _enabled ? Icons.vibration_rounded : Icons.phonelink_ring_rounded,
            size: 28,
          ),
          title: Text(
            l10n.vibration,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            _loadFailed
                ? l10n.vibrationSettingError
                : _loading || _saving
                ? l10n.vibrationSettingBusy
                : l10n.vibrationDescription,
          ),
          value: _enabled,
          onChanged: _loading || _saving || _loadFailed ? null : _toggle,
        ),
        if (_loadFailed) TextButton(onPressed: _load, child: Text(l10n.retry)),
      ],
    );
  }
}
