/// تحدّياتي: تحدٍّ لطيف تختارينه لنفسك، بلا نقاط ولا سلاسل ولا مقارنة.
library glowara.feature.challenge;

import 'package:glowara/core/theme/glow_domains.dart';
import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/models/challenge_models.dart';
import 'package:glowara/core/repositories/challenge_repository.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/utils/date_utils.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';

class ChallengeScreen extends StatefulWidget {
  const ChallengeScreen({super.key, this.now});

  /// للاختبار فقط.
  final DateTime? now;

  @override
  State<ChallengeScreen> createState() => _ChallengeScreenState();
}

class _ChallengeScreenState extends State<ChallengeScreen> {
  bool _didLoad = false;
  bool _loading = true;
  Object? _error;
  late DateTime _today;
  List<Challenge> _items = const <Challenge>[];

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
      final list = await ChallengeRepository(state.db).all(state.userId);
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

  Future<void> _add() async {
    final state = AppState.of(context);
    final result = await showDialog<(String, int)>(context: context, builder: (_) => const _NewChallengeDialog());
    if (result == null || !mounted) return;
    try {
      await ChallengeRepository(state.db).create(userId: state.userId, title: result.$1, days: result.$2, today: _today);
    } on StateError {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('chTooMany'))));
      return;
    }
    await _load();
  }

  Future<void> _toggle(Challenge c, int n) async {
    final state = AppState.of(context);
    await ChallengeRepository(state.db).toggleDay(state.userId, c.id, c.dateOf(n), today: _today);
    await _load();
  }

  Future<void> _delete(Challenge c) async {
    final state = AppState.of(context);
    final ok = await showConfirmDialog(context, title: context.tr('chDelete'), message: context.tr('chDeleteConfirm'));
    if (!ok || !mounted) return;
    await ChallengeRepository(state.db).delete(state.userId, c.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    return GlowPage(
      title: context.tr('chTitle'),
      fab: FloatingActionButton.extended(key: const Key('ch-add'), onPressed: _add, icon: const Icon(Icons.add), label: Text(context.tr('chAdd'))),
      child: _error != null
          ? GlowErrorView(message: context.tr('chLoadError'), onRetry: _load)
          : ListView(
              children: <Widget>[
                if (_loading) const LinearProgressIndicator(minHeight: 2),
                Text(context.tr('chNote'), key: const Key('ch-note'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption, height: 1.6)),
                const SizedBox(height: 12),
                if (!_loading && _items.isEmpty) Text(context.tr('chEmpty'), key: const Key('ch-empty'), style: TextStyle(color: c.onSurfaceVariant, height: 1.7)),
                for (final ch in _items) Padding(padding: const EdgeInsets.only(bottom: 12), child: _card(ch, c)),
                const SizedBox(height: 72),
              ],
            ),
    );
  }

  Widget _card(Challenge ch, GlowColors c) {
    final ended = ch.phase(_today) == ChallengePhase.ended;
    final n = ch.dayNumber(_today);
    return GlowCard(
      key: Key('ch-card-${ch.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(ch.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
              IconButton(key: Key('ch-del-${ch.id}'), icon: const Icon(Icons.delete_outline), onPressed: () => _delete(ch)),
            ],
          ),
          Text(
            ended ? context.tr('chEnded') : context.tr('chDayOf').replaceAll('{n}', '$n').replaceAll('{t}', '${ch.days}'),
            key: Key('ch-status-${ch.id}'),
            style: TextStyle(color: c.primary, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[for (var d = 1; d <= ch.days; d++) _dot(ch, d, c)],
          ),
          const SizedBox(height: 8),
          Text(context.tr('chPresent').replaceAll('{n}', '${ch.checkIns.length}'), key: Key('ch-present-${ch.id}'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption)),
          if (ended) Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.tr('chEndedMsg'), style: const TextStyle(height: 1.6))),
        ],
      ),
    );
  }

  Widget _dot(Challenge ch, int d, GlowColors c) {
    final date = ch.dateOf(d);
    final future = date.isAfter(_today);
    final done = ch.checkIns.contains(challengeDayKey(date));
    return GestureDetector(
      key: Key('ch-day-${ch.id}-$d'),
      onTap: future ? null : () => _toggle(ch, d),
      child: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? c.primary : Colors.transparent,
          border: Border.all(color: future ? c.border : c.primary),
        ),
        child: Text('$d', style: TextStyle(fontSize: GlowType.caption, color: done ? Colors.white : (future ? c.onSurfaceVariant : c.primary))),
      ),
    );
  }
}

class _NewChallengeDialog extends StatefulWidget {
  const _NewChallengeDialog();

  @override
  State<_NewChallengeDialog> createState() => _NewChallengeDialogState();
}

class _NewChallengeDialogState extends State<_NewChallengeDialog> {
  final _title = TextEditingController();
  int _days = 14;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.tr('chNew')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              key: const Key('ch-title'),
              controller: _title,
              autofocus: true,
              maxLength: kChallengeTitleMax,
              decoration: InputDecoration(labelText: context.tr('chWhat'), hintText: context.tr('chHint'), errorText: _error),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final d in kChallengeLengths)
                  ChoiceChip(key: Key('ch-len-$d'), label: Text(context.tr('chDaysN').replaceAll('{n}', '$d')), selected: _days == d, onSelected: (_) => setState(() => _days = d)),
              ],
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.l10n.cancel)),
        FilledButton(
          key: const Key('ch-save'),
          onPressed: () {
            if (_title.text.trim().isEmpty) {
              setState(() => _error = context.tr('chNeedTitle'));
              return;
            }
            Navigator.of(context).pop((_title.text.trim(), _days));
          },
          child: Text(context.tr('chStart')),
        ),
      ],
    );
  }
}
