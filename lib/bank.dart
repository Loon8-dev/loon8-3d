// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-FileCopyrightText: Copyright Contributors to the Loon8:3D
// SPDX-License-Identifier: Apache-2.0
//
// The app state: the guide's stations, the walk controller, the menu tree and
// the concierge. The overlay widgets read this; the 3D world is driven from
// it. Kept free of Flutter widgets so the logic is unit tested.

import 'package:flutter/foundation.dart';

import 'concierge.dart';
import 'market.dart';
import 'stations.dart';
import 'walk.dart';

class BankController extends ChangeNotifier {
  BankController({MarketData? market})
      : market = market ?? MarketData.fromEnvironment() {
    stations = buildStations(
      market: this.market.name,
      currency: this.market.currency,
      disclosures: this.market.disclosures,
      appUrl: this.market.appUrl,
      appStoreUrl: this.market.appStoreUrl,
    );
    _byId = {for (final s in stations) s.id: s};
    walk = WalkController(stations: stations);
    concierge = Concierge(stations);
  }

  final MarketData market;
  late final List<Station> stations;
  late final Map<String, Station> _byId;
  late final WalkController walk;
  late final Concierge concierge;

  /// The place whose room panel is open ('' for none).
  String currentStation = '';

  /// The product card currently focused ('' for none).
  String focusedCard = '';

  /// The card under the pointer ('' for none).
  String hoveredCard = '';

  /// Whether the hero overlay is hidden (it hides on the first move).
  bool heroHidden = false;

  /// Whether the guide is shown in place of the hall.
  bool textMode = false;

  /// Whether the platform asks for reduced motion.
  bool reduceMotion = false;

  void setReduceMotion(bool value) {
    if (reduceMotion == value) return;
    reduceMotion = value;
    notifyListeners();
  }

  /// Whether the concierge panel is open.
  bool conciergeOpen = false;

  /// The concierge conversation.
  final List<ConciergeMessage> messages = [];

  /// Hold direction for the touch walk buttons: 1 forward, -1 back, 0 none.
  int holdDir = 0;

  /// The stations the menu currently offers.
  Set<String> get visibleChips => chipsFor(currentStation);

  void setHold(int dir) {
    holdDir = dir;
  }

  /// Advance the walk and the hold button. Called each frame by the host.
  void tick(double dt) {
    if (holdDir != 0) walk.walkStep(holdDir * 3.6 * dt);
    final moving = walk.tick(dt);
    if (walk.walkingTo != null && walk.atTarget) {
      onWalkSettled();
    } else if (walk.manualWalk &&
        (walk.target.x - walk.player.x).abs() + (walk.target.z - walk.player.z).abs() >
            0.4) {
      syncNearStation();
    }
    if (!moving) return;
    notifyListeners();
  }

  Station? station(String id) => _byId[id];

  Station? get currentStationOrNull =>
      currentStation.isEmpty ? null : _byId[currentStation];

  /// A chip or a card click: walk to the station and open its panel.
  void goTo(String id) {
    if (!_byId.containsKey(id)) return;
    walk.goTo(id);
    if (id == 'lobby') {
      currentStation = '';
      focusedCard = '';
      hoveredCard = '';
      _hideHero();
      return;
    }
    _hideHero();
    _show(id);
  }

  void _show(String id) {
    if (currentStation == id) return;
    currentStation = id;
    focusedCard = _byId.containsKey(id) && kParentOf.containsKey(id) ? id : '';
    notifyListeners();
  }

  void _hideHero() {
    if (heroHidden) return;
    heroHidden = true;
    notifyListeners();
  }

  /// A manual step forward or back. Any manual move leaves a card zoom and
  /// re-evaluates the place when the walk settles.
  void walkStep(double amount) {
    walk.walkStep(amount);
    _manualMoved();
  }

  /// A manual look (drag).
  void look({required double yawDelta, required double pitchDelta}) {
    walk.look(yawDelta: yawDelta, pitchDelta: pitchDelta);
    _manualMoved();
  }

  void _manualMoved() {
    _hideHero();
    notifyListeners();
  }

  /// The visitor walked near a desk: show that place, or clear to the lobby.
  void syncNearStation() {
    final near = walk.nearestStation();
    if (near != null) {
      if (currentStation != near.id) {
        currentStation = near.id;
        focusedCard = '';
        notifyListeners();
      }
    } else if (currentStation.isNotEmpty) {
      currentStation = '';
      focusedCard = '';
      hoveredCard = '';
      notifyListeners();
    }
  }

  void setHoveredCard(String id) {
    if (hoveredCard == id) return;
    hoveredCard = id;
    notifyListeners();
  }

  /// The walk settled on the station being walked to.
  void onWalkSettled() {
    final dest = walk.walkingTo;
    walk.walkingTo = null;
    if (dest != null && dest.id != 'lobby') _show(dest.id);
  }

  void toggleTextMode() {
    textMode = !textMode;
    notifyListeners();
  }

  void setTextMode(bool on) {
    if (textMode == on) return;
    textMode = on;
    notifyListeners();
  }

  void toggleConcierge() {
    conciergeOpen = !conciergeOpen;
    notifyListeners();
  }

  void closeConcierge() {
    if (!conciergeOpen) return;
    conciergeOpen = false;
    notifyListeners();
  }

  /// Ask the concierge a question: add both turns and walk to the station it
  /// cites.
  void ask(String question) {
    final q = question.trim();
    if (q.isEmpty) return;
    messages.add(ConciergeMessage(kind: 'user', text: q));
    final result = concierge.answer(q);
    messages.add(result.reply);
    notifyListeners();
    final target = result.station;
    if (target != null) goTo(target);
  }
}
