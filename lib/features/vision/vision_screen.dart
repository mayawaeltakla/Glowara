/// لوحة الرؤية: شبكة بطاقات (كلمة أو جملة مع صورة اختيارية) وشاشة تحرير البطاقة.
library glowara.feature.vision;

import 'package:glowara/core/theme/glow_domains.dart';
import 'package:flutter/material.dart';
import 'package:glowara/core/localization/app_localizations.dart';
import 'package:glowara/core/models/vision_models.dart';
import 'package:glowara/core/repositories/image_repository.dart';
import 'package:glowara/core/repositories/vision_repository.dart';
import 'package:glowara/core/state/app_state.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:glowara/core/widgets/glow_widgets.dart';
import 'package:glowara/core/widgets/photo_slot.dart';
import 'package:go_router/go_router.dart';

/// ألوان البطاقات: ناعمة وشفافة جزئيًا لتناسب الثيم الفاتح والداكن.
const List<Color> kVisionColors = <Color>[
  Color(0x33E8A5B5),
  Color(0x33A5C8E8),
  Color(0x33B5E8A5),
  Color(0x33E8D6A5),
  Color(0x33C9A5E8),
  Color(0x33A5E8D6),
];

class VisionScreen extends StatefulWidget {
  const VisionScreen({super.key});

  @override
  State<VisionScreen> createState() => _VisionScreenState();
}

class _VisionScreenState extends State<VisionScreen> {
  bool _didLoad = false;
  bool _loading = true;
  Object? _error;
  List<VisionItem> _items = const <VisionItem>[];
  Map<String, StoredPhoto> _photos = const <String, StoredPhoto>{};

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
      final items = await VisionRepository(state.db).all(state.userId);
      final images = ImageRepository(state.db);
      final photos = <String, StoredPhoto>{};
      for (final i in items) {
        final p = await images.get(state.userId, i.id);
        if (p != null) photos[i.id] = p;
      }
      if (!mounted) return;
      setState(() {
        _items = items;
        _photos = photos;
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
    await context.push('/vision/item/$id');
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    return GlowPage(
      title: context.tr('vbTitle'),
      fab: FloatingActionButton.extended(key: const Key('vb-add'), onPressed: () => _open('new'), icon: const Icon(Icons.add), label: Text(context.tr('vbAdd'))),
      child: _error != null
          ? GlowErrorView(message: context.tr('vbLoadError'), onRetry: _load)
          : ListView(
              children: <Widget>[
                if (_loading) const LinearProgressIndicator(minHeight: 2),
                Text(context.tr('vbNote'), key: const Key('vb-note'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption, height: 1.6)),
                const SizedBox(height: 12),
                if (!_loading && _items.isEmpty) Text(context.tr('vbEmpty'), key: const Key('vb-empty'), style: TextStyle(color: c.onSurfaceVariant, height: 1.7)),
                LayoutBuilder(
                  builder: (context, box) {
                    final w = (box.maxWidth - 10) / 2;
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: <Widget>[for (final i in _items) SizedBox(width: w, child: _tile(i, _photos[i.id], c))],
                    );
                  },
                ),
                const SizedBox(height: 72),
              ],
            ),
    );
  }

  Widget _tile(VisionItem i, StoredPhoto? photo, GlowColors c) {
    return GestureDetector(
      key: Key('vb-tile-${i.id}'),
      onTap: () => _open(i.id),
      child: Container(
        decoration: BoxDecoration(color: kVisionColors[i.tone], borderRadius: BorderRadius.circular(18), border: Border.all(color: c.border)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (photo != null)
              Image.memory(photo.bytes, key: Key('vb-photo-${i.id}'), height: 120, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox(height: 60, child: Icon(Icons.broken_image_outlined))),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(i.text, textAlign: TextAlign.center, style: const TextStyle(fontSize: GlowType.rowTitle, fontWeight: FontWeight.w600, height: 1.5)),
            ),
          ],
        ),
      ),
    );
  }
}

class VisionItemScreen extends StatefulWidget {
  const VisionItemScreen({super.key, required this.itemId});

  final String itemId;

  @override
  State<VisionItemScreen> createState() => _VisionItemScreenState();
}

class _VisionItemScreenState extends State<VisionItemScreen> {
  final _text = TextEditingController();
  int _tone = 0;
  bool _didLoad = false;
  bool _loading = true;
  VisionItem? _item;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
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
    if (widget.itemId == 'new') {
      setState(() => _loading = false);
      return;
    }
    final state = AppState.of(context);
    final v = await VisionRepository(state.db).byId(state.userId, widget.itemId);
    if (!mounted) return;
    setState(() {
      _item = v;
      if (v != null) {
        _text.text = v.text;
        _tone = v.tone;
      }
      _loading = false;
    });
  }

  Future<void> _save() async {
    if (_text.text.trim().isEmpty) {
      setState(() => _error = context.tr('vbNeedText'));
      return;
    }
    final state = AppState.of(context);
    final wasNew = _item == null;
    try {
      final saved = await VisionRepository(state.db).save(userId: state.userId, id: _item?.id, text: _text.text, tone: _tone);
      if (!mounted) return;
      setState(() {
        _item = saved;
        _error = null;
      });
    } on StateError {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('vbTooMany'))));
      return;
    }
    if (!mounted) return;
    // بعد أول حفظ تبقى الشاشة مفتوحة لتظهر خانة الصورة (تحتاج معرّف البطاقة).
    if (wasNew) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('vbSavedAddPhoto'))));
    } else {
      context.pop();
    }
  }

  Future<void> _delete() async {
    final state = AppState.of(context);
    final ok = await showConfirmDialog(context, title: context.tr('vbDelete'), message: context.tr('vbDeleteConfirm'));
    if (!ok || !mounted) return;
    await VisionRepository(state.db).delete(state.userId, _item!.id);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    return GlowPage(
      title: context.tr(_item == null ? 'vbNew' : 'vbEdit'),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: <Widget>[
                TextField(key: const Key('vb-text'), controller: _text, maxLength: kVisionTextMax, decoration: InputDecoration(labelText: context.tr('vbWhat'), hintText: context.tr('vbHint'), errorText: _error)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: <Widget>[
                    for (var t = 0; t < kVisionTones; t++)
                      GestureDetector(
                        key: Key('vb-tone-$t'),
                        onTap: () => setState(() => _tone = t),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: kVisionColors[t], border: Border.all(color: _tone == t ? c.primary : c.border, width: _tone == t ? 2.5 : 1)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_item != null) PhotoSlot(ownerKind: 'vision', ownerId: _item!.id) else Text(context.tr('vbPhotoAfterSave'), key: const Key('vb-photo-hint'), style: TextStyle(color: c.onSurfaceVariant, fontSize: GlowType.caption)),
                const SizedBox(height: 12),
                FilledButton(key: const Key('vb-save'), onPressed: _save, child: Text(context.tr('save'))),
                if (_item != null) TextButton(key: const Key('vb-delete'), onPressed: _delete, child: Text(context.tr('vbDelete'))),
                const SizedBox(height: 24),
              ],
            ),
    );
  }
}
