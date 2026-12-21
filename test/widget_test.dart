// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-FileCopyrightText: Copyright Contributors to the Loon8:3D
// SPDX-License-Identifier: Apache-2.0
//
// A widget smoke test: the overlay renders the hero, the menu and the room
// panel with a stand-in stage (no GPU), and the menu follows the tree.

import 'package:flutter_test/flutter_test.dart';
import 'package:loon8_3d/bank.dart';
import 'package:loon8_3d/market.dart';
import 'package:loon8_3d/ui.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the overlay offers the lobby row and opens a desk panel', (
    tester,
  ) async {
    final controller = BankController(
      market: const MarketData(
        code: 'ca',
        name: 'Canada',
        currency: 'CAD',
        tagline: 'Watch Your Loonie Rise',
        disclosures: 'Loon8 is a demonstration bank.',
        appUrl: '',
        appStoreUrl: '',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: BankScreen(
          controller: controller,
          stage: const ColoredBox(color: Color(0xFFE9F1F8)),
        ),
      ),
    );

    // The hero carries the market tagline.
    expect(find.text('Watch Your Loonie Rise'), findsOneWidget);

    // The lobby menu: Lobby, both desks and Help.
    expect(find.text('Lobby'), findsOneWidget);
    expect(find.text('Personal Banking'), findsWidgets);
    expect(find.text('Business Banking'), findsWidgets);
    expect(find.text('Help'), findsWidgets);

    // Pick Personal Banking: the panel opens and the menu shows its cards,
    // never the other desk.
    controller.goTo('personal-banking');
    await tester.pump();
    expect(find.text('Personal Banking: your Earn and Equity, side by side.'), findsOneWidget);
    expect(find.text('Earn'), findsWidgets);
    expect(find.text('Equity'), findsWidgets);
    expect(find.text('Business Banking'), findsNothing);
    expect(find.text('Help'), findsNothing);

    // The concierge opens and answers.
    controller.toggleConcierge();
    controller.ask('How does Equity work?');
    await tester.pump();
    expect(find.text('Concierge'), findsOneWidget);
    expect(find.textContaining('From: Equity'), findsWidgets);
  });

  testWidgets('the overlay survives a zero-sized first frame', (tester) async {
    // Android reports a 0x0 surface for the first frames: the overlay's
    // width-derived constraints must not go negative.
    tester.view.physicalSize = const Size(0, 0);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = BankController(
      market: const MarketData(
        code: 'ca',
        name: 'Canada',
        currency: 'CAD',
        tagline: 'Watch Your Loonie Rise',
        disclosures: 'Loon8 is a demonstration bank.',
        appUrl: '',
        appStoreUrl: '',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: BankScreen(
          controller: controller,
          stage: const ColoredBox(color: Color(0xFFE9F1F8)),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    controller.toggleConcierge();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
