import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/db/local_database.dart';
import 'package:glowara/core/repositories/settings_repository.dart';
import 'package:glowara/core/services/assistant_client.dart';
import 'package:glowara/core/services/usage_counter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/test_db.dart';

const String _url = 'https://assistant.example.test/chat';

void main() {
  late SettingsRepository settings;
  late List<http.Request> sent;

  AssistantClient make({String endpoint = _url, MockClientHandler? handler}) {
    final client = MockClient(handler ??
        (req) async {
          sent.add(req);
          return http.Response(jsonEncode(<String, String>{'reply': '  ردّ  '}), 200, headers: <String, String>{'content-type': 'application/json; charset=utf-8'});
        });
    return AssistantClient(settings: settings, endpoint: endpoint, client: client);
  }

  final one = <ChatTurn>[const ChatTurn(ChatRole.user, 'مرحبا')];

  setUp(() async {
    settings = SettingsRepository(await openTestDatabase());
    sent = <http.Request>[];
  });

  test('this build has no proxy address, so the assistant is off by default', () {
    expect(kAssistantUrl, isEmpty);
    expect(AssistantClient.available, isFalse);
  });

  test('not configured (empty or non-https) never reaches the network', () async {
    for (final e in <String>['', 'http://x.example.test', 'garbage']) {
      final c = make(endpoint: e);
      await c.setConsent(true);
      expect(c.configured, isFalse);
      expect((await c.send(one, 'ar')).error, AssistantError.unavailable);
    }
    expect(sent, isEmpty);
  });

  test('without consent nothing is sent', () async {
    final c = make();
    expect(await c.hasConsent(), isFalse);
    expect((await c.send(one, 'ar')).error, AssistantError.unavailable);
    expect(sent, isEmpty);
  });

  test('the request carries exactly id, language and the typed messages', () async {
    final c = make();
    await c.setConsent(true);
    final r = await c.send(<ChatTurn>[const ChatTurn(ChatRole.user, 'أ'), const ChatTurn(ChatRole.assistant, 'ب'), const ChatTurn(ChatRole.user, 'ج')], 'ar');
    expect(r.reply, 'ردّ');
    final body = jsonDecode(sent.single.body) as Map<String, dynamic>;
    expect(body.keys.toSet(), <String>{'id', 'l', 'm'});
    expect(RegExp(r'^[0-9a-f]{32}$').hasMatch(body['id'] as String), isTrue);
    expect(body['l'], 'ar');
    expect(body['m'], <Map<String, String>>[
      <String, String>{'r': 'user', 'c': 'أ'},
      <String, String>{'r': 'assistant', 'c': 'ب'},
      <String, String>{'r': 'user', 'c': 'ج'},
    ]);
    expect(sent.single.url.toString(), _url);
  });

  test('history is trimmed to what the proxy accepts: starts with the user, alternates, max 1000 chars', () {
    final turns = <ChatTurn>[
      for (var i = 0; i < 20; i++) ChatTurn(i.isEven ? ChatRole.user : ChatRole.assistant, 'x' * 1500),
      const ChatTurn(ChatRole.user, 'آخر'),
    ];
    final m = AssistantClient.buildMessages(turns);
    expect(m.length, lessThanOrEqualTo(kAssistantMaxMessages));
    expect(m.first['r'], 'user');
    expect(m.last['r'], 'user');
    for (var i = 0; i < m.length; i++) {
      expect(m[i]['r'], i.isEven ? 'user' : 'assistant');
      expect(m[i]['c']!.length, lessThanOrEqualTo(kAssistantMaxChars));
    }
  });

  int sumChars(List<Map<String, String>> m) => m.fold<int>(0, (n, x) => n + x['c']!.length);

  test('the total of all sent characters never exceeds 6000; the oldest go first, the current message stays', () {
    final turns = <ChatTurn>[
      for (var i = 0; i < 10; i++) ChatTurn(i.isEven ? ChatRole.user : ChatRole.assistant, 'ب' * 900),
      ChatTurn(ChatRole.user, 'الرسالة الحالية ${'ج' * 900}'),
    ];
    final m = AssistantClient.buildMessages(turns);
    expect(sumChars(m), lessThanOrEqualTo(kAssistantMaxTotal));
    expect(m.first['r'], 'user');
    expect(m.last['r'], 'user');
    expect(m.last['c'], startsWith('الرسالة الحالية'));
    for (var i = 0; i < m.length; i++) {
      expect(m[i]['r'], i.isEven ? 'user' : 'assistant');
    }
    expect(m.length, lessThan(turns.length));
    // a long chat of maximum-size messages is also kept inside the total
    final big = <ChatTurn>[
      for (var i = 0; i < 30; i++) ChatTurn(i.isEven ? ChatRole.user : ChatRole.assistant, 'x' * 1000),
      const ChatTurn(ChatRole.user, 'y'),
    ];
    final mb = AssistantClient.buildMessages(big);
    expect(sumChars(mb), lessThanOrEqualTo(kAssistantMaxTotal));
    expect(mb.length, lessThanOrEqualTo(kAssistantMaxMessages));
    expect(mb.last['c'], 'y');
  });

  test('consecutive turns with the same role are collapsed so the proxy never sees user,user', () {
    final m = AssistantClient.buildMessages(const <ChatTurn>[
      ChatTurn(ChatRole.user, 'قديمة'),
      ChatTurn(ChatRole.user, 'جديدة'),
    ]);
    expect(m, <Map<String, String>>[
      <String, String>{'r': 'user', 'c': 'جديدة'},
    ]);
  });

  test('429 maps to limit or busy; other failures are clean errors and never throw', () async {
    final c = make(handler: (r) async => http.Response('{"error":"limit"}', 429));
    await c.setConsent(true);
    expect((await c.send(one, 'ar')).error, AssistantError.limit);
    expect((await make(handler: (r) async => http.Response('{"error":"busy"}', 429)).send(one, 'ar')).error, AssistantError.busy);
    expect((await make(handler: (r) async => http.Response('{"error":"quota"}', 503)).send(one, 'ar')).error, AssistantError.quota);
    expect((await make(handler: (r) async => http.Response('x', 502)).send(one, 'ar')).error, AssistantError.unavailable);
    expect((await make(handler: (r) async => http.Response('not json', 200)).send(one, 'ar')).error, AssistantError.unavailable);
    expect((await make(handler: (r) async => http.Response('{"reply":"  "}', 200)).send(one, 'ar')).error, AssistantError.unavailable);
    expect((await make(handler: (r) async => throw http.ClientException('offline')).send(one, 'ar')).error, AssistantError.offline);
  });

  test('a conversation must end with the user message', () async {
    final c = make();
    await c.setConsent(true);
    expect((await c.send(<ChatTurn>[const ChatTurn(ChatRole.assistant, 'x')], 'ar')).error, AssistantError.unavailable);
    expect((await c.send(<ChatTurn>[], 'ar')).error, AssistantError.unavailable);
    expect(sent, isEmpty);
  });

  test('its install id is separate from the usage-count id and neither is exported', () async {
    final c = make();
    final a = await c.installId();
    expect(await c.installId(), a);
    final u = await UsageCounter(settings: settings, endpoint: _url).installId();
    expect(u, isNot(a));
    for (final k in <String>[kAssistantConsentKey, kAssistantInstallIdKey]) {
      expect(LocalDatabase.isExportableSetting(k), isFalse, reason: k);
    }
  });

  test('the client source names no Anthropic and holds no API key', () {
    final src = File('lib/core/services/assistant_client.dart').readAsStringSync();
    expect(RegExp('anthropic|x-api-key|api_key|apikey', caseSensitive: false).hasMatch(src), isFalse);
  });
}
