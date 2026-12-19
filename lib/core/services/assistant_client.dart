/// مساعد غلوارا الذكي (اختياري وبموافقة صريحة). يرسل ما تكتبه المستخدمة في شاشة
/// المحادثة فقط إلى وكيل تملكه صاحبة المشروع، وهو يمرّره إلى Cloudflare Workers AI (خطة مجانية).
///
/// لا يُرسل أبدًا: مهام أو عادات أو مذكرات أو مزاج أو عبادة أو ركني أو أي بيانات من
/// التطبيق، ولا اسمها ولا بريدها. المعرّف المرسل عشوائي ومنفصل عن معرّف عدّ الاستخدام
/// ولا يرتبط بحساب. المحادثة تبقى في ذاكرة الشاشة فقط ولا تُحفظ على الجهاز.
///
/// معطّل تمامًا ما لم يُبنَ التطبيق بعنوان وكيل (`--dart-define=GLOWARA_ASSISTANT_URL=...`).
library glowara.services.assistant_client;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:glowara/core/repositories/settings_repository.dart';
import 'package:http/http.dart' as http;

const String kAssistantUrl = String.fromEnvironment('GLOWARA_ASSISTANT_URL');

const String kAssistantConsentKey = 'assistant_consent';
const String kAssistantInstallIdKey = 'assistant_install_id';

/// حدود يقبلها الوكيل (تطابق tool/assistant-proxy/lib.js).
const int kAssistantMaxChars = 1000;
const int kAssistantMaxMessages = 11; // رقم فردي: تبدأ وتنتهي برسالة من المستخدمة.
const int kAssistantMaxTotal = 6000; // مجموع أحرف كل الرسائل المرسلة (MAX_TOTAL في lib.js).

enum ChatRole { user, assistant }

class ChatTurn {
  const ChatTurn(this.role, this.text);
  final ChatRole role;
  final String text;
}

enum AssistantError { limit, busy, quota, offline, unavailable }

class AssistantResult {
  const AssistantResult.ok(String this.reply) : error = null;
  const AssistantResult.fail(AssistantError this.error) : reply = null;
  final String? reply;
  final AssistantError? error;
}

class AssistantClient {
  AssistantClient({
    required SettingsRepository settings,
    String? endpoint,
    http.Client? client,
    Random? random,
  })  : _settings = settings,
        endpoint = endpoint ?? debugEndpoint ?? kAssistantUrl,
        _client = client,
        _random = random ?? Random.secure();

  /// للاختبارات فقط.
  static String? debugEndpoint;

  /// هل هذا البناء يحمل عنوان وكيل صالحًا (يقرّر ظهور المدخل في التطبيق).
  static bool get available => _valid(debugEndpoint ?? kAssistantUrl);

  static bool _valid(String url) {
    final uri = Uri.tryParse(url);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  }

  final SettingsRepository _settings;
  final String endpoint;
  final http.Client? _client;
  final Random _random;

  bool get configured => _valid(endpoint);

  Future<bool> hasConsent() async => await _settings.get<String>(kAssistantConsentKey) == '1';

  Future<void> setConsent(bool granted) => _settings.set(kAssistantConsentKey, granted ? '1' : '0');

  Future<String> installId() async {
    final existing = await _settings.get<String>(kAssistantInstallIdKey);
    if (existing != null && RegExp(r'^[0-9a-f]{32}$').hasMatch(existing)) return existing;
    final id = List<String>.generate(16, (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    await _settings.set(kAssistantInstallIdKey, id);
    return id;
  }

  /// يجهّز الرسائل للوكيل بما يطابق `validateChat` في الوكيل:
  /// - يقصّ كل نص إلى [kAssistantMaxChars].
  /// - يضمن التناوب (رسالتان متتاليتان بالدور نفسه تُختزلان إلى الأحدث).
  /// - يقتصر على آخر [kAssistantMaxMessages] رسالة.
  /// - يحذف الأقدم عند تجاوز المجموع [kAssistantMaxTotal] حرفًا، لا الرسالة الحالية.
  /// - يبدأ وينتهي برسالة من المستخدمة.
  static List<Map<String, String>> buildMessages(List<ChatTurn> turns) {
    final alternating = <ChatTurn>[];
    for (final t in turns) {
      if (alternating.isNotEmpty && alternating.last.role == t.role) alternating.removeLast();
      alternating.add(t);
    }
    var recent = alternating.length > kAssistantMaxMessages
        ? alternating.sublist(alternating.length - kAssistantMaxMessages)
        : alternating;
    String clip(String x) => x.length > kAssistantMaxChars ? x.substring(0, kAssistantMaxChars) : x;
    int total(List<ChatTurn> l) => l.fold<int>(0, (n, t) => n + clip(t.text).length);
    while (recent.length > 1 && total(recent) > kAssistantMaxTotal) {
      recent = recent.sublist(1);
    }
    while (recent.isNotEmpty && recent.first.role != ChatRole.user) {
      recent = recent.sublist(1);
    }
    return <Map<String, String>>[
      for (final t in recent) <String, String>{'r': t.role == ChatRole.user ? 'user' : 'assistant', 'c': clip(t.text)},
    ];
  }

  /// يرسل المحادثة (آخر رسالة منها من المستخدمة) ويرجع الرد أو سبب الفشل. لا يرمي أبدًا.
  Future<AssistantResult> send(List<ChatTurn> turns, String locale) async {
    if (!configured || turns.isEmpty || turns.last.role != ChatRole.user) {
      return const AssistantResult.fail(AssistantError.unavailable);
    }
    if (!await hasConsent()) return const AssistantResult.fail(AssistantError.unavailable);
    final client = _client ?? http.Client();
    try {
      final body = jsonEncode(<String, Object>{
        'id': await installId(),
        'l': locale == 'ar' ? 'ar' : 'en',
        'm': buildMessages(turns),
      });
      final res = await client
          .post(Uri.parse(endpoint), headers: const <String, String>{'Content-Type': 'text/plain;charset=UTF-8'}, body: body)
          .timeout(const Duration(seconds: 40));
      // نفدت الحصة المجانية اليومية للمزوّد: المساعد متوقف مؤقتًا حتى الغد (لا بديل مدفوعًا).
      if (res.body.contains('"quota"')) return const AssistantResult.fail(AssistantError.quota);
      if (res.body.contains('"busy"')) return const AssistantResult.fail(AssistantError.busy);
      if (res.statusCode == 429) return const AssistantResult.fail(AssistantError.limit);
      if (res.statusCode < 200 || res.statusCode >= 300) return const AssistantResult.fail(AssistantError.unavailable);
      final reply = (jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>)['reply'];
      if (reply is! String || reply.trim().isEmpty) return const AssistantResult.fail(AssistantError.unavailable);
      return AssistantResult.ok(reply.trim());
    } on TimeoutException {
      return const AssistantResult.fail(AssistantError.offline);
    } on http.ClientException {
      return const AssistantResult.fail(AssistantError.offline);
    } catch (_) {
      return const AssistantResult.fail(AssistantError.unavailable);
    } finally {
      if (_client == null) client.close();
    }
  }
}
