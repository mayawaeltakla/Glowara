/// اقترحي ميزة: قائمة أفكار تختارين منها حتى ثلاثًا + كلمة منك، وتُشارَك كنصّ
/// بيدك أنتِ. لا يُرسَل شيء تلقائيًا ولا يُحفظ شيء ولا يوجد خادم.
library glowara.feature.suggest;

import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';
import 'package:share_plus/share_plus.dart';

const List<String> kSuggestIdeas = <String>[
  'sync',
  'widgets',
  'family',
  'budget',
  'water',
  'sleep',
  'quran',
  'focus',
];
const int kSuggestMax = 3;
const int kSuggestTextMax = 600;

/// نصّ الاقتراح الذي يُشارَك (دالة نقية لتسهيل الاختبار).
String buildSuggestionText({required List<String> ideaTitles, required String note}) {
  final b = StringBuffer('Glowara — اقتراح / Suggestion\n');
  for (final t in ideaTitles) {
    b.writeln('• $t');
  }
  final n = note.trim();
  if (n.isNotEmpty) {
    b.writeln();
    b.writeln(n.length > kSuggestTextMax ? n.substring(0, kSuggestTextMax) : n);
  }
  return b.toString().trimRight();
}

class SuggestScreen extends StatefulWidget {
  const SuggestScreen({super.key, this.onShare});

  /// للاختبار: بديل عن نافذة المشاركة.
  final Future<void> Function(String text)? onShare;

  @override
  State<SuggestScreen> createState() => _SuggestScreenState();
}

class _SuggestScreenState extends State<SuggestScreen> {
  final Set<String> _picked = <String>{};
  final TextEditingController _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    final messenger = ScaffoldMessenger.of(context);
    final empty = context.tr('sgEmpty');
    final titles = <String>[
      for (final id in kSuggestIdeas)
        if (_picked.contains(id)) context.tr('sgIdea_$id'),
    ];
    if (titles.isEmpty && _note.text.trim().isEmpty) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(empty)));
      return;
    }
    final text = buildSuggestionText(ideaTitles: titles, note: _note.text);
    if (widget.onShare != null) {
      await widget.onShare!(text);
    } else {
      await SharePlus.instance.share(ShareParams(text: text, subject: 'Glowara'));
    }
  }

  @override
  Widget build(BuildContext context) {
    // قراءة الحالة فقط لإعادة البناء عند تغيّر اللغة.
    AppState.of(context);
    final theme = Theme.of(context);
    return GlowPage(
      title: context.tr('sgTitle'),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          GlowCard(
            child: Text(context.tr('sgNote'), style: theme.textTheme.bodyMedium),
          ),
          const SizedBox(height: 12),
          Text(context.tr('sgPick'), style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final id in kSuggestIdeas)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GlowCard(
                onTap: () => _toggle(id),
                child: Row(
                  children: <Widget>[
                    Checkbox(
                      key: Key('sg-idea-$id'),
                      value: _picked.contains(id),
                      onChanged: (_) => _toggle(id),
                    ),
                    Expanded(child: Text(context.tr('sgIdea_$id'))),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('sg-text'),
            controller: _note,
            maxLines: 4,
            maxLength: kSuggestTextMax,
            decoration: InputDecoration(labelText: context.tr('sgOwn')),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('sg-share'),
            onPressed: _share,
            icon: const Icon(Icons.ios_share),
            label: Text(context.tr('sgShare')),
          ),
        ],
      ),
    );
  }

  void _toggle(String id) {
    final messenger = ScaffoldMessenger.of(context);
    final full = context.tr('sgMax').replaceAll('{n}', '$kSuggestMax');
    setState(() {
      if (_picked.contains(id)) {
        _picked.remove(id);
      } else if (_picked.length >= kSuggestMax) {
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(SnackBar(content: Text(full)));
      } else {
        _picked.add(id);
      }
    });
  }
}
