/// دفتر وصفاتي: وصفات تكتبينها بنفسك (مكوّنات وخطوات وملاحظات). على الجهاز فقط.
library glowara.models.recipe;

import 'package:glowara/core/models/app_models.dart' show uniqueId;

const int kRecipeTitleMax = 80;
const int kRecipeIngredientMax = 80;
const int kRecipeMaxIngredients = 40;
const int kRecipeStepsMax = 3000;
const int kRecipeNotesMax = 500;
const int kMaxRecipes = 200;

class Recipe {
  const Recipe({
    required this.id,
    required this.userId,
    required this.title,
    this.ingredients = const <String>[],
    this.steps = '',
    this.notes = '',
    this.favorite = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String title;
  final List<String> ingredients;
  final String steps;
  final String notes;
  final bool favorite;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'userId': userId,
        'title': title,
        'ingredients': ingredients,
        'steps': steps,
        'notes': notes,
        'favorite': favorite,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  static Recipe? fromJson(Map<String, dynamic> j) {
    final id = j['id'];
    final userId = j['userId'];
    final title = j['title'];
    if (id is! String || userId is! String || title is! String) return null;
    final ing = j['ingredients'];
    return Recipe(
      id: id,
      userId: userId,
      title: title,
      ingredients: ing is List ? <String>[for (final x in ing) if (x is String) x] : const <String>[],
      steps: j['steps'] is String ? j['steps'] as String : '',
      notes: j['notes'] is String ? j['notes'] as String : '',
      favorite: j['favorite'] == true,
      createdAt: DateTime.tryParse('${j['createdAt']}')?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt: DateTime.tryParse('${j['updatedAt']}')?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  static String newId() => uniqueId();
}

/// يحوّل نصًا متعدد الأسطر إلى مكوّنات: يقصّ الفراغات والرموز في أول السطر، يحذف الفارغ
/// والمكرر حرفيًا، ويقصّ الطويل ويحدّ العدد.
List<String> parseIngredients(String raw) {
  final out = <String>[];
  for (final line in raw.split(RegExp(r'[\r\n]+'))) {
    var t = line.trim().replaceFirst(RegExp(r'^[-•*·]+\s*'), '').trim();
    if (t.isEmpty) continue;
    if (t.length > kRecipeIngredientMax) t = t.substring(0, kRecipeIngredientMax);
    if (!out.contains(t)) out.add(t);
    if (out.length >= kRecipeMaxIngredients) break;
  }
  return out;
}

/// نص قائمة المكوّنات للنسخ (سطر لكل مكوّن، مع عنوان الوصفة).
String ingredientsAsText(Recipe r) => <String>[r.title, ...r.ingredients.map((i) => '• $i')].join('\n');
