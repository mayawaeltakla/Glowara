/// برامجي: قائمة البرامج وتفاصيل كل برنامج وخطوة اليوم.
library glowara.feature.programs;

import 'package:glowara/core/theme/glow_domains.dart';
import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/models/program_models.dart';
import 'package:glowara/core/models/program_pack.dart';
import 'package:glowara/core/db/local_database.dart';
import 'package:glowara/core/repositories/program_repository.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/utils/date_utils.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';
import 'package:go_router/go_router.dart';

class ProgramsScreen extends StatefulWidget {
  const ProgramsScreen({super.key});

  @override
  State<ProgramsScreen> createState() => _ProgramsScreenState();
}

class _ProgramsScreenState extends State<ProgramsScreen> {
  bool _didLoad = false;
  bool _loading = true;
  Object? _error;
  Map<String, ProgramRun> _runs = const <String, ProgramRun>{};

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
      final repo = ProgramRepository(state.db);
      await repo.activatePacks(state.userId);
      final runs = await repo.all(state.userId);
      if (!mounted) return;
      setState(() {
        _runs = <String, ProgramRun>{for (final r in runs) r.programId: r};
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
    await context.push('/programs/$id');
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final locale = AppState.of(context).locale;
    return GlowPage(
      title: context.tr('pgTitle'),
      child: _error != null
          ? GlowErrorView(message: context.tr('pgLoadError'), onRetry: _load)
          : ListView(
              children: <Widget>[
                if (_loading) const LinearProgressIndicator(minHeight: 2),
                Text(context.tr('pgNote'), key: const Key('pg-note'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption, height: 1.6)),
                const SizedBox(height: 12),
                for (final p in <ProgramDef>[...kPrograms, ...importedPrograms])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: GlowCard(
                      key: Key('pg-card-${p.id}'),
                      onTap: () => _open(p.id),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(p.titleFor(locale), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          if (p.imported) Text(context.tr('pgFrom').replaceAll('{name}', p.issuer!), key: Key('pg-issuer-${p.id}'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption)),
                          Text(p.introFor(locale), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption, height: 1.6)),
                          const SizedBox(height: 8),
                          Text(_status(p, _runs[p.id]), key: Key('pg-status-${p.id}'), style: TextStyle(color: c.primary, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                Center(child: OutlinedButton.icon(key: const Key('pg-import'), onPressed: _import, icon: const Icon(Icons.download_outlined), label: Text(context.tr('pgImport')))),
                const SizedBox(height: 24),
              ],
            ),
    );
  }

  Future<void> _import() async {
    final state = AppState.of(context);
    final added = await showDialog<bool>(context: context, builder: (_) => _ImportPackDialog(userId: state.userId, db: state.db));
    if (added == true && mounted) _load();
  }

  String _status(ProgramDef p, ProgramRun? r) {
    if (r == null) return context.tr('pgNotStarted');
    if (r.finished) return context.tr('pgFinished');
    return context.tr('pgStepOf').replaceAll('{n}', '${r.nextDay(p.days)}').replaceAll('{t}', '${p.days}');
  }
}

class ProgramScreen extends StatefulWidget {
  const ProgramScreen({super.key, required this.programId, this.now});

  final String programId;

  /// للاختبار فقط.
  final DateTime? now;

  @override
  State<ProgramScreen> createState() => _ProgramScreenState();
}

class _ProgramScreenState extends State<ProgramScreen> {
  bool _didLoad = false;
  bool _loading = true;
  Object? _error;
  ProgramRun? _run;
  bool _waiting = false;

  ProgramDef? get _def => programById(widget.programId);
  DateTime get _today => startOfDay(widget.now ?? DateTime.now());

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
      final repo = ProgramRepository(state.db);
      await repo.activatePacks(state.userId);
      final run = await repo.get(state.userId, widget.programId);
      if (!mounted) return;
      setState(() {
        _run = run;
        _waiting = run != null && !run.finished && run.lastDoneOn == ProgramRepository.dayKey(_today);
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

  Future<void> _start() async {
    final state = AppState.of(context);
    await ProgramRepository(state.db).start(state.userId, widget.programId);
    await _load();
  }

  Future<void> _complete({bool force = false}) async {
    final state = AppState.of(context);
    await ProgramRepository(state.db).completeNext(state.userId, widget.programId, today: _today, force: force);
    await _load();
  }

  Future<void> _leave({bool restart = false}) async {
    final state = AppState.of(context);
    if (!restart) {
      final ok = await showConfirmDialog(context, title: context.tr('pgLeave'), message: context.tr('pgLeaveConfirm'), confirmLabel: context.tr('pgLeave'));
      if (!ok || !mounted) return;
    }
    final repo = ProgramRepository(state.db);
    await repo.leave(state.userId, widget.programId);
    if (restart) await repo.start(state.userId, widget.programId);
    await _load();
  }

  Future<void> _removePack() async {
    final state = AppState.of(context);
    final nav = GoRouter.of(context);
    final ok = await showConfirmDialog(context, title: context.tr('pgRemovePack'), message: context.tr('pgRemovePackConfirm'), confirmLabel: context.tr('pgRemovePack'));
    if (!ok || !mounted) return;
    await ProgramRepository(state.db).removePack(state.userId, widget.programId);
    if (mounted) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final def = _def;
    final c = context.glowColors;
    final locale = AppState.of(context).locale;
    if (def == null) {
      return GlowPage(title: context.tr('pgTitle'), child: GlowErrorView(message: context.tr('pgLoadError'), onRetry: _load));
    }
    final run = _run;
    final next = run?.nextDay(def.days);
    return GlowPage(
      title: def.titleFor(locale),
      child: _error != null
          ? GlowErrorView(message: context.tr('pgLoadError'), onRetry: _load)
          : ListView(
              children: <Widget>[
                if (_loading) const LinearProgressIndicator(minHeight: 2),
                if (def.imported) Text(context.tr('pgFrom').replaceAll('{name}', def.issuer!), key: const Key('pg-issuer'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption)),
                Text(def.introFor(locale), style: TextStyle(color: c.onSurfaceVariant, height: 1.7)),
                const SizedBox(height: 12),
                if (!_loading && run == null)
                  Center(child: FilledButton(key: const Key('pg-start'), onPressed: _start, child: Text(context.tr('pgStart')))),
                if (run != null && run.finished) ...<Widget>[
                  GlowCard(child: Text(context.tr('pgFinishedMsg'), key: const Key('pg-finished'), style: const TextStyle(height: 1.7))),
                  const SizedBox(height: 8),
                  Center(child: OutlinedButton(key: const Key('pg-again'), onPressed: () => _leave(restart: true), child: Text(context.tr('pgAgain')))),
                ],
                if (run != null && !run.finished && next != null) ...<Widget>[
                  GlowCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(context.tr('pgToday'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption)),
                        const SizedBox(height: 4),
                        Text(context.tr('pgStepOf').replaceAll('{n}', '$next').replaceAll('{t}', '${def.days}'), key: const Key('pg-step-label'), style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        Text(def.stepFor(next, locale), key: const Key('pg-step-text'), style: const TextStyle(fontSize: 16, height: 1.7)),
                        const SizedBox(height: 10),
                        if (_waiting) ...<Widget>[
                          Text(context.tr('pgDoneToday'), key: const Key('pg-wait'), style: TextStyle(color: c.primary, height: 1.6)),
                          TextButton(key: const Key('pg-next-now'), onPressed: () => _complete(force: true), child: Text(context.tr('pgNextNow'))),
                        ] else
                          FilledButton(key: const Key('pg-done'), onPressed: _complete, child: Text(context.tr('pgDone'))),
                      ],
                    ),
                  ),
                ],
                if (run != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(context.tr('pgSteps'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  for (var n = 1; n <= def.days; n++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(run.doneDays.contains(n) ? Icons.check_circle : Icons.radio_button_unchecked, size: 18, color: run.doneDays.contains(n) ? c.primary : c.onSurfaceVariant),
                          const SizedBox(width: 8),
                          Expanded(child: Text('$n. ${def.stepFor(n, locale)}', key: Key('pg-row-$n'), style: TextStyle(height: 1.5, color: run.doneDays.contains(n) ? c.onSurfaceVariant : null))),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  if (!run.finished) Center(child: TextButton(key: const Key('pg-leave'), onPressed: _leave, child: Text(context.tr('pgLeave')))),
                ],
                if (def.imported) Center(child: TextButton(key: const Key('pg-remove-pack'), onPressed: _removePack, child: Text(context.tr('pgRemovePack')))),
                const SizedBox(height: 24),
              ],
            ),
    );
  }
}

class _ImportPackDialog extends StatefulWidget {
  const _ImportPackDialog({required this.userId, required this.db});

  final String userId;
  final LocalDatabase db;

  @override
  State<_ImportPackDialog> createState() => _ImportPackDialogState();
}

class _ImportPackDialogState extends State<_ImportPackDialog> {
  final TextEditingController _text = TextEditingController();
  ProgramPack? _pack;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _check() {
    final r = parseProgramPack(_text.text);
    setState(() {
      _pack = r.pack;
      _error = r.error == null ? null : context.tr('pgPackErr_${r.error!.name}');
    });
  }

  Future<void> _add() async {
    final pack = _pack;
    if (pack == null) return;
    final full = context.tr('pgPackFull');
    final ok = await ProgramRepository(widget.db).importPack(widget.userId, pack);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _error = full.replaceAll('{n}', '$kPackMaxPerUser'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final pack = _pack;
    return AlertDialog(
      title: Text(context.tr('pgImport')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(context.tr('pgImportNote'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption, height: 1.6)),
            const SizedBox(height: 8),
            TextField(key: const Key('pg-pack-text'), controller: _text, maxLines: 6, onChanged: (_) => setState(() {
                  _pack = null;
                  _error = null;
                })),
            if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, key: const Key('pg-pack-error'), style: TextStyle(color: c.danger))),
            if (pack != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(context.tr('pgFrom').replaceAll('{name}', pack.issuer), key: const Key('pg-pack-issuer'), style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(pack.title, key: const Key('pg-pack-title')),
              Text(context.tr('pgPackSteps').replaceAll('{n}', '${pack.steps.length}')),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(context.tr('cancel'))),
        if (pack == null)
          FilledButton(key: const Key('pg-pack-check'), onPressed: _check, child: Text(context.tr('pgPackCheck')))
        else
          FilledButton(key: const Key('pg-pack-add'), onPressed: _add, child: Text(context.tr('pgPackAdd'))),
      ],
    );
  }
}
