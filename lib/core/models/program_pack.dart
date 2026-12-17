/// حزمة برنامج من جهة شريكة: ملف نصّي بسيط تلصقه المستخدمة وتراجعه قبل الإضافة.
/// نصّ فقط: لا روابط ولا شيفرة ولا صور، وهي لا تقرأ أي بيانات من التطبيق.
///
/// الصيغة:
/// ```
/// GLOWARA-PACK 1
/// issuer: اسم الجهة
/// title: عنوان البرنامج
/// intro: وصف قصير
/// 1. الخطوة الأولى
/// 2. الخطوة الثانية
/// ```
library glowara.models.program_pack;

import 'package:glowara/core/models/program_models.dart';

const int kPackMaxBytes = 8000;
const int kPackMinSteps = 3;
const int kPackMaxSteps = 30;
const int kPackMaxPerUser = 10;
const int kPackIssuerMax = 40;
const int kPackTitleMax = 60;
const int kPackIntroMax = 300;
const int kPackStepMax = 200;

enum PackError { tooBig, header, issuer, title, intro, steps, stepText, forbidden }

class PackParseResult {
  const PackParseResult.ok(this.pack) : error = null;
  const PackParseResult.fail(this.error) : pack = null;
  final ProgramPack? pack;
  final PackError? error;
}

class ProgramPack {
  const ProgramPack({required this.id, required this.issuer, required this.title, required this.intro, required this.steps});

  final String id;
  final String issuer;
  final String title;
  final String intro;
  final List<String> steps;

  ProgramDef toDef() => ProgramDef(
        id: id,
        issuer: issuer,
        title: <String, String>{'ar': title, 'en': title},
        intro: <String, String>{'ar': intro, 'en': intro},
        steps: <Map<String, String>>[
          for (final t in steps) <String, String>{'ar': t, 'en': t},
        ],
      );

  Map<String, dynamic> toJson(String userId) => <String, dynamic>{
        'id': '${userId}_$id',
        'userId': userId,
        'packId': id,
        'issuer': issuer,
        'title': title,
        'intro': intro,
        'steps': steps,
      };

  static ProgramPack? fromJson(Map<String, dynamic> j) {
    final id = j['packId'];
    final issuer = j['issuer'];
    final title = j['title'];
    final intro = j['intro'];
    final steps = j['steps'];
    if (id is! String || issuer is! String || title is! String || intro is! String || steps is! List) return null;
    final list = <String>[for (final x in steps) if (x is String) x];
    if (list.length < kPackMinSteps || list.length > kPackMaxSteps) return null;
    return ProgramPack(id: id, issuer: issuer, title: title, intro: intro, steps: list);
  }
}

/// معرّف ثابت من المحتوى (FNV-1a): نفس الحزمة تعطي نفس المعرّف، بلا شرطة سفلية.
String packIdFor(String normalized) {
  var h = 0x811c9dc5;
  for (final u in normalized.codeUnits) {
    h ^= u;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return 'pk${h.toRadixString(16).padLeft(8, '0')}';
}

final RegExp _forbidden = RegExp(r'(https?:|www\.|://|[<>{}\[\]\\`@]|javascript:|\.(com|org|net|io|app)\b)', caseSensitive: false);
final RegExp _stepLine = RegExp(r'^(\d{1,2})[.)\-]\s*(.+)$');

/// يحلّل نص الحزمة بصرامة؛ أي مخالفة ترفض الحزمة كلّها.
PackParseResult parseProgramPack(String raw) {
  if (raw.length > kPackMaxBytes) return const PackParseResult.fail(PackError.tooBig);
  final lines = raw.replaceAll('\r', '').split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  if (lines.isEmpty || lines.first != 'GLOWARA-PACK 1') return const PackParseResult.fail(PackError.header);
  if (_forbidden.hasMatch(raw)) return const PackParseResult.fail(PackError.forbidden);
  String? issuer, title, intro;
  final steps = <String>[];
  for (final l in lines.skip(1)) {
    if (l.startsWith('issuer:')) {
      issuer ??= l.substring(7).trim();
    } else if (l.startsWith('title:')) {
      title ??= l.substring(6).trim();
    } else if (l.startsWith('intro:')) {
      intro ??= l.substring(6).trim();
    } else {
      final m = _stepLine.firstMatch(l);
      if (m == null) return const PackParseResult.fail(PackError.stepText);
      if (int.parse(m.group(1)!) != steps.length + 1) return const PackParseResult.fail(PackError.steps);
      steps.add(m.group(2)!.trim());
    }
  }
  if (issuer == null || issuer.isEmpty || issuer.length > kPackIssuerMax) return const PackParseResult.fail(PackError.issuer);
  if (title == null || title.isEmpty || title.length > kPackTitleMax) return const PackParseResult.fail(PackError.title);
  if (intro == null || intro.isEmpty || intro.length > kPackIntroMax) return const PackParseResult.fail(PackError.intro);
  if (steps.length < kPackMinSteps || steps.length > kPackMaxSteps) return const PackParseResult.fail(PackError.steps);
  if (steps.any((t) => t.isEmpty || t.length > kPackStepMax)) return const PackParseResult.fail(PackError.stepText);
  final normalized = '$issuer|$title|$intro|${steps.join('|')}';
  return PackParseResult.ok(ProgramPack(id: packIdFor(normalized), issuer: issuer, title: title, intro: intro, steps: steps));
}
