// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-FileCopyrightText: Copyright Contributors to the Loon8:3D
// SPDX-License-Identifier: Apache-2.0
//
// The walkable Loon8 bank, native Flutter: the futuristic branch interior
// (glTF, with its photographed textures bound by material name), the two
// consulting desks in the south bays with their product cards, the entrance
// and wall signs, the collision grid and the card focus/pick. Native Flutter
// replacement for loon8-w3d's three.js scene. See DESIGN.md 2.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_scene/gpu.dart' as gpu;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'art.dart';
import 'geometry.dart';

/// The hall: owns the [Scene], loads the model and dresses it, builds the
/// brand fixtures, and exposes the cards for picking and focus.
class Hall {
  Hall();

  final Scene scene = Scene();

  /// The root that carries the brand fixtures (desks, signs, cards).
  final Node fixtures = Node(name: 'fixtures');

  /// The cards keyed by product station ('earn', 'equity', 'business-earn').
  final Map<String, CardEntry> cards = {};

  /// True once the model and the brand fixtures are in the scene.
  bool ready = false;

  /// The model root, once loaded.
  Node? model;

  /// The currently focused card (empty for none) and the hovered card.
  String focused = '';
  String hovered = '';

  /// The bank material name -> textures from the model's own map list.
  static const Map<String, _MatSpec> _materials = {
    'leafs_': _MatSpec(diffuse: 'leafs_diffuse.jpg', alpha: 'leafs_alpha.png'),
    'leafs_fon': _MatSpec(diffuse: 'leafs_fon_diffuse.jpg'),
    'bark': _MatSpec(diffuse: 'Bark_diffuse.jpg'),
    'grass': _MatSpec(diffuse: 'Grass_diffuse.jpg'),
    'chair': _MatSpec(
      diffuse: 'chair_Diffuse.jpg',
      normal: 'chair_Normal.jpg',
      roughnessMap: 'chair_Roughness.jpg',
    ),
    'wall': _MatSpec(diffuse: 'wall_diffuse.jpg', emissive: 'wall_illuminate.jpg'),
    'plastic_gray': _MatSpec(diffuse: 'floor.jpg'),
    'Glass_for_screen_2': _MatSpec(diffuse: 'monitir.jpg', emissive: 'monitir.jpg'),
    'keyboard': _MatSpec(diffuse: 'Keyboard.jpg', emissive: 'Keyboard.jpg'),
    'screen_info': _MatSpec(emissive: 'screen_info.jpg'),
    'banner': _MatSpec(diffuse: 'banner.jpg', emissive: 'banner.jpg'),
    'Tv': _MatSpec(diffuse: 'tv.jpg', emissive: 'tv.jpg'),
    'plastic_white_2': _MatSpec(diffuse: 'namber.jpg'),
    'plastic_white_logo':
        _MatSpec(diffuse: 'Company_diffuse.jpg', emissive: 'Company.jpg'),
    'plastic_blue_2': _MatSpec(emissive: 'Self-service.jpg'),
  };

  /// The surfaces whose facet angles read as curves rather than corners: the
  /// sculpted chairs and their chrome bases, the glass partitions, the white
  /// joinery and the ceiling. Recomputing creased normals averages every edge
  /// sharper than ~60 degrees into a smooth normal; true right angles stay
  /// crisp. Foliage and the printed screens are left alone.
  static const Set<String> _smoothMaterials = {
    'chair', 'metall', 'Chrome', 'plastic_white', 'plastic_white_2',
    'plastic_white_logo', 'plastic_blue', 'plastic_blue_2', 'glass',
    'Glass_for_screen_2', 'wall',
  };

  /// The model's kiosk nodes, hidden: the west bay holds the Personal desk,
  /// the east the Business desk, the centre bay the entrance corridor.
  static const Set<String> _kioskParts = {
    'bank_part_134', 'bank_part_196', 'bank_part_280',
    'bank_part_124', 'bank_part_180', 'bank_part_262',
    'bank_part_125', 'bank_part_181', 'bank_part_263',
    'bank_part_126', 'bank_part_182', 'bank_part_264',
    'bank_part_127', 'bank_part_183', 'bank_part_265',
    'bank_part_128', 'bank_part_185', 'bank_part_266',
    'bank_part_129', 'bank_part_186', 'bank_part_267',
    'bank_part_133', 'bank_part_195', 'bank_part_279',
    'Cylinder001', 'Cylinder002', 'Cylinder003',
    'bank_part_170', 'bank_part_177', 'bank_part_179',
    'bank_part_202', 'bank_part_203', 'bank_part_204',
    'bank_part_189', 'bank_part_190', 'bank_part_193',
  };

  /// The model's height to the ceiling, from its bounds.
  static const double ceiling = 4.2;

  // Cached textures by key so the shared sets are loaded once.
  final Map<String, Texture2D> _tex = {};

  /// Load everything: environment, model, dressing, fixtures. Safe to await
  /// from the scene view's loading path.
  Future<void> build() async {
    if (ready) return;
    await prepareLogoArt();

    // The daylight environment lights the scene; the backdrop stays paper.
    final env = await EnvironmentMap.fromEquirectImageAsset(
      assetPath: 'assets/env/outside.jpg',
      maxWidth: 2048,
    );
    scene
      ..environment = env
      ..environmentIntensity = 0.85
      ..exposure = 0.92
      ..toneMapping = ToneMappingMode.aces;
    _configureLighting();
    _configurePost();

    scene.add(fixtures);
    await _loadModel();
    await _buildFixtures();

    scene.antiAliasingMode = AntiAliasingMode.smaa;
    await Scene.preload(smaa: true);
    ready = true;
  }

  void _configureLighting() {
    // A soft sky fill and a cool key that casts soft shadows.
    scene.hemisphereLight = HemisphereLight(
      skyColor: _srgb(0xf4fbff).toLinearRgb(),
      groundColor: _srgb(0xdfe8ec).toLinearRgb(),
      intensity: 0.75,
    );
    scene.directionalLight = DirectionalLight(
      direction: vm.Vector3(-9, -16, -12),
      color: _srgb(0xf8fcff).toLinearRgb(),
      intensity: 1.0,
      castsShadow: true,
      shadowMapResolution: 2048,
      shadowMaxDistance: 30,
      shadowSoftness: 0.06,
      shadowCascadeCount: 3,
    );
    final back = DirectionalLight(
      color: _srgb(0xd8f1fb).toLinearRgb(),
      intensity: 0.4,
    );
    final backNode = Node(name: 'backSun')
      ..addComponent(DirectionalLightComponent.aimed(back, vm.Vector3(8, -12, 10)));
    scene.add(backNode);

    // Soft area lights across the ceiling: a broad falloff the white surfaces
    // catch. Each panel hangs at 4.05 m facing down.
    for (final p in const [
      [1.0, -4.0, 6.0, 3.6, 2.2],
      [-3.7, 9.0, 3.2, 2.0, 1.6],
      [4.2, 9.0, 3.2, 2.0, 1.6],
      [0.0, 3.4, 6.0, 2.4, 1.6],
      [1.0, -8.5, 5.4, 3.0, 1.8],
    ]) {
      final light = RectAreaLight(
        color: _srgb(0xf2fbff).toLinearRgb(),
        intensity: p[4],
        width: p[2],
        height: p[3],
      );
      // The panel lies in the node's local XY plane and emits along local -Z,
      // so aim it straight down: a straight-down lookAt needs an up vector
      // parallel to the floor (Z), not +Y.
      final node = Node(name: 'ceilingLight')
        ..localTransform = Node.lookAtTransform(
          vm.Vector3(p[0], 4.05, p[1]),
          vm.Vector3(p[0], 0, p[1]),
          up: vm.Vector3(0, 0, -1),
        )
        ..addComponent(RectAreaLightComponent(light));
      scene.add(node);
    }
  }

  void _configurePost() {
    // The finishing pass: ambient occlusion for contact depth, a restrained
    // bloom so the LED strips and screens glow. SMAA is set on the scene.
    scene.ambientOcclusion
      ..enabled = true
      ..radius = 0.32
      ..intensity = 0.85
      ..power = 1.5
      ..sampleCount = 16;
    scene.postProcess.bloom
      ..enabled = true
      ..threshold = 0.96
      ..intensity = 0.22
      ..scatter = 0.5;
    scene.fog
      ..enabled = true
      ..mode = FogMode.exponential
      ..density = 0.0016
      ..color = _srgb(0xf2f8fa).toLinearRgb();
    scene.renderQuality.tier = RenderQualityTier.high;
  }

  Future<void> _loadModel() async {
    final root = await Node.fromGlbAsset(
      'assets/models/bank.glb',
      onWarning: (w) => debugPrint('bank.glb: $w'),
    );
    root.name = 'bank';
    await _dressBank(root);
    for (final o in _subtree(root)) {
      if (_kioskParts.contains(o.name)) o.visible = false;
    }
    scene.add(root);
    model = root;
  }

  Future<Texture2D> _bankTex(String name, {bool srgb = true}) async {
    final key = '$name:${srgb ? 's' : 'l'}';
    final cached = _tex[key];
    if (cached != null) return cached;
    final t = await Texture2D.fromAsset(
      'assets/banktex/$name',
      content: srgb ? TextureContent.color : TextureContent.data,
      sampling: const TextureSampling(
        mipmaps: true,
        maxAnisotropy: 8,
        addressMode: gpu.SamplerAddressMode.repeat,
      ),
    );
    _tex[key] = t;
    return t;
  }

  Future<void> _dressBank(Node root) async {
    final seen = <String>{};
    // Collect the meshes first: the traverse is synchronous and the texture
    // loads are asynchronous.
    final nodes = <Node>[
      for (final o in _subtree(root))
        if (o.mesh != null) o,
    ];

    for (final node in nodes) {
      final mesh = node.mesh!;
      for (final prim in mesh.primitives) {
        final mat = prim.material;
        final name = mat.name;
        if (name.isEmpty) continue;

        // Creased normals on the sculpted / smooth surfaces.
        if (_smoothMaterials.contains(name)) {
          prim.geometry = await _smoothGeometry(prim.geometry);
        }

        final key = '$name:${identityHashCode(mat)}';
        if (seen.add(key)) {
          await _dressMaterial(mat, name);
        }
      }
    }
  }

  Future<void> _dressMaterial(Material mat, String name) async {
    final pbr = mat is PhysicallyBasedMaterial ? mat : null;
    if (pbr == null) return;
    final spec = _materials[name];

    if (name == 'leafs_') {
      pbr.definition = FmatMaterial.define(
        PhysicallyBasedMaterial.source,
        features: const {PhysicallyBasedFeature.normalMap},
      );
      pbr
        ..baseColorTexture = await _bankTex(spec!.diffuse!)
        ..setBaseColor(const Rgba(1, 1, 1))
        ..roughnessFactor = 0.85
        ..metallicFactor = 0.0
        ..alphaMode = AlphaMode.mask
        ..alphaCutoff = 0.45
        ..doubleSided = true;
    } else if (spec != null) {
      if (spec.normal != null) {
        pbr.definition = FmatMaterial.define(
          PhysicallyBasedMaterial.source,
          features: const {PhysicallyBasedFeature.normalMap},
        );
      }
      if (spec.diffuse != null) {
        pbr
          ..baseColorTexture = await _bankTex(spec.diffuse!)
          ..setBaseColor(const Rgba(1, 1, 1));
      }
      if (spec.normal != null) {
        pbr
          ..normalTexture = await _bankTex(spec.normal!, srgb: false)
          ..normalScale = 0.8;
      }
      if (spec.emissive != null) {
        pbr
          ..emissiveTexture = await _bankTex(spec.emissive!)
          ..setEmissiveColor(const Rgba(1, 1, 1))
          ..emissiveStrength = name == 'wall' ? 1.0 : 1.25;
      }
      if (name == 'plastic_gray') {
        pbr
          ..roughnessFactor = 0.16
          ..metallicFactor = 0.0;
      } else if (name == 'chair') {
        pbr
          ..roughnessFactor = 0.95
          ..metallicFactor = 0.0;
      } else if (name == 'wall') {
        pbr
          ..roughnessFactor = 0.86
          ..metallicFactor = 0.0;
      } else {
        pbr
          ..roughnessFactor = 0.8
          ..metallicFactor = 0.05;
      }
    } else if (name == 'plastic_white' ||
        name == 'plastic_white_2' ||
        name == 'plastic_white_logo') {
      pbr
        ..setBaseColor(_rgba(0xf4f7f8))
        ..roughnessFactor = 0.26
        ..metallicFactor = 0.0;
    } else if (name == 'metall' || name == 'Chrome') {
      pbr
        ..setBaseColor(_rgba(0xc4ccd1))
        ..metallicFactor = 0.95
        ..roughnessFactor = name == 'Chrome' ? 0.16 : 0.3;
    } else if (name == 'plastic_blue' || name == 'plastic_blue_2') {
      pbr
        ..setBaseColor(_rgba(0x2c6f79))
        ..roughnessFactor = 0.5
        ..metallicFactor = 0.05;
    } else if (name == 'glass' || name == 'Glass_for_screen_2') {
      pbr
        ..setBaseColor(const Rgba(0.85, 0.95, 0.98, 0.24))
        ..roughnessFactor = 0.03
        ..metallicFactor = 0.0
        ..alphaMode = AlphaMode.blend
        ..doubleSided = true;
    } else if (name == 'light' || name == 'light_2' || name == 'light_3') {
      pbr
        ..setEmissiveColor(const Rgba(1, 1, 1))
        ..emissiveStrength = name == 'light_3' ? 2.4 : 1.8
        ..setBaseColor(const Rgba(1, 1, 1));
    }
  }

  /// Recompute creased normals at 60 degrees, replicating three.js
  /// toCreasedNormals. The model's positions are in metres already (the
  /// importer dequantized KHR_mesh_quantization), so the hash is fine.
  Future<Geometry> _smoothGeometry(Geometry geometry) async {
    if (!geometry.isReadable) return geometry;
    final data = geometry.extractMeshData();
    final positions = data.positions;
    final vertexCount = data.vertexCount;
    final indices = data.indices;

    // Face normals per triangle (indexed) or per consecutive triple.
    final triCount = indices != null
        ? indices.length ~/ 3
        : vertexCount ~/ 3;
    int vi(int t, int k) => indices != null ? indices[t * 3 + k] : t * 3 + k;

    // Hash -> accumulated face normals at each position.
    String keyOf(double x, double y, double z) =>
        '${(x * 100).truncate()},${(y * 100).truncate()},${(z * 100).truncate()}';
    final map = <String, List<int>>{};
    final faceNormals = Float32List(triCount * 3);
    for (var t = 0; t < triCount; t++) {
      final a = vi(t, 0), b = vi(t, 1), c = vi(t, 2);
      final ax = positions[a * 3], ay = positions[a * 3 + 1], az = positions[a * 3 + 2];
      final bx = positions[b * 3], by = positions[b * 3 + 1], bz = positions[b * 3 + 2];
      final cx = positions[c * 3], cy = positions[c * 3 + 1], cz = positions[c * 3 + 2];
      // cross(c - b, a - b), normalized: the three.js toCreasedNormals order.
      var nx = (cx - bx) * (ay - by) - (cy - by) * (az - bz);
      var ny = (cz - bz) * (ax - bx) - (cx - bx) * (az - bz);
      var nz = (cx - bx) * (ay - by) - (cy - by) * (ax - bx);
      // Recompute cleanly: cross(c-b, a-b).
      final e1x = cx - bx, e1y = cy - by, e1z = cz - bz;
      final e2x = ax - bx, e2y = ay - by, e2z = az - bz;
      nx = e1y * e2z - e1z * e2y;
      ny = e1z * e2x - e1x * e2z;
      nz = e1x * e2y - e1y * e2x;
      final len = math.sqrt(nx * nx + ny * ny + nz * nz);
      if (len > 1e-12) {
        nx /= len;
        ny /= len;
        nz /= len;
      }
      faceNormals[t * 3] = nx;
      faceNormals[t * 3 + 1] = ny;
      faceNormals[t * 3 + 2] = nz;
      for (final v in [a, b, c]) {
        final key = keyOf(positions[v * 3], positions[v * 3 + 1], positions[v * 3 + 2]);
        (map[key] ??= []).add(t);
      }
    }

    final outNormals = Float32List(vertexCount * 3);
    const creaseDot = 0.5; // cos(60 degrees)
    for (var t = 0; t < triCount; t++) {
      final fnx = faceNormals[t * 3], fny = faceNormals[t * 3 + 1], fnz = faceNormals[t * 3 + 2];
      for (var k = 0; k < 3; k++) {
        final v = vi(t, k);
        final key = keyOf(positions[v * 3], positions[v * 3 + 1], positions[v * 3 + 2]);
        var sx = 0.0, sy = 0.0, sz = 0.0;
        for (final other in map[key]!) {
          final ox = faceNormals[other * 3];
          final oy = faceNormals[other * 3 + 1];
          final oz = faceNormals[other * 3 + 2];
          if (fnx * ox + fny * oy + fnz * oz > creaseDot) {
            sx += ox;
            sy += oy;
            sz += oz;
          }
        }
        final len = math.sqrt(sx * sx + sy * sy + sz * sz);
        if (len > 1e-12) {
          outNormals[v * 3] = sx / len;
          outNormals[v * 3 + 1] = sy / len;
          outNormals[v * 3 + 2] = sz / len;
        } else {
          outNormals[v * 3] = fnx;
          outNormals[v * 3 + 1] = fny;
          outNormals[v * 3 + 2] = fnz;
        }
      }
    }

    return MeshGeometry.fromArrays(
      positions: Float32List.fromList(positions),
      normals: outNormals,
      texCoords: data.texCoords == null ? null : Float32List.fromList(data.texCoords!),
      indices: indices == null ? null : List<int>.from(indices),
    );
  }

  // ── Brand fixtures ────────────────────────────────────────────────────

  late PhysicallyBasedMaterial _whiteLacquer;
  late PhysicallyBasedMaterial _solidSurface;
  late UnlitMaterial _ledBlue;
  late PhysicallyBasedMaterial _glassPane;
  late PhysicallyBasedMaterial _plaster;
  late PhysicallyBasedMaterial _cardBodyDark;
  late PhysicallyBasedMaterial _cardBodyLight;
  late PhysicallyBasedMaterial _cardFaceEarn;
  late PhysicallyBasedMaterial _cardFaceEquity;
  late PhysicallyBasedMaterial _cardFaceBusiness;

  Future<void> _buildFixtures() async {
    _whiteLacquer = _pbr(0xf7fafb, roughness: 0.18, metalness: 0.0);
    _solidSurface = _pbr(0xfdfefe, roughness: 0.14, metalness: 0.0);
    _ledBlue = UnlitMaterial()..setBaseColor(_rgba(0x63e6f2));
    _glassPane = _pbr(0xd9f3fb, roughness: 0.02, metalness: 0.0)
      ..alphaMode = AlphaMode.blend
      ..doubleSided = true;
    _plaster = _pbr(0xf6fafb, roughness: 0.82, metalness: 0.0);
    _cardBodyDark = _pbr(0x24222c, roughness: 0.34, metalness: 0.08);
    _cardBodyLight = _pbr(0xd9dfe7, roughness: 0.34, metalness: 0.85);

    _cardFaceEarn = await _cardFaceMaterial('earn');
    _cardFaceEquity = await _cardFaceMaterial('equity');
    _cardFaceBusiness = await _cardFaceMaterial('business');

    await _desk(-3.74, 9.15, 'Personal Banking', const ['earn', 'equity']);
    await _desk(4.27, 9.15, 'Business Banking', const ['business']);

    // Each desk's name, large on the south wall behind it.
    await _sign('Personal Banking', 3.1, 0.44, -3.74, 2.2, 11.08, _rgba(0x1d4a54));
    await _sign('Business Banking', 3.1, 0.44, 4.27, 2.2, 11.08, _rgba(0x1d4a54));

    // Close the model's open back-right corner with plain white walls.
    _box(5.6, ceiling, 0.3, _plaster, 7.9, ceiling / 2, -11.7);
    _box(0.3, ceiling, 6.2, _plaster, 10.45, ceiling / 2, -8.7);

    // The entrance wall carries the wordmark and the one action.
    await _sign('LOON8', 2.6, 0.62, 0.6, 3.4, 11.1, _rgba(0xb8892a));
    await _sign('Open an account', 2.4, 0.44, 0.6, 2.7, 11.09, _rgba(0x1d4a54));
  }

  Future<PhysicallyBasedMaterial> _cardFaceMaterial(String kind) async {
    final tex = await cardFaceTexture(kind);
    final mat = PhysicallyBasedMaterial(
      baseColorTexture: tex,
    );
    mat
      ..setBaseColor(const Rgba(1, 1, 1))
      ..roughnessFactor = kind == 'business' ? 0.3 : 0.2
      ..metallicFactor = kind == 'business' ? 0.55 : 0.04;
    return mat;
  }

  Future<void> _desk(double x, double z, String label, List<String> cases) async {
    final desk = Node(name: 'desk:$label');
    // Rounded desk: white lacquer body, solid-surface top, teal LED reveal.
    desk.add(_mesh(roundedRectPrism(1.96, 0.78, 0.26, 0.72, segments: 40), _whiteLacquer)
      ..position = vm.Vector3(0, 0.02, 0));
    desk.add(_mesh(roundedRectPrism(2.06, 0.88, 0.3, 0.045, segments: 48), _solidSurface)
      ..position = vm.Vector3(0, 0.74, 0));
    desk.add(_mesh(roundedRectPrism(1.94, 0.76, 0.25, 0.018, segments: 40), _ledBlue)
      ..position = vm.Vector3(0, 0.725, 0));

    // The desk's name, on the visitor's side, readable as you walk up.
    final plaqueTex = await signTexture(label, 1.02, 0.19, _uiColor(_rgba(0x1d4a54)));
    final plaque = Node(name: 'plaque:$label')
      ..addComponent(MeshComponent(
        Mesh(
          signQuad(1.02, 0.19),
          UnlitMaterial(colorTexture: plaqueTex)
            ..alphaMode = AlphaMode.blend
            ..displayReferred = true,
        ),
      ))
      ..position = vm.Vector3(0, 0.4, -0.395);
    plaque.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi);
    desk.add(plaque);

    final n = cases.length;
    const cardW = 0.36; // 2x life size: 360 mm x 227 mm, 3 mm thick.
    const cardH = cardW / 1.586;
    const cardT = 0.003;
    for (var i = 0; i < n; i++) {
      final kind = cases[i];
      final station = kind == 'business' ? 'business-earn' : kind;
      final cx = n == 1 ? 0.0 : (i == 0 ? -0.44 : 0.44);

      final card = Node(name: 'card:$station');
      final PhysicallyBasedMaterial bodyMat =
          kind == 'business' ? _cardBodyLight : _cardBodyDark;
      final PhysicallyBasedMaterial faceMat = kind == 'earn'
          ? _cardFaceEarn
          : kind == 'equity'
              ? _cardFaceEquity
              : _cardFaceBusiness;

      // The card body: a thin rounded slab lying in XZ, top face at y = T.
      final body = _mesh(roundedRectPrism(cardW, cardH, cardW * 0.075, cardT, segments: 28), bodyMat);
      card.add(body);

      // The face artwork, a hair above the body's top face.
      final face = _mesh(cardFaceQuad(cardW, cardH), faceMat)
        ..position = vm.Vector3(0, cardT + 0.0004, 0);
      card.add(face);

      // A soft ring around the card, shown while hovered or focused.
      final ringMat = UnlitMaterial()
        ..setBaseColor(const Rgba(0.56, 0.88, 1.0, 0.6))
        ..alphaMode = AlphaMode.blend
        ..depthLayer = 1;
      final ring = _mesh(roundedRectRing(cardW + 0.014, cardH + 0.014, 0.014, segments: 40), ringMat)
        ..position = vm.Vector3(0, cardT + 0.0007, 0);
      ring.visible = false;
      card.add(ring);

      // Stand the card upright on the desk, face to the visitor, leaning
      // back 8 degrees. Rotate about X by -90 - 0.14 degrees.
      card
        ..position = vm.Vector3(cx, 0.79 + cardH / 2, 0.08)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), -math.pi / 2 - 0.14);
      // No yaw fan: the card stands square to the visitor.

      desk.add(card);
      cards[station] = CardEntry(
        station: station,
        node: card,
        ring: ring,
        ringMaterial: ringMat,
        face: faceMat,
        body: bodyMat,
        faceBase: faceMat.baseColorFactor.clone(),
        bodyBase: bodyMat.baseColorFactor.clone(),
      );

      // A slim clear back-stop behind the card so it reads as propped.
      final stop = Node(name: 'backstop:$station')
        ..addComponent(MeshComponent(
          Mesh(CuboidGeometry(vm.Vector3(0.05, 0.14, 0.008)), _glassPane),
        ))
        ..position = vm.Vector3(cx, 0.87, 0.2)
        ..rotation = vm.Quaternion.axisAngle(vm.Vector3(1, 0, 0), 0.16);
      desk.add(stop);
    }

    // A soft key light so the card plastic reads with a sheen.
    final spot = PointLight(
      color: _srgb(0xf2fdff).toLinearRgb(),
      intensity: 2.2,
      range: 2.8,
    );
    desk.addComponent(PointLightComponent(spot));

    desk.position = vm.Vector3(x, 0, z);
    fixtures.add(desk);
  }

  Future<void> _sign(String text, double width, double height, double x,
      double y, double z, Rgba color) async {
    final tex = await signTexture(text, width, height, _uiColor(color));
    final mat = UnlitMaterial(colorTexture: tex)
      ..alphaMode = AlphaMode.blend
      ..displayReferred = true;
    final node = Node(name: 'sign:$text')
      ..addComponent(MeshComponent(Mesh(signQuad(width, height), mat)))
      ..position = vm.Vector3(x, y, z)
      ..rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), math.pi);
    fixtures.add(node);
  }

  Node _mesh(Geometry geometry, Material material) =>
      Node(mesh: Mesh(geometry, material));

  Node _box(double w, double h, double d, Material mat, double x, double y, double z) {
    final node = _mesh(CuboidGeometry(vm.Vector3(w, h, d)), mat)
      ..position = vm.Vector3(x, y, z);
    fixtures.add(node);
    return node;
  }

  // ── Focus, hover and picking ──────────────────────────────────────────

  /// Dim every card except the focused one; the focused or hovered card gets
  /// a ring.
  void paintCards() {
    for (final entry in cards.values) {
      final focused = entry.station == this.focused;
      final hovered = entry.station == this.hovered;
      entry.ring.visible = focused || hovered;
      entry.ringMaterial.setBaseColor(
        Rgba(0.56, 0.88, 1.0, focused ? 0.95 : 0.55),
      );
      final dim = this.focused.isNotEmpty && !focused ? 0.45 : 1.0;
      entry.face.baseColorFactor = entry.faceBase * dim;
      entry.body.baseColorFactor = entry.bodyBase * dim;
    }
  }

  void setFocused(String station) {
    if (focused == station) return;
    focused = station;
    paintCards();
  }

  void setHovered(String station) {
    if (hovered == station) return;
    hovered = station;
    paintCards();
  }

  /// The product station whose card is under the screen point, or null.
  /// The ray tests only the card meshes (and their focus rings), so the
  /// model, the desks and the backdrop never block a pick.
  String cardAt(PerspectiveCamera camera, vm.Vector2 screenPoint, Size2D viewSize) {
    final ray = camera.screenPointToRay(screenPoint, viewSize);
    // The card node's own subtree: body, face and ring.
    final hits = scene.raycastAll(ray, where: (node) => _cardOf(node) != null);
    if (hits.isEmpty) return '';
    return _cardOf(hits.first.node) ?? '';
  }

  /// The station of the card [node] belongs to (itself or an ancestor), or
  /// null when the node is not part of a card.
  String? _cardOf(Node node) {
    Node? n = node;
    while (n != null) {
      if (n.name.startsWith('card:')) {
        final station = n.name.substring('card:'.length);
        return cards.containsKey(station) ? station : null;
      }
      n = n.parent;
    }
    return null;
  }
}

/// A card on a desk: its node, focus ring and dimmable materials.
class CardEntry {
  CardEntry({
    required this.station,
    required this.node,
    required this.ring,
    required this.ringMaterial,
    required this.face,
    required this.body,
    required this.faceBase,
    required this.bodyBase,
  });

  final String station;
  final Node node;
  final Node ring;
  final UnlitMaterial ringMaterial;
  final PhysicallyBasedMaterial face;
  final PhysicallyBasedMaterial body;
  final vm.Vector4 faceBase;
  final vm.Vector4 bodyBase;
}

/// A model material's texture names, from the model's own map list.
class _MatSpec {
  const _MatSpec({this.diffuse, this.normal, this.emissive, this.alpha, this.roughnessMap});
  final String? diffuse;
  final String? normal;
  final String? emissive;
  final String? alpha;
  final String? roughnessMap;
}

/// Every node in the subtree rooted at [root], including [root].
Iterable<Node> _subtree(Node root) sync* {
  yield root;
  for (final child in root.children) {
    yield* _subtree(child);
  }
}

// ── Colour helpers ──────────────────────────────────────────────────────

Rgba _rgba(int argb) => Rgba.fromArgb32(0xFF000000 | argb);
Rgba _srgb(int rgb) => Rgba.fromArgb32(0xFF000000 | rgb);
ui.Color _uiColor(Rgba c) => ui.Color.fromARGB(
      (c.a * 255).round(),
      (c.r * 255).round(),
      (c.g * 255).round(),
      (c.b * 255).round(),
    );

PhysicallyBasedMaterial _pbr(int rgb, {required double roughness, required double metalness, double alpha = 1}) {
  final m = PhysicallyBasedMaterial();
  m
    ..setBaseColor(_rgba(rgb))
    ..roughnessFactor = roughness
    ..metallicFactor = metalness;
  if (alpha < 1) m.alphaMode = AlphaMode.blend;
  return m;
}
