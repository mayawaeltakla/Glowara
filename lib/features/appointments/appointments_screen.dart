/// مواعيدي: قائمة المواعيد القادمة والسابقة، وشاشة موعد (عنوان، تاريخ، وقت، ملاحظة، تذكير).
library glowara.feature.appointments;

import 'package:glowara/core/theme/glow_domains.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/models/appointment_models.dart';
import 'package:glowara/core/repositories/appointment_repository.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/utils/date_utils.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;

String _when(BuildContext context, DateTime d) {
  final locale = AppState.of(context).locale;
  return '${formatShortDate(d, locale)} · ${DateFormat('h:mm a', locale).format(d)}';
}

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key, this.now});

  /// للاختبار فقط.
  final DateTime? now;

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  bool _didLoad = false;
  bool _loading = true;
  Object? _error;
  List<Appointment> _items = const <Appointment>[];

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didLoad) return;
    _didLoad = true;
    _load();
  }

  Future<void> _load() async {
    final state = AppState.of(context);
    try {
      final list = await AppointmentRepository(state.db).all(state.userId);
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  Future<void> _open(String id) async {
    await context.push('/appointments/item/$id');
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final now = _now;
    final upcoming = _items.where((a) => !a.when.isBefore(now)).toList();
    final past = _items.where((a) => a.when.isBefore(now)).toList().reversed.take(10).toList();
    return GlowPage(
      title: context.tr('apTitle'),
      fab: FloatingActionButton.extended(key: const Key('ap-add'), onPressed: () => _open('new'), icon: const Icon(Icons.add), label: Text(context.tr('apAdd'))),
      child: _error != null
          ? GlowErrorView(message: context.tr('apLoadError'), onRetry: _load)
          : ListView(
              children: <Widget>[
                if (_loading) const LinearProgressIndicator(minHeight: 2),
                if (kIsWeb) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(context.tr('apWebNote'), key: const Key('ap-web-note'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption, height: 1.6))),
                if (!_loading && _items.isEmpty) Text(context.tr('apEmpty'), key: const Key('ap-empty'), style: TextStyle(color: c.onSurfaceVariant, height: 1.7)),
                if (upcoming.isNotEmpty) Text(context.tr('apUpcoming'), style: const TextStyle(fontWeight: FontWeight.w700)),
                for (final a in upcoming) _card(a, c),
                if (past.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(context.tr('apPast'), style: TextStyle(color: c.onSurfaceVariant, fontWeight: FontWeight.w700)),
                  for (final a in past) _card(a, c),
                ],
                const SizedBox(height: 72),
              ],
            ),
    );
  }

  Widget _card(Appointment a, GlowColors c) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: GlowCard(
        key: Key('ap-card-${a.id}'),
        onTap: () => _open(a.id),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(a.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(_when(context, a.when), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption)),
                ],
              ),
            ),
            if (a.remindMinutes != null) Icon(Icons.notifications_active_outlined, color: c.primary, size: 18),
          ],
        ),
      ),
    );
  }
}

class AppointmentScreen extends StatefulWidget {
  const AppointmentScreen({super.key, required this.appointmentId, this.now, this.debugPickDate, this.debugPickTime});

  final String appointmentId;

  /// للاختبار فقط.
  final DateTime? now;
  final Future<DateTime?> Function(DateTime initial)? debugPickDate;
  final Future<TimeOfDay?> Function(TimeOfDay initial)? debugPickTime;

  @override
  State<AppointmentScreen> createState() => _AppointmentScreenState();
}

class _AppointmentScreenState extends State<AppointmentScreen> {
  final _title = TextEditingController();
  final _note = TextEditingController();
  late DateTime _date;
  late TimeOfDay _time;
  int? _remind;
  bool _didLoad = false;
  bool _loading = true;
  Appointment? _existing;
  String? _error;

  bool get _isNew => widget.appointmentId == 'new';
  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    final tomorrow = startOfDay(_now).add(const Duration(days: 1));
    _date = tomorrow;
    _time = const TimeOfDay(hour: 9, minute: 0);
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didLoad) return;
    _didLoad = true;
    _load();
  }

  Future<void> _load() async {
    if (_isNew) {
      setState(() => _loading = false);
      return;
    }
    final state = AppState.of(context);
    final a = await AppointmentRepository(state.db).byId(state.userId, widget.appointmentId);
    if (!mounted) return;
    setState(() {
      _existing = a;
      if (a != null) {
        _title.text = a.title;
        _note.text = a.note;
        _date = startOfDay(a.when);
        _time = TimeOfDay(hour: a.when.hour, minute: a.when.minute);
        _remind = a.remindMinutes;
      }
      _loading = false;
    });
  }

  DateTime get _whenValue => DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);

  Future<void> _pickDate() async {
    final hook = widget.debugPickDate;
    final d = hook != null
        ? await hook(_date)
        : await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(_now.year - 1), lastDate: DateTime(_now.year + 5));
    if (d != null && mounted) setState(() => _date = startOfDay(d));
  }

  Future<void> _pickTime() async {
    final hook = widget.debugPickTime;
    final t = hook != null ? await hook(_time) : await showTimePicker(context: context, initialTime: _time);
    if (t != null && mounted) setState(() => _time = t);
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      setState(() => _error = context.tr('apNeedTitle'));
      return;
    }
    final state = AppState.of(context);
    try {
      await AppointmentRepository(state.db).save(userId: state.userId, id: _existing?.id, title: _title.text, when: _whenValue, note: _note.text, remindMinutes: _remind);
    } on StateError {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('apTooMany'))));
      return;
    }
    await state.refreshReminders();
    if (mounted) context.pop();
  }

  Future<void> _delete() async {
    final state = AppState.of(context);
    final ok = await showConfirmDialog(context, title: context.tr('apDelete'), message: context.tr('apDeleteConfirm'));
    if (!ok || !mounted) return;
    await AppointmentRepository(state.db).delete(state.userId, widget.appointmentId);
    await state.refreshReminders();
    if (mounted) context.pop();
  }

  String _remindLabel(int m) => m == 0 ? context.tr('apRemind0') : context.tr('apRemind$m');

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final remindAt = _remind == null ? null : _whenValue.subtract(Duration(minutes: _remind!));
    final remindPassed = remindAt != null && !remindAt.isAfter(_now);
    return GlowPage(
      title: context.tr(_isNew ? 'apNew' : 'apEdit'),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: <Widget>[
                TextField(key: const Key('ap-title'), controller: _title, maxLength: kApptTitleMax, decoration: InputDecoration(labelText: context.tr('apWhat'), errorText: _error)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: <Widget>[
                    OutlinedButton.icon(key: const Key('ap-date'), onPressed: _pickDate, icon: const Icon(Icons.event_outlined, size: 18), label: Text(formatShortDate(_date, AppState.of(context).locale))),
                    OutlinedButton.icon(key: const Key('ap-time'), onPressed: _pickTime, icon: const Icon(Icons.schedule, size: 18), label: Text(_time.format(context))),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(key: const Key('ap-note'), controller: _note, minLines: 2, maxLines: 5, maxLength: kApptNoteMax, decoration: InputDecoration(labelText: context.tr('apNote'), alignLabelWithHint: true)),
                const SizedBox(height: 8),
                Text(context.tr('apReminder'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    ChoiceChip(key: const Key('ap-remind-none'), label: Text(context.tr('apRemindNone')), selected: _remind == null, onSelected: (_) => setState(() => _remind = null)),
                    for (final m in kApptReminderOptions)
                      ChoiceChip(key: Key('ap-remind-$m'), label: Text(_remindLabel(m)), selected: _remind == m, onSelected: (_) => setState(() => _remind = m)),
                  ],
                ),
                if (_remind != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.tr('apLockNote'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption, height: 1.5))),
                if (remindPassed) Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.tr('apRemindPassed'), key: const Key('ap-remind-passed'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption))),
                const SizedBox(height: 16),
                FilledButton(key: const Key('ap-save'), onPressed: _save, child: Text(context.tr('save'))),
                if (!_isNew) TextButton(key: const Key('ap-delete'), onPressed: _delete, child: Text(context.tr('apDelete'))),
                const SizedBox(height: 24),
              ],
            ),
    );
  }
}
