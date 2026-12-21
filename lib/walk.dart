// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-FileCopyrightText: Copyright Contributors to the Loon8:3D
// SPDX-License-Identifier: Apache-2.0
//
// The visitor's walk: a floor-plane position with a yaw, pitch, eye height and
// field of view, eased toward a target pose. Free of rendering so it can be
// unit tested. The camera is built from this in world.dart. See DESIGN.md 2.

import 'dart:math' as math;

import 'stations.dart';

/// Where the visitor starts: on the model's own `User` marker, with the
/// Lobby facing Help and the Personal desk. The marker is an empty in
/// `bank.glb`; its floor position is (x -6.60, z -4.92), and the focus in
/// `lib/stations.dart` is the midpoint between the Help desk and the
/// Personal desk.
const double kStartX = kLobbyViewX;
const double kStartZ = kLobbyViewZ;
const double kStartYaw = 2.2762887268119316;
const double kStartPitch = -0.03828108201706898;

/// Standing eye height and the wide default field of view. A product card
/// zoom lowers the eye and narrows the fov; any manual move restores both.
const double kStandingEye = 1.62;
const double kDefaultFov = 58;

/// One pose in the hall. `yaw` 0 looks along -Z; `pitch` positive looks up.
class WalkPose {
  WalkPose({
    this.x = kStartX,
    this.z = kStartZ,
    this.yaw = kStartYaw,
    this.pitch = kStartPitch,
    this.eye = kStandingEye,
    this.fov = kDefaultFov,
  });

  double x;
  double z;
  double yaw;
  double pitch;
  double eye;
  double fov;

  void setFrom(WalkPose other) {
    x = other.x;
    z = other.z;
    yaw = other.yaw;
    pitch = other.pitch;
    eye = other.eye;
    fov = other.fov;
  }

  void copyInto(WalkPose other) => other.setFrom(this);
}

/// The walk controller: eases the live pose toward the target pose, moves on
/// the model's collision grid, and snaps to a station's pose.
class WalkController {
  WalkController({List<Station>? stations, WalkPose? start})
      : _stations = stations ?? const [],
        player = WalkPose(),
        target = WalkPose(),
        _stationById = {for (final s in stations ?? const <Station>[]) s.id: s} {
    if (start != null) {
      player.setFrom(start);
      target.setFrom(start);
    }
  }

  final List<Station> _stations;
  final Map<String, Station> _stationById;

  final WalkPose player;
  final WalkPose target;

  /// The station the camera is walking to, or null when not on a walk.
  Station? walkingTo;

  /// Whether the visitor has moved by hand since the last station snap.
  bool manualWalk = false;

  /// True once the eased pose matches the target closely enough to call the
  /// walk settled.
  bool get atTarget =>
      (target.x - player.x).abs() < 0.12 &&
      (target.z - player.z).abs() < 0.12 &&
      (target.yaw - player.yaw).abs() < 0.02;

  /// Restores the standing eye and the wide field of view. Called on every
  /// manual move so leaving a card zoom never leaves the camera at desk level.
  void leaveZoom() {
    target.eye = kStandingEye;
    target.fov = kDefaultFov;
  }

  /// A chip or concierge answer: set the target to the station's pose.
  void goTo(String id) {
    final station = _stationById[id];
    if (station == null) return;
    if (id == 'lobby') {
      target
        ..x = kStartX
        ..z = kStartZ
        ..yaw = kStartYaw
        ..pitch = kStartPitch
        ..eye = kStandingEye
        ..fov = kDefaultFov;
      walkingTo = null;
      manualWalk = false;
      return;
    }
    final p = station.pose;
    target
      ..x = p.viewX
      ..z = p.viewZ
      ..yaw = p.yaw
      ..pitch = p.pitch
      ..eye = p.eye
      ..fov = p.fov;
    walkingTo = station;
    manualWalk = false;
  }

  /// Step forward by [amount] metres along the floor, sliding on the grid.
  void walkStep(double amount) {
    walkingTo = null;
    manualWalk = true;
    leaveZoom();
    final forwardX = math.sin(target.yaw);
    final forwardZ = -math.cos(target.yaw);
    final nx = target.x + forwardX * amount;
    final nz = target.z + forwardZ * amount;
    if (WalkGrid.walkable(nx, target.z)) target.x = nx;
    if (WalkGrid.walkable(target.x, nz)) target.z = nz;
  }

  /// Turn by [yawDelta] radians and pitch by [pitchDelta], clamped.
  void look({required double yawDelta, required double pitchDelta}) {
    target.yaw += yawDelta;
    target.pitch = (target.pitch + pitchDelta).clamp(-0.9, 0.7);
    walkingTo = null;
    manualWalk = true;
    leaveZoom();
  }

  /// Ease the live pose toward the target. Returns true while still moving.
  bool tick(double dt) {
    final k = 1 - math.pow(0.0015, dt);
    final beforeX = player.x, beforeZ = player.z;
    player.x += (target.x - player.x) * k;
    player.z += (target.z - player.z) * k;
    player.yaw += (target.yaw - player.yaw) * k;
    player.pitch += (target.pitch - player.pitch) * k;
    player.eye += (target.eye - player.eye) * k;
    player.fov += (target.fov - player.fov) * k;
    final moved = (player.x - beforeX).abs() > 1e-5 || (player.z - beforeZ).abs() > 1e-5;
    return moved || !atTarget;
  }

  /// Snap the live pose to the target (reduced motion, and the no-loop path).
  void snap() => player.setFrom(target);

  /// Places that have a standing spot on the floor: the two desks and the
  /// help desk. A product card is chosen (chip, click or concierge), never by
  /// walking past its desk.
  Station? nearestStation({double threshold = 3.6}) {
    Station? best;
    var bestDist = double.infinity;
    for (final station in _stations) {
      if (!kNearPlaces.contains(station.id)) continue;
      final d = math.sqrt(
        math.pow(station.pose.viewX - player.x, 2) +
            math.pow(station.pose.viewZ - player.z, 2),
      );
      if (d < bestDist) {
        bestDist = d;
        best = station;
      }
    }
    return bestDist < threshold ? best : null;
  }
}
