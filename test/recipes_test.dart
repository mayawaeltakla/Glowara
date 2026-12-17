import 'package:flutter_test/flutter_test.dart';
import 'package:glowara/core/models/recipe_models.dart';
import 'package:glowara/core/repositories/recipe_repository.dart';

import 'support/test_db.dart';

void main() {
  test('parseIngredients trims, strips bullets, drops empties and duplicates, caps length and count', () {
    expect(parseIngredients('- عدس\n• أرز\n  * بصل  \n\n\nعدس'), <String>['عدس', 'أرز', 'بصل']);
    expect(parseIngredients('a' * 200).single.length, kRecipeIngredientMax);
    final many = List<String>.generate(60, (i) => 'x$i').join('\n');
    expect(parseIngredients(many).length, kRecipeMaxIngredients);
    expect(parseIngredients('   \n  '), isEmpty);
  });

  test('ingredientsAsText gives title and bullet lines', () {
    final r = Recipe(id: 'i', userId: 'u', title: 'مجدرة', ingredients: const <String>['عدس', 'أرز'], createdAt: DateTime(2026), updatedAt: DateTime(2026));
    expect(ingredientsAsText(r), 'مجدرة\n• عدس\n• أرز');
  });

  test('repository: save, update keeps createdAt, title required, caps, isolation, delete', () async {
    final db = await openTestDatabase();
    final repo = RecipeRepository(db);
    final a = await repo.save(userId: 'u1', title: '  ${'ب' * 200}  ', ingredientsText: 'x', steps: 's' * 5000, notes: 'n' * 900, now: DateTime(2026, 1, 1));
    expect(a.title.length, kRecipeTitleMax);
    expect(a.steps.length, kRecipeStepsMax);
    expect(a.notes.length, kRecipeNotesMax);
    final b = await repo.save(userId: 'u1', id: a.id, title: 'new', now: DateTime(2026, 2, 1));
    expect(b.id, a.id);
    expect(b.createdAt, a.createdAt);
    expect(b.updatedAt.isAfter(a.updatedAt), true);
    await expectLater(repo.save(userId: 'u1', title: '  '), throwsStateError);
    expect(await repo.byId('u2', a.id), isNull);
    expect(await repo.all('u2'), isEmpty);
    await repo.delete('u2', a.id);
    expect(await repo.byId('u1', a.id), isNotNull);
    await repo.delete('u1', a.id);
    expect(await repo.byId('u1', a.id), isNull);
  });

  test('a user cannot overwrite another user\'s recipe by id', () async {
    final db = await openTestDatabase();
    final repo = RecipeRepository(db);
    final a = await repo.save(userId: 'u1', title: 'mine');
    final other = await repo.save(userId: 'u2', id: a.id, title: 'theirs');
    expect(other.id, isNot(a.id));
    expect((await repo.byId('u1', a.id))!.title, 'mine');
  });
}
