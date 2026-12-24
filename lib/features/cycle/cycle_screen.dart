/// دورتي: تسجيل يومي خاص وتقدير تقريبي، ووضع الحمل.
/// لا تقرأ أي ميزة أخرى هذه البيانات، ولا تذهب إلى أي مكان خارج الجهاز.
library glowara.feature.cycle;

import 'package:glowara/core/theme/glow_domains.dart';
import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/models/cycle_models.dart';
import 'package:glowara/core/repositories/cycle_repository.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/utils/date_utils.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';

class CycleScreen extends StatefulWidget {
  const CycleScreen({super.key, this.now, this.debugPickDate});

  /// للاختبار فقط.
  final DateTime? now;
  final Future<DateTime?> Function(DateTime initial)? debugPickDate;

  @override
  State<CycleScreen> createState() => _CycleScreenState();
}

class _CycleScreenState extends State<CycleScreen> {
  bool _didLoad = false;
  bool _loading = true;
  Object? _error;
  late DateTime _today;
  late DateTime _day;
  bool _period = false;
  String? _flow;
  Set<String> _symptoms = <String>{};
  CycleSummary? _summary;
  PregnancyRecord? _pregnancy;

  @override
  void initState() {
    super.initState();
    _today = startOfDay(widget.now ?? DateTime.now());
    _day = _today;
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
    final repo = CycleRepository(state.db);
    try {
      final d = await repo.forDay(state.userId, _day);
      final s = await repo.summary(state.userId, _today);
      final p = await repo.pregnancy(state.userId);
      if (!mounted) return;
      setState(() {
        _period = d?.period ?? false;
        _flow = d?.flow;
        _symptoms = Set<String>.of(d?.symptoms ?? const <String>{});
        _summary = s;
        _pregnancy = p;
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

  Future<void> _save() async {
    final state = AppState.of(context);
    final repo = CycleRepository(state.db);
    await repo.setDay(userId: state.userId, day: _day, period: _period, flow: _flow, symptoms: _symptoms);
    final s = await repo.summary(state.userId, _today);
    if (mounted) setState(() => _summary = s);
  }

  Future<DateTime?> _pick(DateTime initial, {DateTime? last}) {
    final hook = widget.debugPickDate;
    if (hook != null) return hook(initial);
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(_today.year - 2),
      lastDate: last ?? _today,
    );
  }

  Future<void> _pickDay() async {
    final d = await _pick(_day);
    if (d == null || !mounted) return;
    setState(() {
      _day = startOfDay(d);
      _loading = true;
    });
    await _load();
  }

  Future<void> _setLmp() async {
    final state = AppState.of(context);
    final d = await _pick(_pregnancy == null ? _today : DateTime.parse(_pregnancy!.lmp));
    if (d == null || !mounted) return;
    await CycleRepository(state.db).setPregnancy(state.userId, startOfDay(d));
    if (mounted) await _load();
  }

  Future<void> _clearPregnancy() async {
    final state = AppState.of(context);
    await CycleRepository(state.db).clearPregnancy(state.userId);
    if (mounted) await _load();
  }

  String _fmt(DateTime d) => formatShortDate(d, AppState.of(context).locale);

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    return GlowPage(
      title: context.tr('cyTitle'),
      child: _error != null
          ? GlowErrorView(message: context.tr('cyLoadError'), onRetry: _load)
          : ListView(
              children: <Widget>[
                if (_loading) const LinearProgressIndicator(minHeight: 2),
                Text(context.tr('cyPrivacy'), key: const Key('cy-privacy'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption, height: 1.6)),
                const SizedBox(height: 12),
                _dayCard(c),
                const SizedBox(height: 12),
                _summaryCard(c),
                const SizedBox(height: 12),
                _pregnancyCard(c),
                const SizedBox(height: 24),
              ],
            ),
    );
  }

  Widget _dayCard(GlowColors c) {
    final isToday = isSameDay(_day, _today);
    return GlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text('${context.tr('cyDay')}: ${isToday ? context.tr('cyToday') : _fmt(_day)}', key: const Key('cy-day'), style: const TextStyle(fontWeight: FontWeight.w700)),
              TextButton(key: const Key('cy-pick-day'), onPressed: _pickDay, child: Text(context.tr('cyPickDay'))),
            ],
          ),
          Row(
            children: <Widget>[
              Expanded(child: Text(context.tr('cyPeriod'))),
              Switch(
                key: const Key('cy-period'),
                value: _period,
                onChanged: (v) {
                  setState(() {
                    _period = v;
                    if (!v) _flow = null;
                  });
                  _save();
                },
              ),
            ],
          ),
          if (_period) ...<Widget>[
            Text(context.tr('cyFlow'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final f in kCycleFlows)
                  ChoiceChip(
                    key: Key('cy-flow-$f'),
                    label: Text(context.tr('cyFlow$f')),
                    selected: _flow == f,
                    onSelected: (sel) {
                      setState(() => _flow = sel ? f : null);
                      _save();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          Text(context.tr('cySymptoms'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final s in kCycleSymptoms)
                FilterChip(
                  key: Key('cy-sym-$s'),
                  label: Text(context.tr('cySym$s')),
                  selected: _symptoms.contains(s),
                  onSelected: (sel) {
                    setState(() => sel ? _symptoms.add(s) : _symptoms.remove(s));
                    _save();
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryCard(GlowColors c) {
    final s = _summary;
    return GlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(context.tr('cySummary'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (s != null && s.cycleDayToday != null)
            Text(context.tr('cyCycleDay').replaceAll('{n}', '${s.cycleDayToday}'), key: const Key('cy-cycle-day')),
          if (s == null || !s.hasEstimate)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(context.tr('cyNoEstimate'), key: const Key('cy-no-estimate'), style: TextStyle(color: c.onSurfaceVariant, height: 1.6)),
            )
          else ...<Widget>[
            const SizedBox(height: 4),
            Text(
              context
                  .tr('cyNextRange')
                  .replaceAll('{a}', _fmt(s.nextStart!.subtract(Duration(days: s.marginDays))))
                  .replaceAll('{b}', _fmt(s.nextStart!.add(Duration(days: s.marginDays)))),
              key: const Key('cy-next'),
              style: const TextStyle(height: 1.6),
            ),
            Text(context.tr('cyAvgLen').replaceAll('{n}', '${s.averageLength}'), key: const Key('cy-avg-len')),
            Text(context.tr('cyAvgPeriod').replaceAll('{n}', '${s.averagePeriodDays}'), key: const Key('cy-avg-period')),
          ],
          if (s != null && s.starts.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text(context.tr('cyHistory'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption)),
            for (final st in s.starts.reversed.take(6))
              Text(
                context.tr('cyStartedOn').replaceAll('{date}', _fmt(st.start)).replaceAll('{n}', '${st.periodDays}'),
                style: const TextStyle(height: 1.7),
              ),
          ],
          const SizedBox(height: 10),
          Text(context.tr('cyDisclaimer'), key: const Key('cy-disclaimer'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption, height: 1.6)),
        ],
      ),
    );
  }

  Widget _pregnancyCard(GlowColors c) {
    final p = _pregnancy;
    final info = p == null ? null : computePregnancy(p.lmp, _today);
    return GlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(context.tr('cyPregTitle'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          if (p == null)
            Text(context.tr('cyPregHint'), style: TextStyle(color: c.onSurfaceVariant, height: 1.6))
          else if (info == null)
            Text(context.tr('cyPregInvalid'), key: const Key('cy-preg-invalid'), style: TextStyle(color: c.onSurfaceVariant, height: 1.6))
          else ...<Widget>[
            Text(
              context.tr('cyPregWeeks').replaceAll('{w}', '${info.weeks}').replaceAll('{d}', '${info.days}'),
              key: const Key('cy-preg-weeks'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            Text(context.tr('cyPregTri').replaceAll('{t}', '${info.trimester}'), key: const Key('cy-preg-tri')),
            Text(context.tr('cyPregDue').replaceAll('{date}', _fmt(info.dueDate)), key: const Key('cy-preg-due')),
            if (info.daysLeft > 0) Text(context.tr('cyPregLeft').replaceAll('{n}', '${info.daysLeft}')),
            const SizedBox(height: 6),
            Text(context.tr('cyPregNote'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption, height: 1.6)),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: <Widget>[
              OutlinedButton(
                key: const Key('cy-preg-set'),
                onPressed: _setLmp,
                child: Text(context.tr(p == null ? 'cyPregSet' : 'cyPregChange')),
              ),
              if (p != null) TextButton(key: const Key('cy-preg-remove'), onPressed: _clearPregnancy, child: Text(context.tr('cyPregRemove'))),
            ],
          ),
        ],
      ),
    );
  }
}
