// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-FileCopyrightText: Copyright Contributors to the Loon8:3D
// SPDX-License-Identifier: Apache-2.0
//
// The Loon8 3D app: the walkable bank as a native Flutter app on flutter_scene.
// The 3D hall runs behind a real Flutter overlay (ui.dart); this file hosts
// the SceneView, builds the camera from the walk pose, turns drags into look
// and taps into card picks, and ticks the walk. See DESIGN.md 2.

import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerScrollEvent, kPrimaryButton;
import 'package:flutter/services.dart' show LogicalKeyboardKey, KeyDownEvent, KeyRepeatEvent;
import 'package:flutter_scene/scene.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'bank.dart';
import 'theme.dart';
import 'ui.dart';
import 'walk.dart';
import 'world.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  setExternalLauncher((url) {
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  });
  runApp(const Loon8App());
}

class Loon8App extends StatelessWidget {
  const Loon8App({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = BankController();
    return MaterialApp(
      title: 'Loon8 3D',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: kPaper,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kGold,
          brightness: Brightness.light,
          surface: kPaper,
        ),
      ),
      home: BankScreen(
        controller: controller,
        stage: BankStage(controller: controller),
      ),
    );
  }
}

/// The 3D stage: loads the hall, hosts the [SceneView], and handles drag,
/// hover and pick over the 3D view.
class BankStage extends StatefulWidget {
  const BankStage({super.key, required this.controller});
  final BankController controller;

  @override
  State<BankStage> createState() => _BankStageState();
}

class _BankStageState extends State<BankStage> {
  final Hall _hall = Hall();
  final PerspectiveCamera _camera = PerspectiveCamera(
    fovRadiansY: kDefaultFov * math.pi / 180,
    position: vm.Vector3(kStartX, kStandingEye, kStartZ),
    target: vm.Vector3(
      kStartX + math.sin(kStartYaw) * 10,
      kStandingEye + math.sin(kStartPitch) * 10,
      kStartZ - math.cos(kStartYaw) * 10,
    ),
    fovNear: 0.05,
    fovFar: 120,
  );
  final SceneViewController _view = SceneViewController();
  bool _ready = false;

  BankController get c => widget.controller;

  // Pointer bookkeeping: a drag turns the gaze; a press that does not turn is
  // a tap that picks the card under the pointer.
  bool _down = false;
  bool _moved = false;
  Offset _last = Offset.zero;
  Offset _downAt = Offset.zero;

  @override
  void initState() {
    super.initState();
    c.addListener(_onChanged);
    _loadHall();
  }

  Future<void> _loadHall() async {
    await Scene.initializeStaticResources();
    await _hall.build();
    if (!mounted) return;
    _hall.setFocused(c.focusedCard);
    setState(() => _ready = true);
  }

  @override
  void dispose() {
    c.removeListener(_onChanged);
    _hall.scene.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (!mounted || !_ready) return;
    _hall.setFocused(c.focusedCard);
    _hall.setHovered(c.hoveredCard);
    if (c.reduceMotion) {
      c.walk.snap();
      _applyCamera();
      _view.requestFrame();
    }
  }

  /// Build the engine camera from the live walk pose.
  void _applyCamera() {
    final p = c.walk.player;
    _camera
      ..position = vm.Vector3(p.x, p.eye, p.z)
      ..target = vm.Vector3(
        p.x + math.sin(p.yaw) * math.cos(p.pitch) * 10,
        p.eye + math.sin(p.pitch) * 10,
        p.z - math.cos(p.yaw) * math.cos(p.pitch) * 10,
      )
      ..fovRadiansY = p.fov * math.pi / 180;
  }

  Size2D _viewSize(BuildContext context) {
    final s = MediaQuery.sizeOf(context);
    return Size2D(s.width, s.height);
  }

  String _cardAt(Offset p, Size2D size) {
    if (!_ready) return '';
    return _hall.cardAt(_camera, vm.Vector2(p.dx, p.dy), size);
  }

  void _onPointerDown(PointerDownEvent e) {
    if (e.buttons & kPrimaryButton == 0) return;
    _down = true;
    _moved = false;
    _last = e.localPosition;
    _downAt = e.localPosition;
  }

  void _onPointerMove(PointerMoveEvent e, Size2D size) {
    if (!_down) {
      final id = _cardAt(e.localPosition, size);
      if (id != c.hoveredCard) c.setHoveredCard(id);
      return;
    }
    final d = e.localPosition - _last;
    _last = e.localPosition;
    if ((e.localPosition - _downAt).distance > 4) _moved = true;
    if (_moved) c.look(yawDelta: -d.dx * 0.004, pitchDelta: -d.dy * 0.003);
  }

  void _onPointerUp(PointerUpEvent e, Size2D size) {
    if (_down && !_moved) {
      final id = _cardAt(e.localPosition, size);
      if (id.isNotEmpty) c.goTo(id);
    }
    _down = false;
  }

  @override
  Widget build(BuildContext context) {
    final size = _viewSize(context);
    final reduced = c.reduceMotion;

    final Widget stage;
    if (!_ready) {
      stage = const ColoredBox(color: kSky);
    } else {
      stage = SceneView(
        _hall.scene,
        controller: _view,
        cameraBuilder: (elapsed) {
          _applyCamera();
          return _camera;
        },
        onTick: (elapsed, dt) {
          if (!reduced) c.tick(dt);
          _applyCamera();
        },
        reducedMotion: ReducedMotionPolicy.respectPlatform,
        loadingBuilder: (context, progress) => const ColoredBox(
          color: kSky,
          child: Center(child: CircularProgressIndicator()),
        ),
        children: const [],
      );
    }

    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
          return KeyEventResult.ignored;
        }
        final key = event.logicalKey;
        const step = 0.5;
        if (key == LogicalKeyboardKey.keyW ||
            key == LogicalKeyboardKey.arrowUp) {
          c.walkStep(step);
        } else if (key == LogicalKeyboardKey.keyS ||
            key == LogicalKeyboardKey.arrowDown) {
          c.walkStep(-step);
        } else if (key == LogicalKeyboardKey.keyA ||
            key == LogicalKeyboardKey.arrowLeft) {
          c.look(yawDelta: 0.12, pitchDelta: 0);
        } else if (key == LogicalKeyboardKey.keyD ||
            key == LogicalKeyboardKey.arrowRight) {
          c.look(yawDelta: -0.12, pitchDelta: 0);
        } else {
          return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _onPointerDown,
      onPointerMove: (e) => _onPointerMove(e, size),
      onPointerUp: (e) => _onPointerUp(e, size),
      onPointerCancel: (_) => _down = false,
      onPointerSignal: (e) {
        // Wheel steps forward/back.
        if (e is PointerScrollEvent) {
          c.walkStep(e.scrollDelta.dy > 0 ? 0.7 : -0.7);
        }
      },
      child: MouseRegion(
        cursor: c.hoveredCard.isNotEmpty
            ? SystemMouseCursors.click
            : SystemMouseCursors.grab,
        child: stage,
      ),
      ),
    );
  }
}
