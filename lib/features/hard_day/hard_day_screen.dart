/// يوم صعب: شاشة مبسّطة وهادئة، أقل ما يمكن من المهام وكلمة لطيفة وتنفّس موجَّه.
/// لا يُحفظ فيها شيء (لا تسجيل ولا نقاط)، وتقرأ مهام اليوم فقط لتعرض أهمّ ثلاث.
library glowara.feature.hard_day;

import 'dart:async';

import 'package:glowara/core/theme/glow_domains.dart';
import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/models/app_models.dart';
import 'package:glowara/core/repositories/task_repository.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/utils/date_utils.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';

const int kHardDayMessages = 5;
const List<String> kHardDaySteps = <String>['water', 'breathe', 'air', 'someone'];

/// دورة التنفس: شهيق 4 ثوانٍ ثم زفير 6، ست دورات (دقيقة).
const int kBreathInhale = 4;
const int kBreathExhale = 6;
const int kBreathCycles = 6;

class HardDayScreen extends StatefulWidget {
  const HardDayScreen({super.key, this.now});

  /// للاختبار فقط.
  final DateTime? now;

  @override
  State<HardDayScreen> createState() => _HardDayScreenState();
}

class _HardDayScreenState extends State<HardDayScreen> {
  bool _didLoad = false;
  bool _loading = true;
  Object? _error;
  late DateTime _today;
  List<TaskItem> _tasks = const <TaskItem>[];
  final Set<String> _stepsDone = <String>{};

  @override
  void initState() {
    super.initState();
    _today = startOfDay(widget.now ?? DateTime.now());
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
    try {
      final list = await TaskRepository(state.db).forDay(state.userId, _today);
      // الأهم أولًا بغضّ النظر عن الإنجاز، فلا تختفي المهمة التي تُعلَّم منجزة.
      list.sort((a, b) {
        final byPriority = b.priority.compareTo(a.priority);
        if (byPriority != 0) return byPriority;
        return (a.dueDateTime ?? _today).compareTo(b.dueDateTime ?? _today);
      });
      if (!mounted) return;
      setState(() {
        _tasks = list.take(3).toList();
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

  Future<void> _toggle(TaskItem t) async {
    final state = AppState.of(context);
    await TaskRepository(state.db).toggle(t, day: _today);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final dayOfYear = _today.difference(DateTime(_today.year)).inDays;
    return GlowPage(
      title: context.tr('hdTitle'),
      child: _error != null
          ? GlowErrorView(message: context.tr('hdLoadError'), onRetry: _load)
          : ListView(
              children: <Widget>[
                if (_loading) const LinearProgressIndicator(minHeight: 2),
                GlowCard(
                  child: Text(
                    context.tr('hdMsg${dayOfYear % kHardDayMessages}'),
                    key: const Key('hd-message'),
                    style: const TextStyle(fontSize: 18, height: 1.8, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 12),
                GlowCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(context.tr('hdEnough'), style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      if (!_loading && _tasks.isEmpty) Text(context.tr('hdNoTasks'), key: const Key('hd-no-tasks'), style: TextStyle(color: c.onSurfaceVariant)),
                      for (final t in _tasks)
                        Row(
                          key: Key('hd-task-${t.id}'),
                          children: <Widget>[
                            Checkbox(key: Key('hd-check-${t.id}'), value: t.isDoneOn(_today), onChanged: (_) => _toggle(t)),
                            Expanded(child: Text(t.title, style: TextStyle(decoration: t.isDoneOn(_today) ? TextDecoration.lineThrough : null))),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                GlowCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(context.tr('hdCare'), style: const TextStyle(fontWeight: FontWeight.w700)),
                      for (final s in kHardDaySteps)
                        Row(
                          children: <Widget>[
                            Checkbox(key: Key('hd-step-$s'), value: _stepsDone.contains(s), onChanged: (v) => setState(() => v == true ? _stepsDone.add(s) : _stepsDone.remove(s))),
                            Expanded(child: Text(context.tr('hdStep$s'))),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const BreathingCard(),
                const SizedBox(height: 12),
                Text(context.tr('hdNote'), key: const Key('hd-note'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption, height: 1.6)),
                const SizedBox(height: 24),
              ],
            ),
    );
  }
}

/// تنفّس موجَّه لدقيقة: شهيق ثم زفير أطول. يتوقف وحده ولا يحفظ شيئًا.
class BreathingCard extends StatefulWidget {
  const BreathingCard({super.key});

  @override
  State<BreathingCard> createState() => _BreathingCardState();
}

class _BreathingCardState extends State<BreathingCard> {
  Timer? _timer;
  int _second = -1; // -1 لم يبدأ
  bool _finished = false;

  static const int _cycle = kBreathInhale + kBreathExhale;
  static const int _total = _cycle * kBreathCycles;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    _timer?.cancel();
    setState(() {
      _second = 0;
      _finished = false;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      final next = _second + 1;
      if (next >= _total) {
        t.cancel();
        setState(() {
          _second = -1;
          _finished = true;
        });
      } else {
        setState(() => _second = next);
      }
    });
  }

  void _stop() {
    _timer?.cancel();
    setState(() => _second = -1);
  }

  @override
  Widget build(BuildContext context) {
    final running = _second >= 0;
    final inCycle = running ? _second % _cycle : 0;
    final inhale = inCycle < kBreathInhale;
    final left = inhale ? kBreathInhale - inCycle : _cycle - inCycle;
    return GlowCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(context.tr('hdBreath'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (running)
            Text(
              '${context.tr(inhale ? 'hdInhale' : 'hdExhale')} · $left',
              key: const Key('hd-breath-text'),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            )
          else
            Text(context.tr(_finished ? 'hdBreathDone' : 'hdBreathHint'), key: const Key('hd-breath-idle'), style: const TextStyle(height: 1.6)),
          const SizedBox(height: 8),
          running
              ? OutlinedButton(key: const Key('hd-breath-stop'), onPressed: _stop, child: Text(context.tr('hdStop')))
              : FilledButton(key: const Key('hd-breath-start'), onPressed: _start, child: Text(context.tr('hdBreathStart'))),
        ],
      ),
    );
  }
}
