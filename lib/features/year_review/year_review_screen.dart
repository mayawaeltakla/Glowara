/// مراجعة السنة: ما تحقق فعلًا، كقصة هادئة بلا أرقام مقارنة.
library glowara.feature.year_review;

import 'package:glowara/core/theme/glow_domains.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/models/year_review_models.dart';
import 'package:glowara/core/repositories/dream_repository.dart';
import 'package:glowara/core/repositories/library_repository.dart';
import 'package:glowara/core/repositories/milestone_repository.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/utils/date_utils.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';

class YearReviewScreen extends StatefulWidget {
  const YearReviewScreen({super.key, this.now});

  /// للاختبار فقط.
  final DateTime? now;

  @override
  State<YearReviewScreen> createState() => _YearReviewScreenState();
}

class _YearReviewScreenState extends State<YearReviewScreen> {
  bool _didLoad = false;
  bool _loading = true;
  Object? _error;
  late int _year;
  late int _thisYear;
  YearReview? _review;
  List<YearItem> _dreams = const <YearItem>[];
  List<YearItem> _books = const <YearItem>[];
  List<MapEntry<String, DateTime>> _ms = const <MapEntry<String, DateTime>>[];

  @override
  void initState() {
    super.initState();
    _thisYear = (widget.now ?? DateTime.now()).year;
    _year = _thisYear;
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
      final dreams = await DreamRepository(state.db).all(state.userId);
      final books = await LibraryRepository(state.db).all(state.userId);
      final earned = await MilestoneRepository(state.db, state.progress).earned(state.userId);
      if (!mounted) return;
      setState(() {
        _dreams = <YearItem>[for (final d in dreams) if (d.achievedAt != null) YearItem(d.title, d.achievedAt!)];
        _books = <YearItem>[for (final b in books) if (b.finishedAt != null) YearItem(b.title, b.finishedAt!)];
        _ms = <MapEntry<String, DateTime>>[for (final e in earned.values) MapEntry<String, DateTime>(e.milestoneId, e.earnedAt)];
        _loading = false;
        _error = null;
        _rebuild();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  void _rebuild() {
    _review = buildYearReview(year: _year, achievedDreams: _dreams, finishedBooks: _books, earnedMilestones: _ms);
  }

  void _go(int delta) {
    final y = _year + delta;
    if (y > _thisYear || y < _thisYear - 10) return;
    setState(() {
      _year = y;
      _rebuild();
    });
  }

  String _text(YearReview r) {
    final b = StringBuffer('${context.tr('yrTitle')} ${r.year}\n');
    void section(String key, List<String> lines) {
      if (lines.isEmpty) return;
      b.writeln('\n${context.tr(key)}');
      for (final l in lines) {
        b.writeln('• $l');
      }
    }

    section('yrDreams', r.dreams.map((i) => i.title).toList());
    section('yrBooks', r.books.map((i) => i.title).toList());
    section('yrMilestones', r.milestoneIds.map((id) => context.tr('ms:$id')).toList());
    return b.toString().trim();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final r = _review;
    final locale = AppState.of(context).locale;
    return GlowPage(
      title: context.tr('yrTitle'),
      child: _error != null
          ? GlowErrorView(message: context.tr('yrLoadError'), onRetry: _load)
          : ListView(
              children: <Widget>[
                if (_loading) const LinearProgressIndicator(minHeight: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    IconButton(key: const Key('yr-prev'), icon: const Icon(Icons.chevron_right), onPressed: _year > _thisYear - 10 ? () => _go(-1) : null),
                    Text('$_year', key: const Key('yr-year'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    IconButton(key: const Key('yr-next'), icon: const Icon(Icons.chevron_left), onPressed: _year < _thisYear ? () => _go(1) : null),
                  ],
                ),
                Text(context.tr('yrNote'), key: const Key('yr-note'), textAlign: TextAlign.center, style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption, height: 1.6)),
                const SizedBox(height: 12),
                if (!_loading && r != null && r.isEmpty)
                  GlowCard(child: Text(context.tr('yrEmpty'), key: const Key('yr-empty'), style: TextStyle(color: c.onSurfaceVariant, height: 1.7))),
                if (r != null && r.dreams.isNotEmpty) _section('yrDreams', Icons.auto_awesome_outlined, <String>[for (final i in r.dreams) '${i.title} · ${formatShortDate(i.date, locale)}'], c),
                if (r != null && r.books.isNotEmpty) _section('yrBooks', Icons.local_library_outlined, <String>[for (final i in r.books) '${i.title} · ${formatShortDate(i.date, locale)}'], c),
                if (r != null && r.milestoneIds.isNotEmpty) _section('yrMilestones', Icons.emoji_events_outlined, <String>[for (final id in r.milestoneIds) context.tr('ms:$id')], c),
                if (r != null && !r.isEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Center(
                    child: OutlinedButton.icon(
                      key: const Key('yr-copy'),
                      icon: const Icon(Icons.copy_outlined),
                      label: Text(context.tr('yrCopy')),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final text = _text(r);
                        final done = context.tr('copied');
                        await Clipboard.setData(ClipboardData(text: text));
                        messenger.showSnackBar(SnackBar(content: Text(done)));
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 24),
              ],
            ),
    );
  }

  Widget _section(String titleKey, IconData icon, List<String> lines, GlowColors c) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlowCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(children: <Widget>[Icon(icon, color: c.primary), const SizedBox(width: 8), Expanded(child: Text(context.tr(titleKey), style: const TextStyle(fontWeight: FontWeight.w700)))]),
            const SizedBox(height: 8),
            for (final l in lines) Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text('• $l', style: const TextStyle(height: 1.6))),
          ],
        ),
      ),
    );
  }
}
