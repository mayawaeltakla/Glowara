/// دفتر وصفاتي: قائمة وبحث ومفضّلة، وشاشة تحرير الوصفة مع نسخ المكوّنات.
library glowara.feature.recipes;

import 'package:glowara/core/theme/glow_domains.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/models/recipe_models.dart';
import 'package:glowara/core/repositories/recipe_repository.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';
import 'package:go_router/go_router.dart';

class RecipesScreen extends StatefulWidget {
  const RecipesScreen({super.key});

  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  bool _didLoad = false;
  bool _loading = true;
  Object? _error;
  List<Recipe> _items = const <Recipe>[];
  String _query = '';
  bool _onlyFav = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didLoad) return;
    _didLoad = true;
    _load();
  }

  Future<void> _load() async {
    final state = AppState.of(context);
    try {
      final list = await RecipeRepository(state.db).all(state.userId);
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e;
      });
    }
  }

  Future<void> _open(String id) async {
    await context.push('/recipes/recipe/$id');
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    final q = _query.trim().toLowerCase();
    final shown = _items.where((r) => (!_onlyFav || r.favorite) && (q.isEmpty || r.title.toLowerCase().contains(q))).toList();
    return GlowPage(
      title: context.tr('rcTitle'),
      fab: FloatingActionButton.extended(key: const Key('rc-add'), onPressed: () => _open('new'), icon: const Icon(Icons.add), label: Text(context.tr('rcAdd'))),
      child: _error != null
          ? GlowErrorView(message: context.tr('rcLoadError'), onRetry: _load)
          : ListView(
              children: <Widget>[
                if (_loading) const LinearProgressIndicator(minHeight: 2),
                if (_items.isNotEmpty) ...<Widget>[
                  TextField(key: const Key('rc-search'), onChanged: (v) => setState(() => _query = v), decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.tr('search'))),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: <Widget>[
                      FilterChip(key: const Key('rc-fav-filter'), label: Text(context.tr('rcFavorites')), selected: _onlyFav, onSelected: (v) => setState(() => _onlyFav = v)),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                if (!_loading && _items.isEmpty) Text(context.tr('rcEmpty'), key: const Key('rc-empty'), style: TextStyle(color: c.onSurfaceVariant, height: 1.7)),
                if (_items.isNotEmpty && shown.isEmpty) Text(context.tr('rcNoMatch'), key: const Key('rc-no-match'), style: TextStyle(color: c.onSurfaceVariant)),
                for (final r in shown)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GlowCard(
                      key: Key('rc-card-${r.id}'),
                      onTap: () => _open(r.id),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(r.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                                const SizedBox(height: 2),
                                Text(context.tr('rcIngCount').replaceAll('{n}', '${r.ingredients.length}'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption)),
                              ],
                            ),
                          ),
                          if (r.favorite) Icon(Icons.favorite, color: c.primary, size: 18),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 72),
              ],
            ),
    );
  }
}

class RecipeScreen extends StatefulWidget {
  const RecipeScreen({super.key, required this.recipeId});

  final String recipeId;

  @override
  State<RecipeScreen> createState() => _RecipeScreenState();
}

class _RecipeScreenState extends State<RecipeScreen> {
  final _title = TextEditingController();
  final _ingredients = TextEditingController();
  final _steps = TextEditingController();
  final _notes = TextEditingController();
  bool _favorite = false;
  bool _didLoad = false;
  bool _loading = true;
  Recipe? _existing;
  String? _error;

  bool get _isNew => widget.recipeId == 'new';

  @override
  void dispose() {
    _title.dispose();
    _ingredients.dispose();
    _steps.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didLoad) return;
    _didLoad = true;
    _load();
  }

  Future<void> _load() async {
    if (_isNew) {
      setState(() => _loading = false);
      return;
    }
    final state = AppState.of(context);
    final r = await RecipeRepository(state.db).byId(state.userId, widget.recipeId);
    if (!mounted) return;
    setState(() {
      _existing = r;
      if (r != null) {
        _title.text = r.title;
        _ingredients.text = r.ingredients.join('\n');
        _steps.text = r.steps;
        _notes.text = r.notes;
        _favorite = r.favorite;
      }
      _loading = false;
    });
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      setState(() => _error = context.tr('rcNeedTitle'));
      return;
    }
    final state = AppState.of(context);
    try {
      await RecipeRepository(state.db).save(
        userId: state.userId,
        id: _existing?.id,
        title: _title.text,
        ingredientsText: _ingredients.text,
        steps: _steps.text,
        notes: _notes.text,
        favorite: _favorite,
      );
    } on StateError {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('rcTooMany'))));
      return;
    }
    if (mounted) context.pop();
  }

  Future<void> _copy() async {
    final r = Recipe(
      id: 'tmp',
      userId: 'tmp',
      title: _title.text.trim(),
      ingredients: parseIngredients(_ingredients.text),
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    final messenger = ScaffoldMessenger.of(context);
    final done = context.tr('copied');
    await Clipboard.setData(ClipboardData(text: ingredientsAsText(r)));
    messenger.showSnackBar(SnackBar(content: Text(done)));
  }

  Future<void> _delete() async {
    final state = AppState.of(context);
    final ok = await showConfirmDialog(context, title: context.tr('rcDelete'), message: context.tr('rcDeleteConfirm'));
    if (!ok || !mounted) return;
    await RecipeRepository(state.db).delete(state.userId, widget.recipeId);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return GlowPage(
      title: context.tr(_isNew ? 'rcNew' : 'rcEdit'),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: <Widget>[
                TextField(key: const Key('rc-title'), controller: _title, maxLength: kRecipeTitleMax, decoration: InputDecoration(labelText: context.tr('rcName'), errorText: _error)),
                const SizedBox(height: 8),
                TextField(key: const Key('rc-ingredients'), controller: _ingredients, minLines: 4, maxLines: 10, decoration: InputDecoration(labelText: context.tr('rcIngredients'), hintText: context.tr('rcIngredientsHint'), alignLabelWithHint: true)),
                Align(alignment: AlignmentDirectional.centerEnd, child: TextButton.icon(key: const Key('rc-copy'), onPressed: _copy, icon: const Icon(Icons.copy_outlined, size: 16), label: Text(context.tr('rcCopy')))),
                const SizedBox(height: 4),
                TextField(key: const Key('rc-steps'), controller: _steps, minLines: 4, maxLines: 14, maxLength: kRecipeStepsMax, decoration: InputDecoration(labelText: context.tr('rcSteps'), alignLabelWithHint: true)),
                const SizedBox(height: 8),
                TextField(key: const Key('rc-notes'), controller: _notes, minLines: 2, maxLines: 5, maxLength: kRecipeNotesMax, decoration: InputDecoration(labelText: context.tr('rcNotes'), alignLabelWithHint: true)),
                Row(children: <Widget>[Expanded(child: Text(context.tr('rcFavorite'))), Switch(key: const Key('rc-fav'), value: _favorite, onChanged: (v) => setState(() => _favorite = v))]),
                const SizedBox(height: 8),
                FilledButton(key: const Key('rc-save'), onPressed: _save, child: Text(context.tr('save'))),
                if (!_isNew) TextButton(key: const Key('rc-delete'), onPressed: _delete, child: Text(context.tr('rcDelete'))),
                const SizedBox(height: 24),
              ],
            ),
    );
  }
}
