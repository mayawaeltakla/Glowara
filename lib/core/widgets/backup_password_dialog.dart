/// نافذة كلمة سر النسخة المشفّرة: إنشاء (مع تأكيد وتحذير) أو إدخال لفك التشفير.
library glowara.widgets.backup_password_dialog;

import 'package:glowara/core/theme/glow_domains.dart';
import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/security/backup_crypto.dart';

class BackupPasswordDialog extends StatefulWidget {
  const BackupPasswordDialog({super.key, required this.create});

  /// true: إنشاء كلمة سر جديدة (تأكيد + تحذير). false: إدخال كلمة سر موجودة.
  final bool create;

  @override
  State<BackupPasswordDialog> createState() => _BackupPasswordDialogState();
}

class _BackupPasswordDialogState extends State<BackupPasswordDialog> {
  final _pw = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pw.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    final pw = _pw.text;
    if (widget.create) {
      if (pw.length < BackupCrypto.minPasswordLength) {
        setState(() => _error = context.tr('bcTooShort'));
        return;
      }
      if (pw != _confirm.text) {
        setState(() => _error = context.tr('bcMismatch'));
        return;
      }
    } else if (pw.isEmpty) {
      setState(() => _error = context.tr('bcTooShort'));
      return;
    }
    Navigator.of(context).pop(pw);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.tr(widget.create ? 'bcCreateTitle' : 'bcEnterTitle')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (widget.create)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(context.tr('bcWarning'), key: const Key('bc-warning'), style: const TextStyle(fontSize: GlowType.caption, height: 1.6)),
              ),
            TextField(
              key: const Key('bc-password'),
              controller: _pw,
              autofocus: true,
              obscureText: true,
              decoration: InputDecoration(labelText: context.tr('bcPassword'), errorText: _error),
              onSubmitted: (_) => widget.create ? null : _submit(),
            ),
            if (widget.create) ...<Widget>[
              const SizedBox(height: 10),
              TextField(
                key: const Key('bc-confirm'),
                controller: _confirm,
                obscureText: true,
                decoration: InputDecoration(labelText: context.tr('bcConfirm')),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(key: const Key('bc-cancel'), onPressed: () => Navigator.of(context).pop(), child: Text(context.l10n.cancel)),
        FilledButton(key: const Key('bc-ok'), onPressed: _submit, child: Text(context.tr('bcContinue'))),
      ],
    );
  }
}
