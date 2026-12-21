// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-FileCopyrightText: Copyright Contributors to the Loon8:3D
// SPDX-License-Identifier: Apache-2.0
//
// The guide: every place in the walkable bank, its copy, its facts and the
// camera pose that frames it. The room panel is built from these records and
// the concierge answers from the same text, so the walk and the words cannot
// say different things. The copy matches the public site and the market
// data is substituted at build time by the platform or passed in at runtime.

import 'dart:math' as math;

/// The lobby standing spot: the model's own `User` empty, projected onto the
/// floor. The app's x is the model's x and its z is minus the model's y, so
/// the marker at Blender (-6.60, 4.92) stands at (x -6.60, z -4.92) here.
const double kLobbyViewX = -6.60;
const double kLobbyViewZ = -4.92;

/// A camera pose for a station. `viewX/viewZ` is where the visitor stands,
/// `eye` the eye height, `fov` the vertical field of view in degrees and
/// `focus` the world point looked at.
class Pose {
  const Pose({
    required this.viewX,
    required this.viewZ,
    this.eye = 1.62,
    this.fov = 58,
    required this.focusX,
    required this.focusY,
    required this.focusZ,
  });

  final double viewX;
  final double viewZ;
  final double eye;
  final double fov;
  final double focusX;
  final double focusY;
  final double focusZ;

  /// Yaw so the forward vector (sin yaw, sin pitch, -cos yaw) aims at focus.
  double get yaw {
    final dx = focusX - viewX;
    final dz = focusZ - viewZ;
    return math.atan2(dx, -dz);
  }

  /// Pitch aiming at focus from `eye`.
  double get pitch {
    final dx = focusX - viewX;
    final dz = focusZ - viewZ;
    final len = math.sqrt(dx * dx + dz * dz);
    return math.atan2(focusY - eye, len == 0 ? 1 : len);
  }
}

/// One fact row: a term and its definition.
class Fact {
  const Fact(this.term, this.definition);
  final String term;
  final String definition;
}

/// A place in the bank: the room panel content, its short chip name and pose.
class Station {
  const Station({
    required this.id,
    required this.eyebrow,
    required this.short,
    required this.title,
    required this.paragraphs,
    required this.facts,
    required this.pose,
  });

  final String id;
  final String eyebrow;
  final String short;
  final String title;
  final List<String> paragraphs;
  final List<Fact> facts;
  final Pose pose;

  /// The whole station as one plain line, for the concierge's word fallback.
  String get text =>
      [title, ...paragraphs, for (final f in facts) '${f.term} ${f.definition}']
          .join(' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
}

/// The stations in guide order. The market data (name, currency, disclosures)
/// comes from the build's LOON8_MARKETS record.
List<Station> buildStations({
  required String market,
  required String currency,
  required String disclosures,
  required String appUrl,
  required String appStoreUrl,
}) {
  return [
    Station(
      id: 'lobby',
      eyebrow: 'Loon8',
      short: 'Lobby',
      title: 'A bank you can walk into.',
      paragraphs: [
        'This is the Loon8 lobby. Help is at the reception island and Personal '
            'Banking is the desk beyond it; Business Banking sits further along '
            'the same wall. Drag to look; walk forward with the wheel or W; '
            'walk up to a desk and its products appear below.',
        'Loon8 in $market - purchases and balances are kept in $currency. '
            '$disclosures',
      ],
      facts: [],
      pose: const Pose(
        viewX: kLobbyViewX,
        viewZ: kLobbyViewZ,
        focusX: 4.73,
        focusY: 1.05,
        focusZ: 4.73,
      ),
    ),
    const Station(
      id: 'personal-banking',
      eyebrow: 'Personal Banking',
      short: 'Personal Banking',
      title: 'Personal Banking: your Earn and Equity, side by side.',
      paragraphs: [
        'Personal banking sits beside the reception island: Earn, the consumer '
            'debit account kept near zero, and Equity, the home-equity credit '
            'card, each set out on the desk. One conversation, one person, your '
            'account.',
      ],
      facts: [
        Fact(
          'Earn',
          'An everyday consumer account kept near zero, carried by its own '
              'debit card. A short balance is topped up at the tap from your '
              'own lowest-yielding place.',
        ),
        Fact(
          'Equity',
          "A revolving credit line secured by a second charge on your home, "
              'drawn through a credit card. What backs it is the equity, never '
              "the house's price.",
        ),
        Fact(
          'Open an account',
          'Bring the assets you already own. We will show you your limit '
              'before you spend a cent.',
        ),
      ],
      pose: Pose(
        viewX: 4.07,
        viewZ: 6.4,
        eye: 1.62,
        fov: 58,
        focusX: 4.07,
        focusY: 1.15,
        focusZ: 9.15,
      ),
    ),
    const Station(
      id: 'business-banking',
      eyebrow: 'Business Banking',
      short: 'Business Banking',
      title: 'Business Banking: Business Earn, with room to talk.',
      paragraphs: [
        "The business side of the floor carries Business Earn: the same "
            'zero-balance account and debit card, for a business. The account '
            'holder is a business and nothing else changes - the operating '
            'account stays near zero, a short balance is topped up at the tap '
            "from the business's own lowest-yielding place, and its cash keeps "
            'working.',
      ],
      facts: [
        Fact(
          'Business Earn',
          'A business account kept near zero, carried by its own debit card.',
        ),
        Fact(
          'Onboarding',
          'The entity details, the authorised signatory and the business '
              'account on approval - a real journey, not a form letter.',
        ),
        Fact(
          'Not',
          'Not a corporate sweep account: nothing moves that the business did '
              'not set up.',
        ),
      ],
      pose: Pose(
        viewX: -3.94,
        viewZ: 6.4,
        eye: 1.62,
        fov: 58,
        focusX: -3.94,
        focusY: 1.15,
        focusZ: 9.15,
      ),
    ),
    const Station(
      id: 'earn',
      eyebrow: 'Personal - debit card',
      short: 'Earn',
      title: 'Earn: your money keeps working, from a near-zero account.',
      paragraphs: [
        'An everyday consumer account kept near zero, carried by its own debit '
            'card. A purchase is debited from the account and approved on the '
            'spot, the way any debit card works. The account holds only what '
            'the next purchases need, so the rest stays where it earns.',
        'When the account cannot cover a purchase, the tap tops it up from your '
            'own places - the lowest-yielding first, so the best-yielding money '
            'stays invested - and then posts the purchase. The top-up and the '
            'debit are one batch: both land, or neither does. Nothing is sold '
            'at the checkout.',
      ],
      facts: [
        Fact('Account', 'An everyday consumer account, kept near zero.'),
        Fact(
          'Card',
          'Its own debit card on that account. A purchase is debited and '
              'approved on the spot.',
        ),
        Fact(
          'Short balance',
          'The tap tops it up from the lowest-yielding place, then posts the '
              'purchase. If your own places cannot cover it in full, the '
              'purchase declines and the account is never debited.',
        ),
        Fact(
          'Spare cash',
          'Dividends, a linked account or part of a paycheque settle what the '
              'card has drawn.',
        ),
        Fact(
          'Not',
          'A credit line, a margin account, or automatic liquidation at the '
              'till.',
        ),
      ],
      pose: Pose(
        viewX: 3.95,
        viewZ: 7.2,
        eye: 1.28,
        fov: 20,
        focusX: 3.95,
        focusY: 1.2035,
        focusZ: 8.79,
      ),
    ),
    const Station(
      id: 'equity',
      eyebrow: 'Personal - credit card',
      short: 'Equity',
      title: "Equity: your home's equity, without breaking your mortgage.",
      paragraphs: [
        'A revolving credit line secured by a second charge on your home, '
            'drawn through a credit card. The card sits behind the existing '
            'mortgage as a second, registered charge; the first mortgage is '
            'untouched and the existing mortgage never moves.',
        "What backs the card is the equity, never the house's price. The limit "
            'comes from an independent valuation of the property, taken at the '
            'cautious end of the range, minus everything already secured '
            'against it. The limit is fixed for the day once it is worked out; '
            'a price we cannot confirm today contributes zero rather than its '
            'last known value.',
      ],
      facts: [
        Fact(
          'Value counted',
          '1,000,000.00 - home value at the cautious end of the appraisal',
        ),
        Fact(
          'Lendable',
          '750,000.00 - a share of the value the policy allows',
        ),
        Fact(
          'Less the first mortgage',
          '550,000.00 - any charge already registered is deducted too',
        ),
        Fact(
          'Your limit today',
          '200,000.00 - what the card may draw, today',
        ),
        Fact(
          'If values fall',
          "The next day's limit is lower; you do not owe the difference, and "
              'you are not asked to top anything up.',
        ),
        Fact('Not', 'A debit account, and not the price of the house.'),
      ],
      pose: Pose(
        viewX: 4.43,
        viewZ: 7.2,
        eye: 1.28,
        fov: 20,
        focusX: 4.43,
        focusY: 1.2035,
        focusZ: 8.79,
      ),
    ),
    const Station(
      id: 'business-earn',
      eyebrow: 'Business - debit card',
      short: 'Business Earn',
      title: 'Business Earn: the same zero-balance account, for a business.',
      paragraphs: [
        'A business account kept near zero, carried by its own debit card. The '
            "business's operating cash stays working instead of sitting idle; "
            'a purchase is debited from the account and approved on the spot.',
        "When the account cannot cover a purchase, the tap tops it up from the "
            "business's own places - the lowest-yielding first - and posts the "
            'purchase. The top-up and the debit are one batch. It is not a '
            'corporate sweep account: the business is the account holder, and '
            'nothing moves that the business did not set up.',
      ],
      facts: [
        Fact('Account', 'A business account kept near zero.'),
        Fact('Card', 'Its own debit card on that account.'),
        Fact(
          'Source of funds',
          "The business's own cash, as it is spent.",
        ),
        Fact(
          'Difference from Earn',
          'The account holder is a business, nothing else.',
        ),
      ],
      pose: Pose(
        viewX: -3.59,
        viewZ: 7.2,
        eye: 1.28,
        fov: 20,
        focusX: -3.59,
        focusY: 1.2035,
        focusZ: 8.79,
      ),
    ),
    const Station(
      id: 'help',
      eyebrow: 'Help',
      short: 'Help',
      title: 'Questions, and where to ask them.',
      paragraphs: [],
      facts: [
        Fact(
          'If my assets fall in value, do I owe the difference?',
          'No. Your limit is recomputed the next day from what the assets are '
              'then worth. What you have already spent is repaid on the terms '
              'of your agreement.',
        ),
        Fact(
          'What happens if I am spending when something fails?',
          'A slow or missing answer on a payment always declines. A decline '
              'costs you a second; an approval made on a guess would cost much '
              'more.',
        ),
        Fact(
          'Can I freeze the card myself?',
          'Yes, in the app, in one tap, and unfreeze it the same way. A frozen '
              'card is declined before any decision is made.',
        ),
        Fact(
          'How do I reach a person?',
          'Support is in the app and by email. A demonstration bank has no live '
              'contact line; this site exists to show the product.',
        ),
      ],
      pose: Pose(
        viewX: 2.2,
        viewZ: 4.8,
        eye: 1.62,
        fov: 58,
        focusX: 5.4,
        focusY: 0.95,
        focusZ: 0.3,
      ),
    ),
    const Station(
      id: 'open-account',
      eyebrow: 'Open an account',
      short: 'Open an account',
      title: 'Open an account in minutes.',
      paragraphs: [
        'Bring the assets you already own. We will show you your limit before '
            'you spend a cent.',
      ],
      facts: [],
      pose: Pose(
        viewX: 1.5,
        viewZ: 9.0,
        focusX: 1.0,
        focusY: 2.4,
        focusZ: 11.1,
      ),
    ),
  ];
}

/// The bank is a small tree: the Lobby at the root, two desks and the Help
/// desk under it, each desk's products under the desk. The menu shows only the
/// level the visitor is on plus the way back.
const Map<String, List<String>> kBranches = {
  'personal-banking': ['earn', 'equity'],
  'business-banking': ['business-earn'],
};

const Map<String, String> kParentOf = {
  'earn': 'personal-banking',
  'equity': 'personal-banking',
  'business-earn': 'business-banking',
};

const List<String> kDesks = ['personal-banking', 'business-banking'];
const List<String> kLobbyPlaces = ['personal-banking', 'business-banking', 'help'];
const Set<String> kNotInMenu = {'open-account'};

/// Places that have a standing spot on the floor: walking near them selects
/// them. A product card is only selected by chip, click or concierge.
const Set<String> kNearPlaces = {'personal-banking', 'business-banking', 'help'};

/// The visible chips for a place: the Lobby, then the branch that holds it -
/// the desk and its products, never the other desk. Help sits beside the desks
/// at the Lobby.
Set<String> chipsFor(String? id) {
  final shown = <String>{'lobby'};
  if (id == null || id.isEmpty || id == 'lobby' || id == 'help' || kNotInMenu.contains(id)) {
    shown.addAll(kLobbyPlaces);
    return shown;
  }
  final desk = kBranches.containsKey(id) ? id : (kParentOf[id] ?? 'personal-banking');
  shown.add(desk);
  shown.addAll(kBranches[desk]!);
  return shown;
}

/// The walk grid: the model's floor plan at 0.5 m. 0 is walkable, 1 is blocked
/// (wall, island, kiosk or chair). Measured once from the model's own
/// triangles, with the desks and the kept chairs stamped in.
class WalkGrid {
  static const double originX = -10.5;
  static const double originZ = -11.75;
  static const double step = 0.5;

  static const List<String> rows = [
    '000000000000000000000000000000000000000000',
    '000000000000010000000100000001000000000000',
    '000000000000110000001100000011000000000000',
    '000000000000110000001100000011000110111000',
    '000000000011111000111110001111100111111000',
    '000000000011111000111110001111100111111000',
    '000000000011111000111110001111100110001110',
    '000110000011011000111110001111100000001110',
    '000110000011000000111110001101100000001110',
    '001110000000000000000000000000000000000000',
    '001100000000000000000000000000000000000000',
    '011000000000000000000000000000000000000000',
    '011100000000000000000000000000000000000000',
    '000000000000001111100001111100000000000000',
    '000110000000001111100001111100000000000000',
    '000110000000001111100001111100000000000000',
    '001100000000000000000000000000000000000000',
    '011100000000000000000000000000011000001110',
    '011000000000000000000000000000111110000110',
    '001000000000000000000000000000011110000000',
    '000110000000000000000000000000111110000010',
    '000110000000000000000000000000111110000010',
    '001100000000000000000000000001110000000010',
    '001110000000000000000000000011111000000010',
    '011000000000000000000000000011111000000010',
    '011000000000000000000000000011111110000010',
    '000001111000000000000000000000111110000010',
    '000111111000000000000000000000111110000000',
    '000111100000000000000000000000011110001110',
    '000001100000000000000000000000011000000110',
    '000000000000000000000000000000001000000000',
    '000000000000000000000000000000000000000000',
    '000000000000000000000000000000000000000000',
    '000000000000000000000000000000000000000000',
    '000001100000000000000000000000000000000000',
    '000111100000000000000000000000000000000000',
    '000111111000000000000000000000000000000000',
    '000001111000000000000000000000000000000000',
    '000000000001101100011111000000110000001110',
    '011100000001111100011111000110110000001110',
    '011100000001111100011111000111110000001110',
    '011110000001111100011111000111110000001100',
    '001111000001111100011111000111110000011100',
    '001111110000110000001100000011000001111100',
    '000111110000110000001100000011000001110000',
    '000001110000100000001000000010000001110000',
    '000000000000000000000000000000000000000000',
  ];

  static bool walkable(double x, double z) {
    final c = ((x - originX) / step).floor();
    final r = ((z - originZ) / step).floor();
    if (r < 0 || r >= rows.length || c < 0 || c >= rows[r].length) return false;
    return rows[r][c] == '0';
  }
}
