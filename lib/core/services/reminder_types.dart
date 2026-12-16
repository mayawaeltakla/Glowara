/// أنواع مشتركة للتذكيرات الفردية (مثل تذكير موعد) بين المستودعات والمجدول.
library glowara.services.reminder_types;

/// تذكير لمرة واحدة في لحظة محددة.
class OneOffReminder {
  const OneOffReminder({required this.id, required this.at, required this.title, required this.body});

  final int id;
  final DateTime at;
  final String title;
  final String body;
}
