import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/notification_service.dart';

class NotificationSettings extends StatefulWidget {
  const NotificationSettings({super.key});

  @override
  State<NotificationSettings> createState() => _NotificationSettingsState();
}

class _NotificationSettingsState extends State<NotificationSettings> {
  bool _enabled = true;
  bool _loading = true;
  bool _saving = false;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    if (NotificationService.isSupported) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final enabled = await NotificationService.instance.isEnabled();
      if (mounted) setState(() => _enabled = enabled);
    } catch (error) {
      debugPrint('Reading notification preference failed: $error');
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggle(bool enabled) async {
    if (_loading || _saving) return;
    setState(() => _saving = true);
    try {
      await NotificationService.instance.setEnabled(enabled);
      if (mounted) setState(() => _enabled = enabled);
    } catch (error) {
      debugPrint('Updating notification preference failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.notificationSettingError,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!NotificationService.isSupported) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile.adaptive(
          key: const ValueKey('settings-notifications'),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 6,
          ),
          secondary: _loading || _saving
              ? const SizedBox.square(
                  dimension: 28,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(
                  _enabled
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_off_outlined,
                  size: 28,
                ),
          title: Text(
            l10n.notificationSettingTitle,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            _loadFailed
                ? l10n.notificationSettingError
                : l10n.notificationSettingDescription,
          ),
          value: _enabled,
          onChanged: _loading || _saving || _loadFailed ? null : _toggle,
        ),
        if (_loadFailed) TextButton(onPressed: _load, child: Text(l10n.retry)),
      ],
    );
  }
}
