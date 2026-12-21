// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-FileCopyrightText: Copyright Contributors to the Loon8:3D
// SPDX-License-Identifier: Apache-2.0
//
// The procedural geometry the brand fixtures need: rounded-rectangle prisms
// (the desks and the card bodies), the card face quad, the focus ring and the
// text sign quad. The builders return pure [MeshData] arrays, so they can be
// unit tested without a GPU; [meshOf] uploads them. Engine convention:
// counter-clockwise front faces, +Y up, -Z forward.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart';

/// A small position/normal/uv/index accumulator.
class _Geo {
  final List<double> positions = [];
  final List<double> normals = [];
  final List<double> uvs = [];
  final List<int> indices = [];

  int vertex(double x, double y, double z, double nx, double ny, double nz,
      [double u = 0, double v = 0]) {
    final i = positions.length ~/ 3;
    positions.addAll([x, y, z]);
    normals.addAll([nx, ny, nz]);
    uvs.addAll([u, v]);
    return i;
  }

  void tri(int a, int b, int c) => indices.addAll([a, b, c]);

  MeshData build() => MeshData(
        positions: Float32List.fromList(positions),
        vertexCount: positions.length ~/ 3,
        normals: Float32List.fromList(normals),
        texCoords: Float32List.fromList(uvs),
        indices: indices,
      );
}

/// Uploads [data] as a fixed GPU geometry.
MeshGeometry meshOf(MeshData data) => MeshGeometry.fromMeshData(data);

/// One point of a rounded-rectangle contour in the XZ plane, plus its outward
/// normal. [angle] runs 0 to 2*pi in the counter-clockwise sense around +Y.
({double x, double z, double nx, double nz}) _contourPoint(
  double angle,
  double w,
  double d,
  double r,
) {
  final ux = math.cos(angle);
  final uz = -math.sin(angle);
  final sx = ux >= 0 ? 1.0 : -1.0;
  final sz = uz >= 0 ? 1.0 : -1.0;
  final cx = sx * (w / 2 - r);
  final cz = sz * (d / 2 - r);
  return (x: cx + ux * r, z: cz + uz * r, nx: ux, nz: uz);
}

/// A rounded-rectangle prism in the XZ plane, extruded upward from y = 0 to
/// y = [height]. [w] is along X, [d] along Z, [r] the plan corner radius.
MeshData roundedRectPrismData(double w, double d, double r, double height,
    {int segments = 32}) {
  final rr = math.min(r, math.min(w, d) / 2 - 1e-4);
  final g = _Geo();
  final count = segments;
  final bottom = <int>[];
  final top = <int>[];
  for (var i = 0; i < count; i++) {
    final p = _contourPoint(2 * math.pi * i / count, w, d, rr);
    bottom.add(g.vertex(p.x, 0, p.z, p.nx, 0, p.nz));
    top.add(g.vertex(p.x, height, p.z, p.nx, 0, p.nz));
  }
  for (var i = 0; i < count; i++) {
    final j = (i + 1) % count;
    g
      ..tri(bottom[i], bottom[j], top[j])
      ..tri(bottom[i], top[j], top[i]);
  }
  final topCenter = g.vertex(0, height, 0, 0, 1, 0);
  final bottomCenter = g.vertex(0, 0, 0, 0, -1, 0);
  for (var i = 0; i < count; i++) {
    final j = (i + 1) % count;
    g
      ..tri(topCenter, top[i], top[j])
      ..tri(bottomCenter, bottom[j], bottom[i]);
  }
  return g.build();
}

/// A flat rounded-rectangle band (outer rounded rect of size `w + 2t` by
/// `d + 2t`, inner hole of size `w` by `d`), lying in XZ and facing +Y. Used
/// as the focus ring around a card.
MeshData roundedRectRingData(double w, double d, double t,
    {int segments = 32}) {
  final r = math.min(w, d) * 0.1;
  final g = _Geo();
  final inner = <int>[];
  final outer = <int>[];
  for (var i = 0; i < segments; i++) {
    final angle = 2 * math.pi * i / segments;
    final pin = _contourPoint(angle, w, d, r);
    final pout = _contourPoint(angle, w + 2 * t, d + 2 * t, r + t);
    inner.add(g.vertex(pin.x, 0, pin.z, 0, 1, 0));
    outer.add(g.vertex(pout.x, 0, pout.z, 0, 1, 0));
  }
  for (var i = 0; i < segments; i++) {
    final j = (i + 1) % segments;
    g
      ..tri(inner[i], outer[i], outer[j])
      ..tri(inner[i], outer[j], inner[j]);
  }
  return g.build();
}

/// The card face quad: a [w] by [h] rectangle lying in XZ, facing +Y, with UVs
/// oriented so the artwork reads upright for a visitor standing at -Z looking
/// toward +Z after the card is stood up.
MeshData cardFaceQuadData(double w, double h) {
  final g = _Geo();
  final a = g.vertex(-w / 2, 0, -h / 2, 0, 1, 0, 1, 1);
  final b = g.vertex(-w / 2, 0, h / 2, 0, 1, 0, 1, 0);
  final c = g.vertex(w / 2, 0, h / 2, 0, 1, 0, 0, 0);
  final d = g.vertex(w / 2, 0, -h / 2, 0, 1, 0, 0, 1);
  g
    ..tri(a, b, c)
    ..tri(a, c, d);
  return g.build();
}

/// A vertical [w] by [h] text sign facing +Z, with the image top at +Y.
MeshData signQuadData(double w, double h) {
  final g = _Geo();
  final a = g.vertex(-w / 2, -h / 2, 0, 0, 0, 1, 0, 1);
  final b = g.vertex(w / 2, -h / 2, 0, 0, 0, 1, 1, 1);
  final c = g.vertex(w / 2, h / 2, 0, 0, 0, 1, 1, 0);
  final d = g.vertex(-w / 2, h / 2, 0, 0, 0, 1, 0, 0);
  g
    ..tri(a, b, c)
    ..tri(a, c, d);
  return g.build();
}

/// The rounded prism, uploaded.
MeshGeometry roundedRectPrism(double w, double d, double r, double height,
        {int segments = 32}) =>
    meshOf(roundedRectPrismData(w, d, r, height, segments: segments));

/// The focus ring, uploaded.
MeshGeometry roundedRectRing(double w, double d, double t, {int segments = 32}) =>
    meshOf(roundedRectRingData(w, d, t, segments: segments));

/// The card face quad, uploaded.
MeshGeometry cardFaceQuad(double w, double h) => meshOf(cardFaceQuadData(w, h));

/// The sign quad, uploaded.
MeshGeometry signQuad(double w, double h) => meshOf(signQuadData(w, h));
