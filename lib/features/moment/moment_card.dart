/// بطاقة لحظة غلوارا: صورة جميلة بسطر المستخدمة وعبارة لطيفة. بلا أرقام.
/// تُشارَك صورةً فقط حين تضغط المستخدمة «مشاركة».
library glowara.feature.moment.card;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:glowara/core/theme/glow_domains.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:glowara/core/theme/app_theme.dart';
import 'package:share_plus/share_plus.dart';

/// فصل الالتقاط والمشاركة ليُستبدلا في الاختبارات.
class MomentSharer {
  const MomentSharer();

  Future<Uint8List?> capture(GlobalKey boundaryKey) async {
    final ctx = boundaryKey.currentContext;
    if (ctx == null) return null;
    final boundary = ctx.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  Future<void> share(Uint8List png, String name) => SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile.fromData(png, mimeType: 'image/png', name: name)],
          fileNameOverrides: <String>[name],
        ),
      );
}

class MomentCard extends StatelessWidget {
  const MomentCard({
    super.key,
    required this.boundaryKey,
    required this.kindLabel,
    required this.line,
    required this.dateLabel,
    required this.phrase,
  });

  final GlobalKey boundaryKey;
  final String kindLabel;
  final String line;
  final String dateLabel;
  final String phrase;

  @override
  Widget build(BuildContext context) {
    final c = context.glowColors;
    return RepaintBoundary(
      key: boundaryKey,
      child: AspectRatio(
        aspectRatio: 4 / 5,
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[c.blush, c.lilac, c.primaryContainer],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(kindLabel, key: const Key('moment-card-kind'), style: TextStyle(color: c.onSurface.withValues(alpha: 0.7), fontSize: GlowType.groupTitle, letterSpacing: 0.4)),
              const Spacer(),
              Text(
                line,
                key: const Key('moment-card-line'),
                style: TextStyle(color: c.onSurface, fontSize: 26, height: 1.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 18),
              Text(phrase, key: const Key('moment-card-phrase'), style: TextStyle(color: c.onSurface.withValues(alpha: 0.75), fontSize: GlowType.rowTitle, height: 1.5)),
              const Spacer(),
              Row(
                children: <Widget>[
                  Expanded(child: Text(dateLabel, style: TextStyle(color: c.onSurface.withValues(alpha: 0.6), fontSize: GlowType.caption))),
                  Text('Glowara', style: TextStyle(color: c.onSurface.withValues(alpha: 0.8), fontWeight: FontWeight.w700, letterSpacing: 1)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
