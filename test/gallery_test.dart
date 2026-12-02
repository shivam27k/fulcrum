// Renders every exercise to build/gallery/*.png so the poses can be looked at.
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/data/catalog.dart';
import 'package:gym_app/ui/figure.dart';
import 'package:gym_app/ui/theme.dart';

void main() {
  testWidgets('gallery', (t) async {
    await t.runAsync(() async {
      Directory('build/gallery').createSync(recursive: true);
      const w = 190.0, h = 190.0;
      for (var page = 0; page < 7; page++) {
        final rec = ui.PictureRecorder(), c = Canvas(rec);
        c.drawColor(Colors.white, BlendMode.src);
        for (var r = 0; r < 8; r++) {
          if (page * 8 + r >= builtIn.length) break;
          final e = builtIn[page * 8 + r];
          final m = e.motion;
          final tEnd = m.still + .01;
          var k = 0;
          for (final time in [0.0, tEnd]) {
            for (final yaw in [0.0, 1.5708, .7854]) {
              c.save();
              c.translate(k * w, r * h);
              c.clipRect(const Rect.fromLTWH(0, 0, w, h));
              FigurePainter(e, ValueNotifier(time), yaw, Palette.light).paint(c, const Size(w, h));
              c.restore();
              k++;
            }
          }
        }
        final img = await rec.endRecording().toImage((w * 6).toInt(), (h * 8).toInt());
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        File('build/gallery/$page.png').writeAsBytesSync(d!.buffer.asUint8List());
      }
    });
  });
}
