/// مستودع دفتر الوصفات. يكتب `recipes` وحدها ولا يقرأ ميزة أخرى.
library glowara.repositories.recipe;

import 'package:sembast/sembast.dart';
import 'package:glowara/core/db/local_database.dart';
import 'package:glowara/core/models/recipe_models.dart';

class RecipeRepository {
  RecipeRepository(this._db);

  final LocalDatabase _db;

  static const String _store = 'recipes';

  Future<List<Recipe>> all(String userId) async {
    final list = await _db.list(_store, Recipe.fromJson, filter: Filter.equals('userId', userId));
    return list.whereType<Recipe>().toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  Future<Recipe?> byId(String userId, String id) async {
    final r = await _db.byId(_store, id, Recipe.fromJson);
    return r != null && r.userId == userId ? r : null;
  }

  String _cut(String s, int max) {
    final t = s.trim();
    return t.length > max ? t.substring(0, max) : t;
  }

  /// يحفظ وصفة (جديدة إن كان [id] فارغًا). العنوان مطلوب.
  Future<Recipe> save({
    required String userId,
    String? id,
    required String title,
    String ingredientsText = '',
    String steps = '',
    String notes = '',
    bool favorite = false,
    DateTime? now,
  }) async {
    final cleanTitle = _cut(title, kRecipeTitleMax);
    if (cleanTitle.isEmpty) throw StateError('empty title');
    final stamp = now ?? DateTime.now();
    final existing = id == null ? null : await byId(userId, id);
    if (existing == null && (await all(userId)).length >= kMaxRecipes) throw StateError('too many recipes');
    final r = Recipe(
      id: existing?.id ?? Recipe.newId(),
      userId: userId,
      title: cleanTitle,
      ingredients: parseIngredients(ingredientsText),
      steps: _cut(steps, kRecipeStepsMax),
      notes: _cut(notes, kRecipeNotesMax),
      favorite: favorite,
      createdAt: existing?.createdAt ?? stamp,
      updatedAt: stamp,
    );
    await _db.put(_store, r.id, r.toJson());
    return r;
  }

  Future<void> delete(String userId, String id) async {
    if (await byId(userId, id) != null) await _db.delete(_store, id);
  }
}
