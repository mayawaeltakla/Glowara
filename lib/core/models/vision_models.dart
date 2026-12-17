/// لوحة الرؤية: بطاقات صغيرة تجمع ما تتمنين أن تعيشيه (كلمة أو جملة مع صورة اختيارية).
/// على الجهاز فقط. بلا نقاط ولا مواعيد ولا تقييم. الصور تُحفظ في مجموعة `images`.
library glowara.models.vision;

import 'package:glowara/core/models/app_models.dart' show uniqueId;

const int kVisionTextMax = 60;
const int kMaxVisionItems = 12;
const int kVisionTones = 6;

class VisionItem {
  const VisionItem({required this.id, required this.userId, required this.text, this.tone = 0, required this.createdAt, required this.updatedAt});

  final String id;
  final String userId;
  final String text;

  /// رقم لون البطاقة 0..5 (الألوان تُختار من الثيم في الواجهة).
  final int tone;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'userId': userId,
        'text': text,
        'tone': tone,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  static VisionItem? fromJson(Map<String, dynamic> j) {
    final id = j['id'];
    final userId = j['userId'];
    final text = j['text'];
    if (id is! String || userId is! String || text is! String) return null;
    final tone = j['tone'];
    return VisionItem(
      id: id,
      userId: userId,
      text: text,
      tone: tone is int && tone >= 0 && tone < kVisionTones ? tone : 0,
      createdAt: DateTime.tryParse('${j['createdAt']}')?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt: DateTime.tryParse('${j['updatedAt']}')?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  static String newId() => uniqueId();
}
