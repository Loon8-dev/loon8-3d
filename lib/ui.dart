// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-FileCopyrightText: Copyright Contributors to the Loon8:3D
// SPDX-License-Identifier: Apache-2.0
//
// The Loon8 3D overlay: the head-up bar, the hero, the room panel, the place
// chips, the walk controls, the concierge and the text guide. Real Flutter
// widgets over the 3D view, with semantics, matching the public site's
// layout and palette. See DESIGN.md 2 and 3.

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart' show SystemChrome, SystemUiOverlayStyle;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import 'bank.dart';
import 'concierge.dart';
import 'stations.dart';
import 'theme.dart';

/// The whole app's overlay over the 3D stage.
class BankScreen extends StatefulWidget {
  const BankScreen({super.key, required this.controller, required this.stage});

  final BankController controller;

  /// The 3D view, sized behind the overlay.
  final Widget stage;

  @override
  State<BankScreen> createState() => _BankScreenState();
}

class _BankScreenState extends State<BankScreen> {
  final TextEditingController _question = TextEditingController();
  final FocusNode _questionFocus = FocusNode();

  BankController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    c.addListener(_onChanged);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Color(0x00000000),
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: kPaper,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );
  }

  @override
  void dispose() {
    c.removeListener(_onChanged);
    _question.dispose();
    _questionFocus.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final coarse = mq.size.shortestSide < 700 || _isTouchPlatform(context);
    return _BankControllerScope(
      controller: c,
      child: Scaffold(
        backgroundColor: kPaper,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // The 3D hall fills the stage; the host owns its gestures.
            widget.stage,

            // The hero, hidden once the visitor moves.
            if (!c.textMode && !c.heroHidden) _Hero(controller: c),

            // The room panel.
            if (!c.textMode && c.currentStationOrNull != null)
              _RoomPanel(station: c.currentStationOrNull!),

            // The concierge.
            if (!c.textMode && c.conciergeOpen)
              _ConciergePanel(
                controller: c,
                question: _question,
                questionFocus: _questionFocus,
              ),

            // The head-up bar.
            if (!c.textMode) _HudBar(controller: c),

            // The walk controls for touch devices.
            if (!c.textMode && coarse) _WalkControls(controller: c),

            // The place chips.
            if (!c.textMode) _PlaceChips(controller: c, onPick: c.goTo),

            // The text guide: the whole bank in words.
            if (c.textMode) _Guide(controller: c),
          ],
        ),
      ),
    );
  }

  bool _isTouchPlatform(BuildContext context) =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
}

/// The head-up bar: the Loon8 wordmark, the concierge, the text toggle and
/// the one action.
class _HudBar extends StatelessWidget {
  const _HudBar({required this.controller});
  final BankController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final narrow = MediaQuery.sizeOf(context).width < 600;
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          narrow ? 12 : 20,
          8 + MediaQuery.paddingOf(context).top,
          narrow ? 12 : 20,
          10,
        ),
        decoration: BoxDecoration(
          color: kPaper.withValues(alpha: 0.82),
          border: Border(bottom: BorderSide(color: lineColor())),
        ),
        child: Row(
          children: [
            // The Loon8 wordmark: the site hides its links on a narrow
            // screen; the app drops the wordmark and keeps the actions.
            if (!narrow) ...[
              SvgPicture.asset(
                'assets/logos/loon8-logo.svg',
                width: 104,
                semanticsLabel: 'Loon8',
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Wrap(
                spacing: narrow ? 6 : 10,
                runSpacing: 6,
                alignment: narrow ? WrapAlignment.center : WrapAlignment.end,
                children: [
                  _GhostButton(
                    label: 'Ask the concierge',
                    dense: narrow,
                    onTap: () => c.toggleConcierge(),
                  ),
                  _GhostButton(
                    label: c.textMode ? 'Enter the bank' : 'Read as text',
                    dense: narrow,
                    onTap: () => c.toggleTextMode(),
                  ),
                  _PrimaryButton(
                    label: 'Open an account',
                    dense: narrow,
                    onTap: () => _openAccount(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The hero: the illustrated coin, the market tagline, the guidance and the
/// market line.
class _Hero extends StatelessWidget {
  const _Hero({required this.controller});
  final BankController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final touch = MediaQuery.sizeOf(context).shortestSide < 700 ||
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
          padding: EdgeInsets.fromLTRB(
            narrow ? 16 : 24,
            (narrow ? 78 : 100) + MediaQuery.paddingOf(context).top,
            narrow ? 16 : 24,
            0,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                kPaper.withValues(alpha: 0.96),
                kPaper.withValues(alpha: 0.78),
                kPaper.withValues(alpha: 0.2),
                kPaper.withValues(alpha: 0.0),
              ],
              stops: const [0.0, 0.22, 0.48, 0.66],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // The illustrated coin, as on the public site's hero.
              SvgPicture.asset(
                'assets/logos/loon8-logo-big.svg',
                width: narrow ? 132 : 168,
                semanticsLabel: 'Loon8',
              ),
              const SizedBox(height: 16),
              ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [kGoldDim, kGold],
                ).createShader(bounds),
                child: Text(
                  c.market.heroTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: kBrandFont,
                    fontWeight: FontWeight.w600,
                    fontSize: narrow ? 36 : 44,
                    height: 1.03,
                    letterSpacing: -0.9,
                    color: const Color(0xFFFFFFFF),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                touch
                    ? 'Drag to look. Hold Walk forward to move. Walk up to '
                        'a desk to see its products.'
                    : 'Drag to look. Scroll, or hold W, to walk forward. '
                        'Walk up to a desk to see its products.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: kTextSoft,
                  fontSize: narrow ? 14 : 16,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Loon8 in ${c.market.name} - purchases and balances are kept '
                'in ${c.market.currency}.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: kTextDim, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The room panel: the station's copy and facts, built from the guide record.
class _RoomPanel extends StatelessWidget {
  const _RoomPanel({required this.station});
  final Station station;

  @override
  Widget build(BuildContext context) {
    final bottom = 96 + MediaQuery.paddingOf(context).bottom;
    return Positioned(
      left: 22,
      bottom: bottom,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 370,
          maxHeight: MediaQuery.sizeOf(context).height * 0.5,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: kInk.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: lineColor()),
          ),
          child: Material(
            color: const Color(0xF2FFFFFF),
            borderRadius: BorderRadius.circular(28),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    station.eyebrow.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 12,
                      letterSpacing: 1.6,
                      color: kGold,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Semantics(
                    header: true,
                    child: Text(
                      station.title,
                      style: const TextStyle(
                        fontSize: 20,
                        height: 1.2,
                        letterSpacing: -0.4,
                        fontWeight: FontWeight.w600,
                        color: kText,
                      ),
                    ),
                  ),
                  for (final p in station.paragraphs) ...[
                    const SizedBox(height: 8),
                    _BodyText(p),
                  ],
                  if (station.facts.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(height: 1, color: lineColor()),
                    for (final f in station.facts) _FactRow(fact: f),
                  ],
                  if (station.id == 'open-account') ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _PrimaryButton(
                          label: 'Open an account',
                          onTap: () => _openAccount(context),
                        ),
                        _GhostButton(
                          label: 'Sign in',
                          onTap: () => _signIn(context),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.fact});
  final Fact fact;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 520;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: lineColor())),
      ),
      child: narrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FactTerm(fact.term),
                const SizedBox(height: 2),
                _FactDef(fact.definition),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 118, child: _FactTerm(fact.term)),
                const SizedBox(width: 12),
                Expanded(child: _FactDef(fact.definition)),
              ],
            ),
    );
  }
}

class _FactTerm extends StatelessWidget {
  const _FactTerm(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          letterSpacing: 1.1,
          color: kGold,
          fontWeight: FontWeight.w600,
        ),
      );
}

class _FactDef extends StatelessWidget {
  const _FactDef(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(color: kTextSoft, fontSize: 13, height: 1.55),
      );
}

class _BodyText extends StatelessWidget {
  const _BodyText(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(color: kTextSoft, fontSize: 13, height: 1.6),
      );
}

/// The place chips: the Lobby, then the branch that holds the visitor.
class _PlaceChips extends StatelessWidget {
  const _PlaceChips({required this.controller, required this.onPick});
  final BankController controller;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final shown = c.visibleChips;
    final ordered = [
      'lobby',
      ...c.stations
          .map((s) => s.id)
          .where((id) => id != 'lobby' && shown.contains(id)),
    ];
    final bottom = 14 + MediaQuery.paddingOf(context).bottom;
    return Positioned(
      left: 0,
      right: 0,
      bottom: bottom,
      child: Center(
        child: Container(
          constraints: BoxConstraints(
            maxWidth: (MediaQuery.sizeOf(context).width - 24).clamp(
              0.0,
              double.infinity,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xE0FFFFFF),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: lineColor()),
            boxShadow: const [
              BoxShadow(
                color: Color(0x6620242C),
                blurRadius: 30,
                spreadRadius: -18,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final id in ordered)
                  _Chip(
                    label: c.station(id)?.short ?? id,
                    active: c.currentStation == id ||
                        (id == 'lobby' && c.currentStation.isEmpty),
                    onTap: () => onPick(id),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      child: Material(
        color: const Color(0x00000000),
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: active
                  ? const LinearGradient(
                      colors: [kGoldBright, kGold],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active ? const Color(0xFF241A04) : kTextSoft,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hold-to-walk buttons for touch devices.
class _WalkControls extends StatelessWidget {
  const _WalkControls({required this.controller});
  final BankController controller;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: 20,
      bottom: 96 + MediaQuery.paddingOf(context).bottom,
      child: Column(
        children: [
          _HoldButton(
            label: 'Walk forward',
            onHold: (on) => controller.setHold(on ? 1 : 0),
          ),
          const SizedBox(height: 8),
          _HoldButton(
            label: 'Back',
            onHold: (on) => controller.setHold(on ? -1 : 0),
          ),
        ],
      ),
    );
  }
}

class _HoldButton extends StatelessWidget {
  const _HoldButton({required this.label, required this.onHold});
  final String label;
  final ValueChanged<bool> onHold;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => onHold(true),
      onPointerUp: (_) => onHold(false),
      onPointerCancel: (_) => onHold(false),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
        decoration: BoxDecoration(
          color: const Color(0xE6FFFFFF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: lineBright()),
        ),
        child: Text(label, style: const TextStyle(color: kText, fontSize: 14)),
      ),
    );
  }
}

/// The concierge: the log, the question field and the suggestions.
class _ConciergePanel extends StatelessWidget {
  const _ConciergePanel({
    required this.controller,
    required this.question,
    required this.questionFocus,
  });
  final BankController controller;
  final TextEditingController question;
  final FocusNode questionFocus;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final width = MediaQuery.sizeOf(context).width;
    final height = MediaQuery.sizeOf(context).height;
    final panelWidth =
        width < 420 ? (width - 32).clamp(0.0, double.infinity) : 380.0;
    return Positioned(
      right: 20,
      top: 84 + MediaQuery.paddingOf(context).top,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: panelWidth,
          maxHeight: (height - 140).clamp(0.0, double.infinity),
        ),
        child: Material(
          color: const Color(0xF5FFFFFF),
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: lineBright()),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: const Text(
                            'Concierge',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.4,
                              color: kText,
                            ),
                          ),
                        ),
                      ),
                      _GhostButton(
                        label: 'Close',
                        onTap: () => c.closeConcierge(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final m in c.messages) _MessageBubble(message: m),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: question,
                          focusNode: questionFocus,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (v) {
                            c.ask(v);
                            question.clear();
                          },
                          decoration: InputDecoration(
                            hintText:
                                'Ask about Earn, Equity or Business Earn',
                            hintStyle: const TextStyle(
                              color: kTextDim,
                              fontSize: 14,
                            ),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: lineColor()),
                            ),
                          ),
                          style: const TextStyle(fontSize: 14, color: kText),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _PrimaryButton(
                        label: 'Ask',
                        onTap: () {
                          c.ask(question.text);
                          question.clear();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final s in Concierge.suggestions)
                        _Suggestion(
                          label: s,
                          onTap: () {
                            c.ask(s);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'The concierge walks you to what this site already says. '
                    "It never calculates a limit: your figure comes from "
                    "today's letter in the app.",
                    style: TextStyle(color: kTextDim, fontSize: 12, height: 1.5),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});
  final ConciergeMessage message;

  @override
  Widget build(BuildContext context) {
    final user = message.kind == 'user';
    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: user
              ? const Color(0x3DE2B64A)
              : const Color(0x0A1C2029),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: user
                ? const Color(0x73B8892A)
                : lineColor(),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message.text,
              style: TextStyle(
                color: user ? kText : kTextSoft,
                fontSize: 13,
                height: 1.55,
              ),
            ),
            if (message.cite != null) ...[
              const SizedBox(height: 4),
              Text(
                message.cite!,
                style: const TextStyle(
                  color: kGoldDim,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Suggestion extends StatelessWidget {
  const _Suggestion({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: lineColor()),
          color: const Color(0x0A1C2029),
        ),
        child: Text(
          label,
          style: const TextStyle(color: kTextSoft, fontSize: 12),
        ),
      ),
    );
  }
}

/// The guide: every station written out, what shows when the hall is off.
class _Guide extends StatelessWidget {
  const _Guide({required this.controller});
  final BankController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Positioned.fill(
      top: 76,
      child: Container(
        color: kPaper,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            40 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'The bank, in words',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.6,
                      color: kText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'This is every room of the walkable bank, written out. The '
                    'same words appear in the hall as you walk in.',
                    style: TextStyle(color: kTextSoft, fontSize: 16, height: 1.6),
                  ),
                  for (final s in c.stations) ...[
                    const SizedBox(height: 26),
                    Text(
                      s.eyebrow.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 12,
                        letterSpacing: 1.6,
                        color: kGold,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Semantics(
                      header: true,
                      child: Text(
                        s.title,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.4,
                          color: kText,
                        ),
                      ),
                    ),
                    for (final p in s.paragraphs) ...[
                      const SizedBox(height: 8),
                      Text(
                        p,
                        style: const TextStyle(
                          color: kTextSoft,
                          fontSize: 15,
                          height: 1.65,
                        ),
                      ),
                    ],
                    for (final f in s.facts) _FactRow(fact: f),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A pill button with the brand gold gradient.
class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.onTap,
    this.dense = false,
  });
  final String label;
  final VoidCallback onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Material(
        color: const Color(0x00000000),
        borderRadius: BorderRadius.circular(999),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: const LinearGradient(
              colors: [kGoldBright, kGold],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: dense ? 12 : 18,
                vertical: dense ? 8 : 10,
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: const Color(0xFF241A04),
                  fontWeight: FontWeight.w600,
                  fontSize: dense ? 12 : 14,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A translucent outline button.
class _GhostButton extends StatelessWidget {
  const _GhostButton({
    required this.label,
    required this.onTap,
    this.dense = false,
  });
  final String label;
  final VoidCallback onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Material(
        color: const Color(0x0D1C2029),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(color: lineColor()),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: dense ? 10 : 16,
              vertical: dense ? 8 : 10,
            ),
            child: Text(
              label,
              style: TextStyle(
                color: kText,
                fontWeight: FontWeight.w600,
                fontSize: dense ? 12 : 14,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Open the customer app at its origin, or at the local route when the
/// deployment has not set LOON8_APP_URL.
void _openAccount(BuildContext context) {
  final c = _controllerOf(context);
  final url = c.market.appUrl;
  if (url.isNotEmpty) {
    _launchExternal('$url/open-an-account');
  } else {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('Set LOON8_APP_URL to open the customer app.')),
    );
  }
}

void _signIn(BuildContext context) {
  final c = _controllerOf(context);
  final url = c.market.appUrl;
  if (url.isNotEmpty) {
    _launchExternal('$url/sign-in');
  } else {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('Set LOON8_APP_URL to open the customer app.')),
    );
  }
}

BankController _controllerOf(BuildContext context) =>
    _BankControllerScope.of(context);

/// A simple inherited scope so buttons can reach the controller.
class _BankControllerScope extends InheritedWidget {
  const _BankControllerScope({required this.controller, required super.child});
  final BankController controller;
  static BankController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_BankControllerScope>()!.controller;
  @override
  bool updateShouldNotify(_BankControllerScope oldWidget) =>
      !identical(controller, oldWidget.controller);
}

/// A platform channel free placeholder: the app opens the customer app
/// through the host (web: window.open, native: url_launcher in the shell).
void _launchExternal(String url) {
  _externalLauncher?.call(url);
}

typedef ExternalLauncher = void Function(String url);
ExternalLauncher? _externalLauncher;

/// Registers the host launcher (set once in main.dart).
void setExternalLauncher(ExternalLauncher launcher) {
  _externalLauncher = launcher;
}
