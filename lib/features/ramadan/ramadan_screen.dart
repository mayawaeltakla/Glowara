/// رمضان وقضاء الصيام: حالة رمضان، تسجيل اليوم، القضاء، وحاسبة الختمة.
/// متابعة هادئة بلا نسب ولا سلاسل ولا أحكام شرعية.
library glowara.feature.ramadan;

import 'package:glowara/core/theme/glow_domains.dart';
import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/models/fasting_models.dart';
import 'package:glowara/core/repositories/fasting_repository.dart';
import 'package:glowara/core/services/prayer_service.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/utils/date_utils.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';
import 'package:intl/intl.dart' show DateFormat;

class RamadanScreen extends StatefulWidget {
  const RamadanScreen({super.key, this.now, this.debugPickDate});

  /// للاختبار فقط.
  final DateTime? now;
  final Future<DateTime?> Function(DateTime initial)? debugPickDate;

  @override
  State<RamadanScreen> createState() => _RamadanScreenState();
}

class _RamadanScreenState extends State<RamadanScreen> {
  bool _didLoad = false;
  bool _loading = true;
  Object? _error;
  late DateTime _today;
  late RamadanInfo _info;
  String? _todayKind;
  int _base = 0;
  int _remaining = 0;
  int _madeUp = 0;
  PrayerDay? _prayer;
  int _khatmaDays = 30;

  @override
  void initState() {
    super.initState();
    _today = startOfDay(widget.now ?? DateTime.now());
    _info = ramadanInfo(_today);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didLoad) return;
    _didLoad = true;
    _load();
  }

  Future<void> _load() async {
    final state = AppState.of(context);
    final repo = FastingRepository(state.db);
    try {
      final today = await repo.forDay(state.userId, _today);
      final base = await repo.base(state.userId);
      final days = await repo.all(state.userId);
      final remaining = await repo.remaining(state.userId);
      final city = await state.settings.get<String>('prayer_city');
      final method = await state.settings.get<String>('prayer_method');
      final madhab = await state.settings.get<String>('prayer_madhab');
      PrayerDay? prayer;
      try {
        prayer = computePrayerDay(
          city: prayerCityById(city),
          method: kPrayerMethods.containsKey(method) ? method! : kDefaultPrayerMethod,
          hanafi: madhab == 'hanafi',
          date: _today,
        );
      } catch (_) {
        prayer = null;
      }
      if (!mounted) return;
      setState(() {
        _todayKind = today?.kind;
        _base = base;
        _remaining = remaining;
        _madeUp = days.where((d) => d.kind == 'qada').length;
        _prayer = prayer;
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

  Future<void> _setToday(String kind) async {
    final state = AppState.of(context);
    final next = _todayKind == kind ? null : kind;
    await FastingRepository(state.db).setDay(state.userId, _today, next);
    await _load();
  }

  Future<void> _changeBase(int delta) async {
    final state = AppState.of(context);
    await FastingRepository(state.db).setBase(state.userId, _base + delta);
    await _load();
  }

  Future<void> _logQada({required bool pick}) async {
    final state = AppState.of(context);
    var day = _today;
    if (pick) {
      final hook = widget.debugPickDate;
      final picked = hook != null
          ? await hook(_today)
          : await showDatePicker(context: context, initialDate: _today, firstDate: DateTime(_today.year - 2), lastDate: _today);
      if (picked == null || !mounted) return;
      day = startOfDay(picked);
    }
    final repo = FastingRepository(state.db);
    final existing = await repo.forDay(state.userId, day);
    // يوم من رمضان مسجّل (صمتُ/لم أصم) لا يُستبدل بقضاء.
    if (existing != null && existing.kind != 'qada') return;
    await repo.setDay(state.userId, day, existing?.kind == 'qada' ? null : 'qada');
    await _load();
  }

  String _time(DateTime t) => DateFormat('h:mm a', AppState.of(context).locale).format(t);

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    return GlowPage(
      title: context.tr('rqTitle'),
      child: _error != null
          ? GlowErrorView(message: context.tr('rqLoadError'), onRetry: _load)
          : ListView(
              children: <Widget>[
                if (_loading) const LinearProgressIndicator(minHeight: 2),
                _statusCard(c),
                const SizedBox(height: 12),
                if (_info.isRamadan) ...<Widget>[_todayCard(c), const SizedBox(height: 12)],
                _qadaCard(c),
                const SizedBox(height: 12),
                _khatmaCard(c),
                const SizedBox(height: 12),
                Text(context.tr('rqNote'), key: const Key('rq-note'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption, height: 1.6)),
                const SizedBox(height: 24),
              ],
            ),
    );
  }

  Widget _statusCard(GlowColors c) {
    return GlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            _info.isRamadan
                ? context.tr('rqDayOf').replaceAll('{n}', '${_info.dayOfRamadan}')
                : context.tr('rqUntil').replaceAll('{n}', '${_info.daysUntil}'),
            key: const Key('rq-status'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(context.tr('rqApprox'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption, height: 1.6)),
        ],
      ),
    );
  }

  Widget _todayCard(GlowColors c) {
    return GlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(context.tr('rqToday'), style: const TextStyle(fontWeight: FontWeight.w700)),
          if (_prayer != null) ...<Widget>[
            const SizedBox(height: 6),
            Text('${context.tr('rqImsak')}: ${_time(_prayer!.fajr)}', key: const Key('rq-imsak')),
            Text('${context.tr('rqIftar')}: ${_time(_prayer!.maghrib)}', key: const Key('rq-iftar')),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              ChoiceChip(key: const Key('rq-fasted'), label: Text(context.tr('rqFasted')), selected: _todayKind == 'fasted', onSelected: (_) => _setToday('fasted')),
              ChoiceChip(key: const Key('rq-missed'), label: Text(context.tr('rqMissed')), selected: _todayKind == 'missed', onSelected: (_) => _setToday('missed')),
            ],
          ),
          if (_todayKind == 'missed')
            Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.tr('rqMissedHint'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption))),
        ],
      ),
    );
  }

  Widget _qadaCard(GlowColors c) {
    return GlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(context.tr('rqQada'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(
            _remaining > 0 ? context.tr('rqRemaining').replaceAll('{n}', '$_remaining') : context.tr('rqNoneOwed'),
            key: const Key('rq-remaining'),
            style: const TextStyle(fontSize: 16),
          ),
          if (_madeUp > 0) Text(context.tr('rqMadeUp').replaceAll('{n}', '$_madeUp'), key: const Key('rq-madeup'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption)),
          const SizedBox(height: 10),
          Text(context.tr('rqBaseLabel'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption)),
          Row(
            children: <Widget>[
              IconButton(key: const Key('rq-base-dec'), icon: const Icon(Icons.remove_circle_outline), onPressed: _base > 0 ? () => _changeBase(-1) : null),
              Text('$_base', key: const Key('rq-base'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              IconButton(key: const Key('rq-base-inc'), icon: const Icon(Icons.add_circle_outline), onPressed: _base < kOwedBaseMax ? () => _changeBase(1) : null),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              FilledButton.tonal(key: const Key('rq-qada-today'), onPressed: () => _logQada(pick: false), child: Text(context.tr('rqQadaToday'))),
              TextButton(key: const Key('rq-qada-pick'), onPressed: () => _logQada(pick: true), child: Text(context.tr('rqQadaPick'))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _khatmaCard(GlowColors c) {
    return GlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(context.tr('rqKhatma'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final d in kKhatmaDays)
                ChoiceChip(
                  key: Key('rq-kh-$d'),
                  label: Text(context.tr('rqDaysN').replaceAll('{n}', '$d')),
                  selected: _khatmaDays == d,
                  onSelected: (_) => setState(() => _khatmaDays = d),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(context.tr('rqPagesPerDay').replaceAll('{n}', '${khatmaPagesPerDay(_khatmaDays)}'), key: const Key('rq-pages'), style: const TextStyle(fontSize: 16)),
          Text(context.tr('rqKhatmaNote'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption, height: 1.6)),
        ],
      ),
    );
  }
}
