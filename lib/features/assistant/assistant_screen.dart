/// شاشة مساعد غلوارا: موافقة صريحة أولًا، ثم محادثة تبقى في الذاكرة فقط.
library glowara.feature.assistant;

import 'package:glowara/core/theme/glow_domains.dart';
import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/services/assistant_client.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';
import 'package:http/http.dart' as http;

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key, this.client});

  /// للاختبارات: عميل HTTP بديل.
  final http.Client? client;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final TextEditingController _input = TextEditingController();
  final List<ChatTurn> _turns = <ChatTurn>[];
  bool _didLoad = false;
  bool _loading = true;
  bool _consent = false;
  bool _sending = false;
  AssistantError? _error;

  /// يزيد عند سحب الموافقة: رد متأخر لطلب سابق يُهمَل ولا يعيد المحادثة بعد مسحها.
  int _generation = 0;

  AssistantClient _client() {
    final s = AppState.of(context);
    return AssistantClient(settings: s.settings, client: widget.client);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didLoad) return;
    _didLoad = true;
    _client().hasConsent().then((v) {
      if (mounted) {
        setState(() {
          _consent = v;
          _loading = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _answer(bool yes) async {
    await _client().setConsent(yes);
    if (!mounted) return;
    if (yes) {
      setState(() => _consent = true);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _withdraw() async {
    await _client().setConsent(false);
    if (!mounted) return;
    _generation++;
    _input.clear();
    setState(() {
      _consent = false;
      _turns.clear();
      _sending = false;
      _error = null;
    });
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    final locale = AppState.of(context).locale;
    final client = _client();
    final generation = _generation;
    setState(() {
      _turns.add(ChatTurn(ChatRole.user, text));
      _input.clear();
      _sending = true;
      _error = null;
    });
    final r = await client.send(List<ChatTurn>.of(_turns), locale);
    if (!mounted || generation != _generation) return;
    setState(() {
      _sending = false;
      if (r.reply != null) {
        _turns.add(ChatTurn(ChatRole.assistant, r.reply!));
      } else {
        // فشل الإرسال: تُزال الرسالة الفاشلة من السجل وتعود إلى حقل الكتابة لإعادة المحاولة،
        // فلا تتكوّن رسالتان متتاليتان من المستخدمة (الوكيل يشترط التناوب).
        if (_turns.isNotEmpty && _turns.last.role == ChatRole.user) _turns.removeLast();
        final typedMeanwhile = _input.text.trim();
        final restored = typedMeanwhile.isEmpty ? text : '$text\n$typedMeanwhile';
        _input.text = restored.length > kAssistantMaxChars ? restored.substring(0, kAssistantMaxChars) : restored;
        _input.selection = TextSelection.collapsed(offset: _input.text.length);
        _error = r.error;
      }
    });
  }

  String _errorText(AssistantError e) => context.tr(switch (e) {
        AssistantError.limit => 'asErrLimit',
        AssistantError.busy => 'asErrBusy',
        AssistantError.quota => 'asErrQuota',
        AssistantError.offline => 'asErrOffline',
        AssistantError.unavailable => 'asErrUnavailable',
      });

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    return GlowPage(
      title: context.tr('asTitle'),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : !AssistantClient.available
              ? Text(context.tr('asUnavailable'), key: const Key('as-unavailable'))
              : !_consent
                  ? _consentView(c)
                  : _chatView(c),
    );
  }

  Widget _consentView(GlowColors c) {
    return ListView(
      key: const Key('as-consent'),
      children: <Widget>[
        GlowCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(context.tr('asConsentTitle'), style: TextStyle(fontWeight: FontWeight.w700, color: c.onSurface)),
              const SizedBox(height: 8),
              Text(context.tr('asConsentBody'), style: TextStyle(color: c.onSurfaceVariant, height: 1.6, fontSize: GlowType.secondary)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  FilledButton(
                    key: const Key('as-consent-yes'),
                    onPressed: () => _answer(true),
                    child: Text(context.tr('asConsentYes')),
                  ),
                  TextButton(
                    key: const Key('as-consent-no'),
                    onPressed: () => _answer(false),
                    child: Text(context.tr('asConsentNo')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _chatView(GlowColors c) {
    return Column(
      children: <Widget>[
        Expanded(
          child: ListView(
            key: const Key('as-list'),
            children: <Widget>[
              Text(context.tr('asNote'), key: const Key('as-note'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption, height: 1.6)),
              const SizedBox(height: 10),
              if (_turns.isEmpty) Text(context.tr('asEmpty'), key: const Key('as-empty')),
              for (var i = 0; i < _turns.length; i++) _bubble(i, c),
              if (_sending) Padding(padding: const EdgeInsets.all(8), child: Text(context.tr('asThinking'), key: const Key('as-thinking'))),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(_errorText(_error!), key: const Key('as-error'), style: TextStyle(color: c.danger)),
                ),
              TextButton(key: const Key('as-withdraw'), onPressed: _withdraw, child: Text(context.tr('asWithdraw'))),
            ],
          ),
        ),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                key: const Key('as-input'),
                controller: _input,
                maxLength: kAssistantMaxChars,
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration(hintText: context.tr('asHint'), counterText: ''),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const Key('as-send'),
              onPressed: _sending ? null : _send,
              icon: const Icon(Icons.send_rounded),
            ),
          ],
        ),
      ],
    );
  }

  Widget _bubble(int i, GlowColors c) {
    final mine = _turns[i].role == ChatRole.user;
    return Align(
      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: Container(
        key: Key('as-bubble-$i'),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 520),
        decoration: BoxDecoration(
          color: mine ? c.primary.withValues(alpha: 0.14) : c.onSurface.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
        ),
        child: SelectableText(_turns[i].text, style: TextStyle(height: 1.6, color: c.onSurface)),
      ),
    );
  }
}
