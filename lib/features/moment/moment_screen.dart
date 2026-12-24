/// لحظة غلوارا: سؤال لطيف، سطر واحد، وبطاقة تُشارَك. ما تكتبينه يبقى على جهازك.
library glowara.feature.moment;


import 'package:glowara/core/theme/glow_domains.dart';
import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/models/moment_models.dart';
import 'package:glowara/core/repositories/moment_repository.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';
import 'package:glowara/features/moment/moment_card.dart';
import 'package:intl/intl.dart' show DateFormat;

class MomentScreen extends StatefulWidget {
  const MomentScreen({super.key, this.now, this.sharer = const MomentSharer()});

  /// للاختبار.
  final DateTime? now;
  final MomentSharer sharer;

  @override
  State<MomentScreen> createState() => _MomentScreenState();
}

class _MomentScreenState extends State<MomentScreen> {
  final TextEditingController _input = TextEditingController();
  final GlobalKey _cardKey = GlobalKey();
  bool _didLoad = false;
  bool _loading = true;
  String _kind = 'morning';
  MomentDay? _today;
  List<MomentDay> _recent = <MomentDay>[];
  String? _message;

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didLoad) return;
    _didLoad = true;
    _kind = defaultMomentKind(_now);
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final state = AppState.of(context);
    final repo = MomentRepository(state.db);
    final today = await repo.forDay(state.userId, _now);
    final recent = await repo.recent(state.userId);
    if (!mounted) return;
    setState(() {
      _today = today;
      _recent = recent;
      _loading = false;
      _input.text = today?.line(_kind) ?? '';
    });
  }

  void _setKind(String kind) {
    setState(() {
      _kind = kind;
      _message = null;
      _input.text = _today?.line(kind) ?? '';
    });
  }

  Future<void> _save() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final state = AppState.of(context);
    final repo = MomentRepository(state.db);
    final saved = await repo.setLine(userId: state.userId, day: _now, kind: _kind, text: text);
    final recent = await repo.recent(state.userId);
    if (!mounted) return;
    setState(() {
      _today = saved;
      _recent = recent;
      _message = 'moSaved';
    });
  }

  Future<void> _share(String name) async {
    final png = await widget.sharer.capture(_cardKey);
    if (png == null || !mounted) return;
    try {
      await widget.sharer.share(png, name);
    } catch (_) {
      if (mounted) setState(() => _message = 'moShareFailed');
    }
  }

  String _kindLabel(String kind) => context.tr(kind == 'morning' ? 'moIntention' : 'moGratitude');

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final locale = AppState.of(context).locale;
    final fmt = DateFormat.yMMMMEEEEd(locale);
    final line = _today?.line(_kind);
    return GlowPage(
      title: context.tr('moTitle'),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: <Widget>[
                SegmentedButton<String>(
                  key: const Key('moment-kind'),
                  segments: <ButtonSegment<String>>[
                    ButtonSegment<String>(value: 'morning', label: Text(context.tr('moMorning')), icon: const Icon(Icons.wb_sunny_outlined)),
                    ButtonSegment<String>(value: 'evening', label: Text(context.tr('moEvening')), icon: const Icon(Icons.nightlight_outlined)),
                  ],
                  selected: <String>{_kind},
                  onSelectionChanged: (s) => _setKind(s.first),
                ),
                const SizedBox(height: 16),
                Text(momentPrompt(_kind, locale, _now), key: const Key('moment-prompt'), style: TextStyle(color: c.onSurface, fontSize: 18, height: 1.6, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('moment-input'),
                  controller: _input,
                  maxLength: kMomentLineMax,
                  minLines: 1,
                  maxLines: 3,
                  decoration: InputDecoration(hintText: context.tr('moHint')),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: <Widget>[
                    for (var i = 0; i < momentSuggestions(_kind, locale).length; i++)
                      ActionChip(
                        key: Key('moment-chip-$i'),
                        label: Text(momentSuggestions(_kind, locale)[i]),
                        onPressed: () => setState(() => _input.text = momentSuggestions(_kind, locale)[i]),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton(key: const Key('moment-save'), onPressed: _save, child: Text(context.tr('moSave'))),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(context.tr(_message!), key: const Key('moment-message'), style: TextStyle(color: c.onSurfaceVariant)),
                  ),
                if (line != null) ...<Widget>[
                  const SizedBox(height: 20),
                  MomentCard(
                    boundaryKey: _cardKey,
                    kindLabel: _kindLabel(_kind),
                    line: line,
                    dateLabel: fmt.format(_now),
                    phrase: momentPhrase(locale, _now),
                  ),
                  const SizedBox(height: 10),
                  Text(context.tr('moShareNote'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption, height: 1.6)),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    key: const Key('moment-share'),
                    onPressed: () => _share('glowara-moment-${_today!.day}-$_kind.png'),
                    icon: const Icon(Icons.ios_share_rounded),
                    label: Text(context.tr('moShare')),
                  ),
                ],
                if (_recent.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 24),
                  Text(context.tr('moPast'), style: TextStyle(color: c.onSurface, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  for (final m in _recent)
                    Padding(
                      key: Key('moment-past-${m.day}'),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(m.day, style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption)),
                          if (m.morning != null) Text('${context.tr('moIntention')}: ${m.morning}'),
                          if (m.evening != null) Text('${context.tr('moGratitude')}: ${m.evening}'),
                        ],
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}
