// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-FileCopyrightText: Copyright Contributors to the Loon8:3D
// SPDX-License-Identifier: Apache-2.0
//
// Unit tests for the ported logic: the guide stations, the walk controller and
// grid, the menu tree, the concierge and the card/sign geometry helpers.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:loon8_3d/concierge.dart';
import 'package:loon8_3d/geometry.dart';
import 'package:loon8_3d/market.dart';
import 'package:loon8_3d/stations.dart';
import 'package:loon8_3d/walk.dart';

List<Station> stations(MarketData market) => buildStations(
      market: market.name,
      currency: market.currency,
      disclosures: market.disclosures,
      appUrl: market.appUrl,
      appStoreUrl: market.appStoreUrl,
    );

void main() {
  const market = MarketData(
    code: 'ca',
    name: 'Canada',
    currency: 'CAD',
    tagline: 'Watch Your Loonie Rise',
    disclosures: 'Loon8 is a demonstration bank.',
    appUrl: '',
    appStoreUrl: '',
  );
  final all = stations(market);

  group('stations', () {
    test('every guide place exists with its pose', () {
      expect(
        all.map((s) => s.id).toList(),
        [
          'lobby',
          'personal-banking',
          'business-banking',
          'earn',
          'equity',
          'business-earn',
          'help',
          'open-account',
        ],
      );
      for (final s in all) {
        expect(s.title, isNotEmpty, reason: s.id);
        expect(s.short, isNotEmpty, reason: s.id);
        expect(s.pose.focusY.isFinite, isTrue, reason: s.id);
      }
    });

    test('the card zoom poses narrow the field of view', () {
      for (final id in ['earn', 'equity', 'business-earn']) {
        final s = all.firstWhere((x) => x.id == id);
        expect(s.pose.fov, lessThan(30), reason: id);
        expect(s.pose.eye, greaterThan(1.1), reason: id);
        expect(s.pose.eye, lessThan(kStandingEye), reason: id);
      }
    });

    test('the lobby and desks stand at the hall entrance', () {
      final lobby = all.first;
      expect(lobby.pose.viewX, kStartX);
      expect(lobby.pose.viewZ, kStartZ);
      expect(lobby.pose.eye, 1.62);
      expect(lobby.pose.fov, 58);
    });

    test('the market data is substituted into the lobby copy', () {
      final lobby = all.first;
      expect(lobby.paragraphs.join(' '), contains('Canada'));
      expect(lobby.paragraphs.join(' '), contains('CAD'));
      expect(lobby.paragraphs.join(' '), contains('demonstration bank'));
    });
  });

  group('menu tree', () {
    test('the lobby offers both desks and Help', () {
      expect(chipsFor(null), {'lobby', 'personal-banking', 'business-banking', 'help'});
      expect(chipsFor('lobby'), chipsFor(null));
    });

    test('a desk hides the other desk and shows its own cards', () {
      expect(chipsFor('personal-banking'), {'lobby', 'personal-banking', 'earn', 'equity'});
      expect(chipsFor('earn'), {'lobby', 'personal-banking', 'earn', 'equity'});
      expect(chipsFor('business-banking'), {'lobby', 'business-banking', 'business-earn'});
    });

    test('help stays at the lobby row', () {
      expect(chipsFor('help'), {'lobby', 'personal-banking', 'business-banking', 'help'});
      expect(chipsFor('open-account'), {'lobby', 'personal-banking', 'business-banking', 'help'});
    });
  });

  group('walk controller', () {
    test('starts in the lobby at the model User marker facing the desks', () {
      final w = WalkController(stations: all);
      expect(w.player.x, kStartX);
      expect(w.player.z, kStartZ);
      expect(w.player.yaw, kStartYaw);
      expect(w.player.eye, kStandingEye);
      expect(w.player.fov, kDefaultFov);
      // The lobby aim is Help on the left and the Personal desk on the right.
      expect(w.player.yaw, closeTo(all.first.pose.yaw, 1e-9));
      expect(w.player.pitch, closeTo(all.first.pose.pitch, 1e-9));
    });

    test('goTo sets the target to the station pose and eases there', () {
      final w = WalkController(stations: all);
      w.goTo('personal-banking');
      final p = all.firstWhere((s) => s.id == 'personal-banking').pose;
      expect(w.target.x, p.viewX);
      expect(w.target.z, p.viewZ);
      expect(w.walkingTo?.id, 'personal-banking');
      // Ease for a few seconds of simulated frames.
      for (var i = 0; i < 240; i++) {
        w.tick(1 / 60);
      }
      expect(w.player.x, closeTo(p.viewX, 0.02));
      expect(w.player.z, closeTo(p.viewZ, 0.02));
      expect(w.atTarget, isTrue);
    });

    test('goTo a card zoom lowers the eye and narrows the fov, and walking '
        'restores standing height', () {
      final w = WalkController(stations: all);
      w.goTo('equity');
      for (var i = 0; i < 240; i++) {
        w.tick(1 / 60);
      }
      expect(w.player.eye, closeTo(1.28, 0.02));
      expect(w.player.fov, closeTo(20, 0.5));
      w.walkStep(-0.7);
      expect(w.target.eye, kStandingEye);
      expect(w.target.fov, kDefaultFov);
      for (var i = 0; i < 240; i++) {
        w.tick(1 / 60);
      }
      expect(w.player.eye, closeTo(kStandingEye, 0.02));
      expect(w.player.fov, closeTo(kDefaultFov, 0.5));
    });

    test('look turns and leaves the zoom', () {
      final w = WalkController(stations: all);
      w.goTo('earn');
      final earnYaw = all.firstWhere((s) => s.id == 'earn').pose.yaw;
      w.look(yawDelta: 0.1, pitchDelta: 0.05);
      expect(w.target.eye, kStandingEye);
      expect(w.target.fov, kDefaultFov);
      expect(w.target.yaw, closeTo(earnYaw + 0.1, 1e-9));
    });

    test('the walk grid keeps the visitor off walls and on the floor', () {
      expect(WalkGrid.walkable(kStartX, kStartZ), isTrue);
      // Outside the hall is blocked.
      expect(WalkGrid.walkable(40, 40), isFalse);
      // The lobby approach to the reception island is walkable.
      expect(WalkGrid.walkable(1.45, 1.4), isTrue);
      // The restored west-bay chairs block their cells.
      expect(WalkGrid.walkable(-3.75, 7.75), isFalse);
    });

    test('walking steps forward and slides on the grid', () {
      final w = WalkController(stations: all);
      w.walkStep(0.5);
      // Facing the desks: the target steps 0.5 m along the gaze direction.
      double moved() => math.sqrt(
            math.pow(w.target.x - kStartX, 2) +
                math.pow(w.target.z - kStartZ, 2),
          );
      expect(moved(), closeTo(0.5, 1e-6));
      for (var i = 0; i < 120; i++) {
        w.tick(1 / 60);
      }
      expect(
        math.sqrt(
          math.pow(w.player.x - kStartX, 2) +
              math.pow(w.player.z - kStartZ, 2),
        ),
        greaterThan(0.2),
      );
    });

    test('nearestStation selects desks and Help only, within range', () {
      final w = WalkController(stations: all);
      // At the lobby start, nothing is near.
      expect(w.nearestStation(), isNull);
      // Standing at the Personal desk selects it.
      w.player
        ..x = 4.07
        ..z = 6.4;
      expect(w.nearestStation()?.id, 'personal-banking');
      // Standing at the Business desk selects it.
      w.player
        ..x = -3.94
        ..z = 6.4;
      expect(w.nearestStation()?.id, 'business-banking');
      // Standing at a product card pose does not select the product.
      w.player
        ..x = 3.95
        ..z = 7.2;
      expect(w.nearestStation()?.id, 'personal-banking');
    });
  });

  group('concierge', () {
    final c = Concierge(all);

    test('answers an intent and cites the station', () {
      final r = c.answer('How does Equity work?');
      expect(r.station, 'equity');
      expect(r.reply.cite, contains('Equity'));
    });

    test('never computes a limit', () {
      final r = c.answer('What is my limit?');
      expect(r.station, 'equity');
      expect(r.reply.text, contains("today's letter"));
    });

    test('falls back to the closest guide room on shared words', () {
      final r = c.answer('company registration onboarding');
      expect(r.station, 'business-earn');
    });

    test('says what it can do when nothing matches', () {
      final r = c.answer('zxcvbnm');
      expect(r.station, isNull);
      expect(r.reply.text, contains('walk you to a desk'));
    });
  });

  group('geometry', () {
    test('the rounded prism is a closed, non-degenerate mesh facing outward', () {
      final d = roundedRectPrismData(2.06, 0.88, 0.3, 0.045, segments: 48);
      expect(d.vertexCount, 48 * 2 + 2);
      expect(d.triangleCount, 48 * 4);
      final p = d.positions;
      var minY = double.infinity, maxY = double.negativeInfinity;
      var upCount = 0, downCount = 0;
      for (var i = 0; i < d.vertexCount; i++) {
        minY = math.min(minY, p[i * 3 + 1]);
        maxY = math.max(maxY, p[i * 3 + 1]);
        if (d.normals![i * 3 + 1] > 0.99) upCount++;
        if (d.normals![i * 3 + 1] < -0.99) downCount++;
      }
      expect(minY, closeTo(0.0, 1e-6));
      expect(maxY, closeTo(0.045, 1e-6));
      // One top-cap centre and one bottom-cap centre, both facing out.
      expect(upCount, 1);
      expect(downCount, 1);
    });

    test('the card face quad is a unit-textured upward-facing rectangle', () {
      final d = cardFaceQuadData(0.36, 0.36 / 1.586);
      expect(d.vertexCount, 4);
      expect(d.triangleCount, 2);
      final p = d.positions;
      var minX = double.infinity, maxX = double.negativeInfinity;
      var minZ = double.infinity, maxZ = double.negativeInfinity;
      for (var i = 0; i < 4; i++) {
        minX = math.min(minX, p[i * 3]);
        maxX = math.max(maxX, p[i * 3]);
        minZ = math.min(minZ, p[i * 3 + 2]);
        maxZ = math.max(maxZ, p[i * 3 + 2]);
      }
      expect(maxX - minX, closeTo(0.36, 1e-6));
      expect(maxZ - minZ, closeTo(0.36 / 1.586, 1e-6));
      final uv = d.texCoords!;
      final us = [for (var i = 0; i < 4; i++) uv[i * 2]];
      expect(us.reduce(math.min), 0.0);
      expect(us.reduce(math.max), 1.0);
    });

    test('the sign quad faces +Z with the image top at +Y', () {
      final d = signQuadData(2.4, 0.44);
      final v = d.texCoords!;
      final pos = d.positions;
      for (var i = 0; i < 4; i++) {
        expect(d.normals![i * 3 + 2], closeTo(1.0, 1e-9));
        if (pos[i * 3 + 1] > 0) {
          expect(v[i * 2 + 1], closeTo(0.0, 1e-9));
        } else {
          expect(v[i * 2 + 1], closeTo(1.0, 1e-9));
        }
      }
    });

    test('the focus ring lies flat in XZ', () {
      final d = roundedRectRingData(0.374, 0.245, 0.014, segments: 40);
      final p = d.positions;
      var minX = double.infinity, maxX = double.negativeInfinity, maxY = 0.0;
      for (var i = 0; i < d.vertexCount; i++) {
        minX = math.min(minX, p[i * 3]);
        maxX = math.max(maxX, p[i * 3]);
        maxY = math.max(maxY, p[i * 3 + 1].abs());
      }
      expect(maxY, closeTo(0.0, 1e-9));
      expect(maxX - minX, closeTo(0.374 + 0.028, 1e-6));
      expect(d.triangleCount, 80);
    });
  });
}
