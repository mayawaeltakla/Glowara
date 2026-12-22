/// تنقل موحّد: التبويبات الخمسة وجهات تُبدَّل بينها (go)، وكل ما عداها صفحات تُدفع (push).
library glowara.navigation;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// مسارات التبويبات بالترتيب (اليوم، عبادتي، تخطيطي، عنايتي، استكشاف).
const List<String> kTabPaths = <String>['/', '/worship', '/tasks', '/care', '/explore'];

/// هل هذا المسار (بدون المعاملات) أحد التبويبات؟
bool isTabRoute(String route) {
  final path = Uri.tryParse(route)?.path ?? route;
  return kTabPaths.contains(path);
}

/// يُزاد عند العودة إلى تبويب «اليوم» ليُحدّث الرئيسية بياناتها.
final ValueNotifier<int> homeFocusTick = ValueNotifier<int>(0);

/// يفتح [route]: تبويب → تبديل (دون نسخة ثانية فوقه)، وغيره → صفحة فوق التبويبات.
Future<void> openRoute(BuildContext context, String route) async {
  if (isTabRoute(route)) {
    context.go(route);
    return;
  }
  await context.push<Object?>(route);
}
