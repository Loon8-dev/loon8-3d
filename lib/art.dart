// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-FileCopyrightText: Copyright Contributors to the Loon8:3D
// SPDX-License-Identifier: Apache-2.0
//
// The painted art the hall carries: the Loon8 bank cards (the public site's
// design at 2x life size) and the brand text signs. Each is drawn with
// dart:ui onto a canvas and uploaded as a texture. The Loon8 wordmark is the
// bundled logo mark, rasterised once and tinted per card. See DESIGN.md 2.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_scene/gpu.dart' as gpu;
import 'package:flutter_scene/scene.dart';

/// The brand typeface the signs and the card text are set in.
const String kBrandFont = 'Loon8';

/// The card face artwork, one palette per product, matching the public site.
class CardPalette {
  const CardPalette({
    required this.top,
    required this.bottom,
    required this.sheen,
    required this.ink,
    required this.dim,
    required this.glaze,
    required this.scrim,
    required this.border,
    required this.chip,
    required this.product,
    required this.number,
    required this.mark,
    required this.brushed,
  });

  final ui.Color top;
  final ui.Color bottom;
  final ui.Color sheen;
  final ui.Color ink;
  final ui.Color dim;
  final ui.Color? glaze;
  final ui.Color? scrim;
  final ui.Color border;
  final List<ui.Color> chip;
  final String product;
  final String number;
  final ui.Color mark;
  final bool brushed;

  static const _goldChip = [
    ui.Color(0xFFF7E3A0),
    ui.Color(0xFFE3C161),
    ui.Color(0xFFC9A13C),
    ui.Color(0xFFA67F22),
    ui.Color(0xFFC8A244),
    ui.Color(0xFFEED88A),
  ];
  static const _silverChip = [
    ui.Color(0xFFFFFFFF),
    ui.Color(0xFFD7DDE6),
    ui.Color(0xFFAAB4C2),
    ui.Color(0xFF7F8A9B),
    ui.Color(0xFFB7C0CD),
    ui.Color(0xFFE8EDF3),
  ];

  static CardPalette forKind(String kind) {
    switch (kind) {
      case 'equity':
        return const CardPalette(
          top: ui.Color(0xFFFF512F),
          bottom: ui.Color(0xFFDD2476),
          sheen: ui.Color.fromRGBO(255, 255, 255, 0.30),
          ink: ui.Color(0xFFFFFFFF),
          dim: ui.Color.fromRGBO(255, 255, 255, 0.85),
          glaze: ui.Color.fromRGBO(10, 6, 28, 0.14),
          scrim: ui.Color.fromRGBO(10, 6, 28, 0.45),
          border: ui.Color.fromRGBO(255, 255, 255, 0.45),
          chip: _goldChip,
          product: 'Equity',
          number: '\u2022\u2022\u2022\u2022 \u2022\u2022\u2022\u2022 \u2022\u2022\u2022\u2022 3197',
          mark: ui.Color(0xFFFFFFFF),
          brushed: false,
        );
      case 'business':
        return const CardPalette(
          top: ui.Color(0xFFF4F6F9),
          bottom: ui.Color(0xFFC9D1DC),
          sheen: ui.Color.fromRGBO(255, 255, 255, 0.55),
          ink: ui.Color(0xFF1F2937),
          dim: ui.Color.fromRGBO(31, 41, 55, 0.68),
          glaze: null,
          scrim: null,
          border: ui.Color.fromRGBO(255, 255, 255, 0.7),
          chip: _silverChip,
          product: 'Business Earn',
          number: '\u2022\u2022\u2022\u2022 \u2022\u2022\u2022\u2022 \u2022\u2022\u2022\u2022 5531',
          mark: ui.Color(0xFF1F2937),
          brushed: true,
        );
      case 'earn':
      default:
        return const CardPalette(
          top: ui.Color(0xFF7F00FF),
          bottom: ui.Color(0xFF00D2FF),
          sheen: ui.Color.fromRGBO(255, 255, 255, 0.28),
          ink: ui.Color(0xFFFFFFFF),
          dim: ui.Color.fromRGBO(255, 255, 255, 0.82),
          glaze: ui.Color.fromRGBO(10, 6, 28, 0.10),
          scrim: ui.Color.fromRGBO(10, 6, 28, 0.55),
          border: ui.Color.fromRGBO(255, 255, 255, 0.42),
          chip: _goldChip,
          product: 'Earn',
          number: '\u2022\u2022\u2022\u2022 \u2022\u2022\u2022\u2022 \u2022\u2022\u2022\u2022 8842',
          mark: ui.Color(0xFFFFFFFF),
          brushed: false,
        );
    }
  }
}

/// Draws the Loon8 wordmark (from the bundled logo) onto [canvas] at [dst],
/// tinted [color]. The mark is the authoritative `loon8-logo-small.svg`; the
/// wordmark raster comes from `loon8-logo.svg` and is tinted through a colour
/// filter so the gold master reads in the card's ink.
void paintLogoMark(
  ui.Canvas canvas,
  ui.Rect dst,
  ui.Color color, {
  double opacity = 1,
}) {
  final mark = _logoRaster;
  if (mark == null) return;
  final paint = ui.Paint()
    ..colorFilter = ui.ColorFilter.mode(color, ui.BlendMode.srcIn);
  canvas.saveLayer(
    dst.inflate(2),
    ui.Paint()..color = ui.Color.fromRGBO(0, 0, 0, opacity),
  );
  canvas.drawImageRect(
    mark,
    ui.Rect.fromLTWH(0, 0, mark.width.toDouble(), mark.height.toDouble()),
    dst,
    paint,
  );
  canvas.restore();
}

ui.Image? _logoRaster;

/// Decode the bundled wordmark and mark as `dart:ui` images once. The card
/// faces and the signs await this before painting so every frame carries the
/// mark.
Future<void> prepareLogoArt() async {
  final svgText = await rootBundle.loadString('assets/logos/loon8-logo.svg');
  final picture = await vg.loadPicture(SvgStringLoader(svgText), null);
  final size = picture.size;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawPicture(picture.picture);
  final img = await recorder.endRecording().toImage(
    size.width.ceil(),
    size.height.ceil(),
  );
  picture.picture.dispose();
  _logoRaster?.dispose();
  _logoRaster = img;
}

/// Paints a Loon8 card face onto a [width] x [height] RGBA canvas and returns
/// it as a texture. [kind] is `earn`, `equity` or `business`. The drawing
/// matches the public site's CSS card, ported from the web build.
Future<Texture2D> cardFaceTexture(String kind, {int width = 1024}) async {
  final p = CardPalette.forKind(kind);
  final w = width.toDouble();
  final h = width / 1.586;
  final recorder = ui.PictureRecorder();
  final c = ui.Canvas(recorder, ui.Rect.fromLTWH(0, 0, w, h));

  // Face gradient at 150 degrees, with sheen, scrim and glaze as in the CSS.
  c.save();
  c.translate(w / 2, h / 2);
  c.rotate(60 * math.pi / 180);
  final gradRect = ui.Rect.fromLTWH(-w * 1.5, -h * 1.5, w * 3, h * 3);
  if (p.brushed) {
    final grad = ui.Gradient.linear(
      const ui.Offset(-1024, 0),
      const ui.Offset(1024, 0),
      const [ui.Color(0xFFF4F6F9), ui.Color(0xFFC9D1DC), ui.Color(0xFFEEF2F7), ui.Color(0xFFB3BCC9), ui.Color(0xFFD8DEE6)],
      const [0.0, 0.28, 0.46, 0.7, 1.0],
    );
    c.drawRect(gradRect, ui.Paint()..shader = grad);
  } else {
    c.drawRect(
      gradRect,
      ui.Paint()
        ..shader = ui.Gradient.linear(
          const ui.Offset(-1024, 0),
          const ui.Offset(1024, 0),
          [p.top, p.bottom],
        ),
    );
  }
  c.restore();

  // Sheen radial in the top-right corner.
  final sheenCenter = ui.Offset(w * 0.86, h * 0.04);
  c.drawRect(
    ui.Rect.fromLTWH(0, 0, w, h),
    ui.Paint()
      ..shader = ui.Gradient.radial(sheenCenter, w * 0.62, [
        p.sheen,
        const ui.Color.fromRGBO(255, 255, 255, 0),
      ], [0.0, 0.65]),
  );

  if (p.scrim != null) {
    c.drawRect(
      ui.Rect.fromLTWH(0, 0, w, h),
      ui.Paint()
        ..shader = ui.Gradient.linear(
          ui.Offset(0, h * 0.6),
          ui.Offset(0, h),
          [const ui.Color.fromRGBO(10, 6, 28, 0), p.scrim!],
        ),
    );
  }
  if (p.glaze != null) {
    c.drawRect(ui.Rect.fromLTWH(0, 0, w, h), ui.Paint()..color = p.glaze!);
  }

  // Hairline border just inside the rounded outline.
  const inset = 6.0;
  const r = 46.0;
  final border = ui.Path()
    ..addRRect(
      ui.RRect.fromRectAndRadius(
        ui.Rect.fromLTWH(inset, inset, w - inset * 2, h - inset * 2),
        const ui.Radius.circular(r),
      ),
    );
  c.drawPath(
    border,
    ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = p.border,
  );

  // The Loon8 wordmark, top left.
  if (_logoRaster != null) {
    final mw = w * 0.2;
    final mh = mw * (_logoRaster!.height / _logoRaster!.width);
    paintLogoMark(
      c,
      ui.Rect.fromLTWH(w * 0.06, h * 0.09, mw, mh),
      p.mark,
      opacity: p.brushed ? 0.74 : 0.92,
    );
  }

  // The product name, top right.
  final productSize = w * (p.brushed ? 0.042 : 0.048);
  final productPainter = ui.ParagraphBuilder(ui.ParagraphStyle(
    fontFamily: kBrandFont,
    fontWeight: ui.FontWeight.w600,
    fontSize: productSize,
    textAlign: ui.TextAlign.right,
  ))
    ..pushStyle(ui.TextStyle(color: p.ink, fontFamily: kBrandFont))
    ..addText(p.product);
  final product = productPainter.build()
    ..layout(ui.ParagraphConstraints(width: w * 0.5));
  c.drawParagraph(product, ui.Offset(w * 0.44, h * 0.085));

  // The chip: ISO proportions, left, vertically centred, metal gradient.
  final cw = w * 0.16;
  final ch = cw * (11.8 / 16);
  final cx = w * 0.085;
  final cy = h * 0.5 - ch / 2;
  final chipRect = ui.RRect.fromRectAndRadius(
    ui.Rect.fromLTWH(cx, cy, cw, ch),
    const ui.Radius.circular(12),
  );
  c.save();
  c.clipRRect(chipRect);
  c.drawRRect(
    chipRect,
    ui.Paint()
      ..shader = ui.Gradient.linear(
        ui.Offset(cx, cy),
        ui.Offset(cx + cw, cy + ch),
        p.chip,
        const [0, 0.18, 0.38, 0.58, 0.78, 1],
      ),
  );
  final contact = ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = math.max(2, cw * 0.02)
    ..color = const ui.Color.fromRGBO(60, 42, 8, 0.42);
  const segs = <List<double>>[
    [0.5, 0, 0.5, 0.32], [0.5, 0.68, 0.5, 1],
    [0, 0.34, 0.3, 0.34], [0.3, 0.34, 0.3, 0.66],
    [0.3, 0.66, 0, 0.66], [1, 0.34, 0.7, 0.34],
    [0.7, 0.34, 0.7, 0.66], [0.7, 0.66, 1, 0.66],
    [0.32, 0.34, 0.68, 0.34], [0.68, 0.34, 0.68, 0.66],
    [0.68, 0.66, 0.32, 0.66], [0.32, 0.66, 0.32, 0.34],
  ];
  for (final s in segs) {
    c.drawLine(
      ui.Offset(cx + s[0] * cw, cy + s[1] * ch),
      ui.Offset(cx + s[2] * cw, cy + s[3] * ch),
      contact,
    );
  }
  c.drawRect(
    ui.Rect.fromLTWH(cx, cy, cw, ch),
    ui.Paint()
      ..shader = ui.Gradient.linear(
        ui.Offset(cx, cy),
        ui.Offset(cx, cy + ch),
        const [
          ui.Color.fromRGBO(255, 255, 255, 0.34),
          ui.Color.fromRGBO(255, 255, 255, 0.05),
          ui.Color.fromRGBO(255, 255, 255, 0),
          ui.Color.fromRGBO(52, 36, 4, 0.16),
        ],
        const [0, 0.26, 0.52, 1],
      ),
  );
  c.restore();

  // The masked card number and expiry, bottom row.
  void label(String text, double x, double y, double size, ui.Color color) {
    final b = ui.ParagraphBuilder(ui.ParagraphStyle(
      fontFamily: kBrandFont,
      fontWeight: ui.FontWeight.w600,
      fontSize: size,
      maxLines: 1,
    ))
      ..pushStyle(ui.TextStyle(color: color, fontFamily: kBrandFont))
      ..addText(text);
    final para = b.build()..layout(ui.ParagraphConstraints(width: w));
    c.drawParagraph(para, ui.Offset(x, y - size));
  }

  final baseY = h * 0.79;
  label('CARD NUMBER', w * 0.07, baseY, w * 0.032, p.dim);
  label(p.number, w * 0.07, baseY + w * 0.062, w * 0.046, p.ink);
  label('EXPIRES', w * 0.79, baseY, w * 0.032, p.dim);
  label('12/30', w * 0.79, baseY + w * 0.062, w * 0.046, p.ink);

  final img = await recorder.endRecording().toImage(width, h.round());
  return _textureFromImage(img);
}

/// Draws a brand text sign ([text] on a transparent canvas) and returns the
/// texture. [color] is the ink; the type face is the bundled Loon8 face.
Future<Texture2D> signTexture(
  String text,
  double width,
  double height,
  ui.Color color,
) async {
  const cw = 1024;
  final ch = math.max(128, (cw * (height / width)).round());
  final recorder = ui.PictureRecorder();
  final c = ui.Canvas(recorder, ui.Rect.fromLTWH(0, 0, cw.toDouble(), ch.toDouble()));
  final w = cw.toDouble();
  final h = ch.toDouble();

  // Fit the text to the canvas, the same shrink loop as the web build.
  var size = (h * 0.74).floor().toDouble();
  final maxW = w * 0.94;
  for (;;) {
    final b = ui.ParagraphBuilder(ui.ParagraphStyle(
      fontFamily: kBrandFont,
      fontWeight: ui.FontWeight.w600,
      fontSize: size,
      maxLines: 1,
    ))
      ..pushStyle(ui.TextStyle(color: color, fontFamily: kBrandFont))
      ..addText(text);
    final p = b.build()..layout(const ui.ParagraphConstraints(width: 1e6));
    if (p.maxIntrinsicWidth <= maxW || size <= 20) break;
    size -= 6;
  }
  final b = ui.ParagraphBuilder(ui.ParagraphStyle(
    fontFamily: kBrandFont,
    fontWeight: ui.FontWeight.w600,
    fontSize: size,
    textAlign: ui.TextAlign.center,
    maxLines: 1,
  ))
    ..pushStyle(ui.TextStyle(color: color, fontFamily: kBrandFont))
    ..addText(text);
  final para = b.build()..layout(ui.ParagraphConstraints(width: w));
  c.drawParagraph(para, ui.Offset(0, (h - para.height) / 2 + size * 0.04));

  final img = await recorder.endRecording().toImage(w.round(), ch);
  return _textureFromImage(img);
}

/// Turns a `dart:ui` image into a mipmapped, repeatable colour texture.
Future<Texture2D> _textureFromImage(ui.Image img) async {
  final bytes = await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  final rgba = bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
  final tex = Texture2D.fromPixels(
    Uint8List.fromList(rgba),
    img.width,
    img.height,
    content: TextureContent.color,
    sampling: const TextureSampling(
      mipmaps: true,
      maxAnisotropy: 8,
      addressMode: gpu.SamplerAddressMode.repeat,
    ),
  );
  img.dispose();
  return tex;
}
