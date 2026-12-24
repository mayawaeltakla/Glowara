/// الإعدادات: الحساب، اللغة، الثيم، التذكيرات، الخصوصية والبيانات.
library glowara.feature.settings;

import 'dart:async';
import 'dart:convert';

import 'package:glowara/core/theme/glow_domains.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:glowara/core/db/local_database.dart' show ImportSourceMismatch;
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/repositories/settings_repository.dart';
import 'package:glowara/core/security/backup_crypto.dart';
import 'package:glowara/core/services/usage_counter.dart';
import 'package:glowara/core/services/widget_sync.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/utils/app_log.dart';
import 'package:glowara/core/widgets/backup_password_dialog.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _didLoad = false;
  int _bytes = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didLoad) {
      _didLoad = true;
      _loadSize();
    }
  }

  Future<void> _loadSize() async {
    final state = AppState.of(context);
    final bytes = await state.storageBytes();
    if (!mounted) return;
    setState(() => _bytes = bytes);
  }

  Future<void> _editName() async {
    final state = AppState.of(context);
    final controller = TextEditingController(text: state.user?.displayName ?? '');
    final l10n = context.l10n;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('displayName')),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: context.tr('displayName')),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    if (result != true || !mounted) {
      controller.dispose();
      return;
    }
    final name = controller.text.trim();
    controller.dispose();
    await state.updateDisplayName(name);
    if (mounted) setState(() {});
  }

  Future<void> _logout() async {
    final ok = await showConfirmDialog(
      context,
      title: context.tr('logoutConfirm'),
      confirmLabel: context.l10n.logout,
    );
    if (!ok || !mounted) return;
    final state = AppState.of(context);
    await state.logout();
    if (mounted) context.go('/');
  }

  Future<void> _deleteAccount() async {
    final ok = await showConfirmDialog(
      context,
      title: context.tr('deleteAccountConfirm'),
      message: context.tr('deleteAccountSub'),
    );
    if (!ok || !mounted) return;
    final state = AppState.of(context);
    await state.deleteAccount();
    if (mounted) context.go('/');
  }

  Future<void> _saveReminders(ReminderSettings value) async {
    final state = AppState.of(context);
    await state.setReminders(value);
    if (mounted) setState(() {});
  }

  Future<void> _saveDisplay(DisplaySettings value) async {
    final state = AppState.of(context);
    await state.setDisplay(value);
    if (mounted) setState(() {});
  }

  Future<void> _setPinFlow() async {
    final state = AppState.of(context);
    if (state.pinSet) {
      final current = await showDialog<String>(
        context: context,
        builder: (_) => const _PinDialog(titleKey: 'enterPin', confirm: false),
      );
      if (current == null || !mounted) return;
      final valid = await state.verifyPin(current);
      if (!valid) {
        final messageKey = await state.pinFailureMessageKey();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.tr(messageKey))),
          );
        }
        return;
      }
    }
    if (!mounted) return;
    final pin = await showDialog<String>(
      context: context,
      builder: (_) => const _PinDialog(titleKey: 'setPin', confirm: true),
    );
    if (pin == null || !mounted) return;
    await state.setPin(pin);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('pinEnabled'))),
      );
      setState(() {});
    }
  }

  Future<void> _toggleAppLock(bool value) async {
    final state = AppState.of(context);
    if (value && !state.pinSet) {
      await _setPinFlow();
      if (!mounted || !state.pinSet) return;
    }
    await state.setAppLock(value);
    if (mounted) setState(() {});
  }

  Future<void> _removePin() async {
    final state = AppState.of(context);
    final current = await showDialog<String>(
      context: context,
      builder: (_) => const _PinDialog(titleKey: 'enterPin', confirm: false),
    );
    if (current == null || !mounted) return;
    final valid = await state.verifyPin(current);
    if (!valid) {
      final messageKey = await state.pinFailureMessageKey();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr(messageKey))),
        );
      }
      return;
    }
    await state.removePin();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('pinDisabled'))),
      );
      setState(() {});
    }
  }

  /// يشارك النسخة الاحتياطية كملف JSON (حفظ في الملفات أو Drive أو إرسال لنفسك).
  Future<void> _exportFile() async {
    final state = AppState.of(context);
    try {
      final data = await state.exportData();
      final stamp = DateTime.now().toIso8601String().substring(0, 10);
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[
            XFile.fromData(
              Uint8List.fromList(utf8.encode(data)),
              mimeType: 'application/json',
              name: 'glowara-backup-$stamp.json',
            ),
          ],
          fileNameOverrides: <String>['glowara-backup-$stamp.json'],
          subject: 'Glowara backup',
        ),
      );
      await state.settings.set('last_export_at', DateTime.now().toIso8601String());
    } catch (e, st) {
      logError('Settings.exportFile', e, st);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('exportFileError'))),
      );
    }
  }

  /// يشارك نسخة مشفّرة بكلمة سر كملف. كلمة السر لا تُخزَّن في أي مكان.
  Future<void> _exportEncrypted() async {
    final state = AppState.of(context);
    final password = await showDialog<String>(context: context, builder: (_) => const BackupPasswordDialog(create: true));
    if (password == null || !mounted) return;
    final navigator = Navigator.of(context, rootNavigator: true);
    final working = context.tr('bcWorking');
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(content: Row(children: <Widget>[const CircularProgressIndicator(), const SizedBox(width: 16), Expanded(child: Text(working))])),
      ),
    ));
    try {
      final data = await state.exportData();
      final envelope = await BackupCrypto.encrypt(data, password);
      navigator.pop();
      final stamp = DateTime.now().toIso8601String().substring(0, 10);
      final name = 'glowara-encrypted-backup-$stamp.json';
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile.fromData(Uint8List.fromList(utf8.encode(envelope)), mimeType: 'application/json', name: name)],
          fileNameOverrides: <String>[name],
          subject: 'Glowara encrypted backup',
        ),
      );
      await state.settings.set('last_export_at', DateTime.now().toIso8601String());
    } catch (e, st) {
      logError('Settings.exportEncrypted', e, st);
      if (navigator.canPop()) navigator.pop();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('bcExportError'))));
    }
  }

  Future<void> _exportData() async {
    final state = AppState.of(context);
    final data = await state.exportData();
    await Clipboard.setData(ClipboardData(text: data));
    await state.settings.set('last_export_at', DateTime.now().toIso8601String());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.tr('copied'))),
    );
  }

  Future<void> _importData() async {
    final state = AppState.of(context);
    final controller = TextEditingController();
    final l10n = context.l10n;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(context.tr('importData')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                context.tr('importHint'),
                style: const TextStyle(fontSize: GlowType.caption),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: controller,
                maxLines: 6,
                decoration: const InputDecoration(hintText: '{ ... }'),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: () async {
                    final picked = await FilePicker.platform.pickFiles(withData: true);
                    final bytes = picked?.files.single.bytes;
                    if (bytes != null) {
                      setDialogState(() => controller.text = utf8.decode(bytes));
                    }
                  },
                  icon: const Icon(Icons.folder_open, size: 16),
                  label: Text(context.tr('pickBackupFile')),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: () async {
                    final data = await Clipboard.getData('text/plain');
                    if (data?.text != null) {
                      setDialogState(() => controller.text = data!.text!);
                    }
                  },
                  icon: const Icon(Icons.paste, size: 16),
                  label: Text(context.tr('paste')),
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(context.tr('import')),
            ),
          ],
        ),
      ),
    );
    if (result != true || !mounted) {
      controller.dispose();
      return;
    }
    var source = controller.text;
    controller.dispose();
    if (BackupCrypto.isEncrypted(source)) {
      final password = await showDialog<String>(context: context, builder: (_) => const BackupPasswordDialog(create: false));
      if (password == null || !mounted) return;
      final navigator = Navigator.of(context, rootNavigator: true);
      final working = context.tr('bcWorkingOpen');
      unawaited(showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PopScope(
          canPop: false,
          child: AlertDialog(content: Row(children: <Widget>[const CircularProgressIndicator(), const SizedBox(width: 16), Expanded(child: Text(working))])),
        ),
      ));
      try {
        source = await BackupCrypto.decrypt(source, password);
        navigator.pop();
      } on BackupWrongPassword {
        navigator.pop();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('bcWrongPassword'))));
        return;
      } catch (e, st) {
        logError('Settings.decryptBackup', e, st);
        navigator.pop();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('importError'))));
        return;
      }
    }
    await _runImport(state, source);
  }

  /// ينفّذ الاستيراد. إن كانت النسخة من حساب آخر أو مصدرها مجهول يُطلب تأكيد
  /// صريح؛ الرفض لا يغيّر أي بيانات.
  Future<void> _runImport(AppState state, String source, {bool confirmed = false}) async {
    try {
      await state.importData(source, confirmedDifferentSource: confirmed);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('importSuccess'))),
      );
      _loadSize();
    } on ImportSourceMismatch catch (mismatch) {
      if (confirmed || !mounted) return;
      final ok = await showConfirmDialog(
        context,
        title: context.tr('importMismatchTitle'),
        message: context.tr(
          mismatch.unknownSource ? 'importMismatchUnknown' : 'importMismatchDifferent',
        ),
      );
      if (!ok || !mounted) return;
      await _runImport(state, source, confirmed: true);
    } catch (e, st) {
      logError('Settings.importData', e, st);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('importError'))),
      );
    }
  }

  Future<void> _clearData() async {
    final ok = await showConfirmDialog(
      context,
      title: context.tr('clearData'),
      message: context.tr('clearDataConfirm'),
    );
    if (!ok || !mounted) return;
    final state = AppState.of(context);
    await state.clearAllData();
    if (mounted) context.go('/');
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) {
      return '${kb.toStringAsFixed(1)} ${context.tr('storageUnitKB')}';
    }
    final mb = kb / 1024;
    return '${mb.toStringAsFixed(1)} ${context.tr('storageUnitMB')}';
  }

  String _paletteName(BuildContext context, String id) {
    switch (id) {
      case 'serene':
        return context.tr('themeSerene');
      case 'lilac':
        return context.tr('themeLilac');
      case 'sand':
        return context.tr('themeSand');
      default:
        return context.tr('themeRose');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.glowColors;
    final state = AppState.of(context);
    final reminders = state.reminders;
    final display = state.display;

    return GlowPage(
      title: l10n.settings,
      actions: <Widget>[
        IconButton(onPressed: _loadSize, icon: const Icon(Icons.refresh)),
      ],
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: <Widget>[
          _Section(
            title: context.tr('account'),
            children: <Widget>[
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: c.primaryContainer,
                  child: Text(
                    (state.user?.displayName?.trim().isNotEmpty ?? false)
                        ? state.user!.displayName!.trim().substring(0, 1)
                        : 'G',
                    style: TextStyle(color: c.primary, fontWeight: FontWeight.bold),
                  ),
                ),
                title: Text(state.user?.displayName ?? l10n.name),
                subtitle: Text(state.user?.email ?? ''),
                trailing: IconButton(
                  onPressed: _editName,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Text(
                  context.tr('accountLocalNote'),
                  style: TextStyle(fontSize: GlowType.micro, color: c.onSurfaceVariant, height: 1.5),
                ),
              ),
              ListTile(
                leading: Icon(Icons.logout, color: c.onSurfaceVariant),
                title: Text(l10n.logout),
                onTap: _logout,
              ),
            ],
          ),
          const SizedBox(height: 14),
          _Section(
            title: context.tr('languageSection'),
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.all(14),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<String>(
                    segments: <ButtonSegment<String>>[
                      ButtonSegment<String>(value: 'ar', label: Text(l10n.arabic)),
                      ButtonSegment<String>(value: 'en', label: Text(l10n.english)),
                    ],
                    selected: <String>{state.locale},
                    onSelectionChanged: (value) async {
                      await state.setLocale(value.first);
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _Section(
            title: context.tr('themeSection'),
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.all(14),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    segments: <ButtonSegment<ThemeMode>>[
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.light,
                        icon: const Icon(Icons.light_mode, size: 16),
                        label: Text(l10n.light),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.dark,
                        icon: const Icon(Icons.dark_mode, size: 16),
                        label: Text(l10n.dark),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.system,
                        icon: const Icon(Icons.phone_android, size: 16),
                        label: Text(l10n.system),
                      ),
                    ],
                    selected: <ThemeMode>{state.themeMode},
                    onSelectionChanged: (value) async {
                      await state.setTheme(state.themeId, value.first);
                    },
                  ),
                ),
              ),
              ...AppThemes.ids().map((id) {
                final palette = AppThemes.palette(id);
                final selected = state.themeId == id;
                return ListTile(
                  leading: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: palette.light.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: palette.light.gold, width: 2),
                    ),
                  ),
                  title: Text(_paletteName(context, id)),
                  trailing: selected
                      ? Icon(Icons.check_circle, color: c.primary, size: 20)
                      : Icon(Icons.circle_outlined, color: c.onSurfaceVariant, size: 20),
                  onTap: () async {
                    await state.setTheme(id, state.themeMode);
                  },
                );
              }),
            ],
          ),
          const SizedBox(height: 14),
          _Section(
            title: context.tr('remindersTitle'),
            children: <Widget>[
              SwitchListTile(
                value: reminders.waterEnabled,
                onChanged: (value) => _saveReminders(reminders.copyWith(waterEnabled: value)),
                title: Text(context.tr('waterReminder')),
                subtitle: Text(
                  context.tr('waterReminderSub'),
                  style: TextStyle(fontSize: GlowType.micro, color: c.onSurfaceVariant),
                ),
              ),
              SwitchListTile(
                value: reminders.prayerNotifyEnabled,
                onChanged: (v) => _saveReminders(reminders.copyWith(prayerNotifyEnabled: v)),
                title: Text(context.tr('remPrayer')),
                subtitle: Text(
                  context.tr('remPrayerSub'),
                  style: TextStyle(fontSize: GlowType.micro, color: c.onSurfaceVariant),
                ),
              ),
              _ReminderHourRow(
                title: context.tr('remMorning'),
                enabled: reminders.morningAdhkarEnabled,
                hour: reminders.morningAdhkarHour,
                onEnabled: (v) => _saveReminders(reminders.copyWith(morningAdhkarEnabled: v)),
                onHour: (v) => _saveReminders(reminders.copyWith(morningAdhkarHour: v)),
              ),
              _ReminderHourRow(
                title: context.tr('remEvening'),
                enabled: reminders.eveningAdhkarEnabled,
                hour: reminders.eveningAdhkarHour,
                onEnabled: (v) => _saveReminders(reminders.copyWith(eveningAdhkarEnabled: v)),
                onHour: (v) => _saveReminders(reminders.copyWith(eveningAdhkarHour: v)),
              ),
              _ReminderHourRow(
                title: context.tr('remDua'),
                enabled: reminders.duaEnabled,
                hour: reminders.duaHour,
                onEnabled: (v) => _saveReminders(reminders.copyWith(duaEnabled: v)),
                onHour: (v) => _saveReminders(reminders.copyWith(duaHour: v)),
              ),
              SwitchListTile(
                value: reminders.quietHoursEnabled,
                onChanged: (value) => _saveReminders(reminders.copyWith(quietHoursEnabled: value)),
                title: Text(context.tr('quietHours')),
              ),
              if (reminders.quietHoursEnabled)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: reminders.quietStartHour,
                          decoration: InputDecoration(labelText: context.tr('quietFrom')),
                          items: List<int>.generate(24, (i) => i).map((hour) {
                            return DropdownMenuItem<int>(value: hour, child: Text('$hour:00'));
                          }).toList(),
                          onChanged: (value) {
                            if (value != null) {
                              _saveReminders(reminders.copyWith(quietStartHour: value));
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: reminders.quietEndHour,
                          decoration: InputDecoration(labelText: context.tr('quietTo')),
                          items: List<int>.generate(24, (i) => i).map((hour) {
                            return DropdownMenuItem<int>(value: hour, child: Text('$hour:00'));
                          }).toList(),
                          onChanged: (value) {
                            if (value != null) {
                              _saveReminders(reminders.copyWith(quietEndHour: value));
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Text(
                  context.tr('reminderNote'),
                  style: TextStyle(fontSize: GlowType.micro, color: c.onSurfaceVariant, height: 1.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _Section(
            title: context.tr('displayPrefs'),
            children: <Widget>[
              SwitchListTile(
                value: display.showMotivation,
                onChanged: (value) => _saveDisplay(display.copyWith(showMotivation: value)),
                title: Text(context.tr('showMotivation')),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _Section(
            title: context.tr('privacySection'),
            children: <Widget>[
              ListTile(
                leading: Icon(Icons.lock_outline, color: c.primary),
                title: Text(state.pinSet ? context.tr('pinStatusOn') : context.tr('pinStatusOff')),
                subtitle: Text(
                  context.tr('journalPrivateHint'),
                  style: TextStyle(fontSize: GlowType.micro, color: c.onSurfaceVariant),
                ),
                trailing: TextButton(
                  onPressed: _setPinFlow,
                  child: Text(state.pinSet ? context.tr('changePin') : context.tr('setPin')),
                ),
              ),
              SwitchListTile(
                key: const Key('applock-switch'),
                secondary: Icon(Icons.phonelink_lock_outlined, color: c.primary),
                value: state.appLockEnabled,
                onChanged: _toggleAppLock,
                title: Text(context.tr('alSwitch')),
                subtitle: Text(
                  context.tr('alHint'),
                  style: TextStyle(fontSize: GlowType.micro, color: c.onSurfaceVariant, height: 1.5),
                ),
              ),
              if (state.pinSet)
                ListTile(
                  leading: Icon(Icons.lock_open, color: c.onSurfaceVariant),
                  title: Text(context.tr('removePin')),
                  onTap: _removePin,
                ),
            ],
          ),
          const SizedBox(height: 14),
          const _UsageSection(),
          const _WidgetSection(),
          _Section(
            title: context.tr('dataPrivacy'),
            children: <Widget>[
              ListTile(
                leading: Icon(Icons.save_alt, color: c.primary),
                title: Text(context.tr('exportFile')),
                subtitle: Text(
                  context.tr('exportFileHint'),
                  style: TextStyle(fontSize: GlowType.micro, color: c.onSurfaceVariant),
                ),
                onTap: _exportFile,
              ),
              ListTile(
                key: const Key('bc-export'),
                leading: Icon(Icons.enhanced_encryption_outlined, color: c.primary),
                title: Text(context.tr('bcExport')),
                subtitle: Text(
                  context.tr('bcExportHint'),
                  style: TextStyle(fontSize: GlowType.micro, color: c.onSurfaceVariant),
                ),
                onTap: _exportEncrypted,
              ),
              ListTile(
                leading: Icon(Icons.download_outlined, color: c.primary),
                title: Text(context.tr('exportData')),
                subtitle: Text(
                  context.tr('exportHint'),
                  style: TextStyle(fontSize: GlowType.micro, color: c.onSurfaceVariant),
                ),
                onTap: _exportData,
              ),
              ListTile(
                leading: Icon(Icons.upload_outlined, color: c.primary),
                title: Text(context.tr('importData')),
                onTap: _importData,
              ),
              ListTile(
                leading: Icon(Icons.storage_outlined, color: c.onSurfaceVariant),
                title: Text(context.tr('storageSize')),
                trailing: Text(_formatBytes(_bytes)),
                onTap: _loadSize,
              ),
              ListTile(
                leading: Icon(Icons.delete_forever, color: c.danger),
                title: Text(context.tr('clearData'), style: TextStyle(color: c.danger)),
                onTap: _clearData,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(
                  '${context.tr('syncNote')}\n${context.tr('notificationsNote')}',
                  style: TextStyle(fontSize: GlowType.micro, color: c.onSurfaceVariant, height: 1.6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _Section(
            title: context.tr('dangerZone'),
            children: <Widget>[
              ListTile(
                leading: Icon(Icons.person_remove, color: c.danger),
                title: Text(
                  context.l10n.deleteAccount,
                  style: TextStyle(color: c.danger),
                ),
                subtitle: Text(
                  context.tr('deleteAccountSub'),
                  style: TextStyle(fontSize: GlowType.micro, color: c.onSurfaceVariant),
                ),
                onTap: _deleteAccount,
              ),
            ],
          ),
          const SizedBox(height: 14),
          _Section(
            title: context.tr('aboutTitle'),
            children: <Widget>[
              ListTile(
                leading: Icon(Icons.info_outline, color: c.primary),
                title: Text(l10n.appTitle),
                subtitle: Text('${l10n.version} 1.0.0'),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(
                  context.tr('madeWith'),
                  style: TextStyle(fontSize: GlowType.caption, color: c.onSurfaceVariant, height: 1.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: 6, right: 4, left: 4),
          child: Text(
            title,
            style: TextStyle(
              fontSize: GlowType.caption,
              fontWeight: FontWeight.w700,
              color: c.onSurfaceVariant,
              letterSpacing: 0.3,
            ),
          ),
        ),
        GlowCard(
          padding: EdgeInsets.zero,
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _PinDialog extends StatefulWidget {
  const _PinDialog({required this.titleKey, required this.confirm});

  final String titleKey;
  final bool confirm;

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _pin = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _save() {
    final pin = _pin.text.trim();
    if (pin.length < 4) {
      setState(() => _error = context.tr('pinLengthError'));
      return;
    }
    if (widget.confirm && pin != _confirm.text.trim()) {
      setState(() => _error = context.tr('pinMismatch'));
      return;
    }
    Navigator.of(context).pop(pin);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(context.tr(widget.titleKey)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TextField(
            controller: _pin,
            autofocus: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: context.tr('enterPin'), errorText: _error),
          ),
          if (widget.confirm) ...<Widget>[
            const SizedBox(height: 10),
            TextField(
              controller: _confirm,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l10n.confirmPassword),
            ),
          ],
        ],
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(context).pop(null), child: Text(l10n.cancel)),
        FilledButton(onPressed: _save, child: Text(l10n.save)),
      ],
    );
  }
}


/// مفتاح تفعيل تذكير مع اختيار الساعة.
class _ReminderHourRow extends StatelessWidget {
  const _ReminderHourRow({
    required this.title,
    required this.enabled,
    required this.hour,
    required this.onEnabled,
    required this.onHour,
  });

  final String title;
  final bool enabled;
  final int hour;
  final ValueChanged<bool> onEnabled;
  final ValueChanged<int> onHour;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        SwitchListTile(
          value: enabled,
          onChanged: onEnabled,
          title: Text(title),
        ),
        if (enabled)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: DropdownButtonFormField<int>(
              initialValue: hour,
              decoration: InputDecoration(labelText: context.tr('remHour')),
              items: List<int>.generate(24, (i) => i).map((h) {
                return DropdownMenuItem<int>(value: h, child: Text('$h:00'));
              }).toList(),
              onChanged: (value) {
                if (value != null) onHour(value);
              },
            ),
          ),
      ],
    );
  }
}

/// قسم العدّ المجهول في الإعدادات: لا يظهر إن لم يُبنَ التطبيق بعنوان جامع.
class _UsageSection extends StatefulWidget {
  const _UsageSection();

  @override
  State<_UsageSection> createState() => _UsageSectionState();
}

class _UsageSectionState extends State<_UsageSection> {
  bool _loaded = false;
  bool _on = false;
  late UsageCounter _counter;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _counter = UsageCounter(settings: AppState.of(context).settings);
    if (_counter.configured) {
      _counter.consent().then((c) {
        if (mounted) setState(() => _on = c == UsageConsent.granted);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || !_counter.configured) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: _Section(
        title: context.tr('ucSettingsTitle'),
        children: <Widget>[
          SwitchListTile(
            key: const Key('usage-switch'),
            value: _on,
            title: Text(context.tr('ucSettingsTitle')),
            subtitle: Text(context.tr('ucSettingsSub'), style: const TextStyle(fontSize: GlowType.micro)),
            onChanged: (v) async {
              setState(() => _on = v);
              await _counter.setConsent(v);
            },
          ),
        ],
      ),
    );
  }
}


/// قسم ودجت الشاشة الرئيسية: يظهر فقط في بناء أندرويد الذي يحمل الودجت.
class _WidgetSection extends StatefulWidget {
  const _WidgetSection();

  @override
  State<_WidgetSection> createState() => _WidgetSectionState();
}

class _WidgetSectionState extends State<_WidgetSection> {
  bool _loaded = false;
  bool _on = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded || !WidgetSync.platformSupported) return;
    _loaded = true;
    final state = AppState.of(context);
    WidgetSync(settings: state.settings, db: state.db).enabled(state.userId).then((v) {
      if (mounted) setState(() => _on = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!WidgetSync.platformSupported) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: _Section(
        title: context.tr('wgTitle'),
        children: <Widget>[
          SwitchListTile(
            key: const Key('widget-switch'),
            value: _on,
            title: Text(context.tr('wgTitle')),
            subtitle: Text(context.tr('wgSub'), style: const TextStyle(fontSize: GlowType.micro)),
            onChanged: (v) async {
              final state = AppState.of(context);
              setState(() => _on = v);
              await WidgetSync(settings: state.settings, db: state.db).setEnabled(state.userId, v, state.locale);
            },
          ),
        ],
      ),
    );
  }
}
