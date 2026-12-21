// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-FileCopyrightText: Copyright Contributors to the Loon8:3D
// SPDX-License-Identifier: Apache-2.0
//
// The concierge: a grounded guide that answers from the guide text only and
// walks the visitor to the room holding the answer. Intent is a short keyword
// map - a demonstration guide, not a model. It never computes a limit.
// See DESIGN.md 4.

import 'stations.dart';

/// One turn in the concierge log.
class ConciergeMessage {
  const ConciergeMessage({required this.kind, required this.text, this.cite});
  final String kind; // 'user' | 'guide'
  final String text;
  final String? cite;
}

class ConciergeIntent {
  const ConciergeIntent(this.pattern, this.station, this.reply);
  final RegExp pattern;
  final String station;
  final String reply;
}

class Concierge {
  Concierge(List<Station> stations)
      : _byId = {for (final s in stations) s.id: s},
        _text = {for (final s in stations) s.id: s.text};

  final Map<String, Station> _byId;
  final Map<String, String> _text;

  static const List<String> suggestions = [
    'What is Earn?',
    'How does Equity work?',
    'What is Business Earn?',
    'What backs the card?',
    'Which card is for me?',
  ];

  static final List<ConciergeIntent> _intents = [
    ConciergeIntent(
      RegExp(r'\b(how much|my limit|what.s my limit|can i borrow|how much can i)\b', caseSensitive: false),
      'equity',
      "I cannot say a limit: yours comes from today's letter in the app, which "
          'lists counted, lendable, limit and available, fixed for the day.',
    ),
    ConciergeIntent(
      RegExp(r'\b(earn|debit|top.?up|near.?zero|zero.balance)\b', caseSensitive: false),
      'earn',
      'Earn is the consumer debit card on an account kept near zero. A short '
          'balance is topped up at the tap from your own lowest-yielding place, '
          'and the top-up and the debit land as one batch. Nothing is sold at '
          'the checkout.',
    ),
    ConciergeIntent(
      RegExp(r'\b(business|company|business earn)\b', caseSensitive: false),
      'business-earn',
      'Business Earn is the same zero-balance account and debit card for a '
          'business. The account holder is a business and nothing else changes.',
    ),
    ConciergeIntent(
      RegExp(r'\b(equity|home|house|mortgage|property|charge)\b', caseSensitive: false),
      'equity',
      'Equity is a credit line secured by a second charge on your home. The '
          'card sits behind the existing mortgage, and what backs it is the '
          "equity: the value less the first mortgage and any charge already "
          "registered, never the house's price.",
    ),
    ConciergeIntent(
      RegExp(r'\b(back|backs|collateral|what backs|portfolio|fund)\b', caseSensitive: false),
      'equity',
      "What backs the card is the equity in a home you own - value less the "
          "first mortgage and any charge already registered - never the house's "
          'price. The limit is worked out from that and fixed for the day.',
    ),
    ConciergeIntent(
      RegExp(r'\b(limit|ladder|counted|lendable|available|stale|ceiling)\b', caseSensitive: false),
      'equity',
      'The daily letter runs counted, lendable, limit, available. A stale '
          'price counts for nothing, pending purchases are already spent, and '
          'the combined ceiling beats any headroom in either part.',
    ),
    ConciergeIntent(
      RegExp(r'\b(repay|sweep|payback|pay back|dividend|payroll)\b', caseSensitive: false),
      'equity',
      'A payment is a small loan repaid by money arriving anyway. You choose '
          'which sources take part - dividends, a linked account, part of a '
          'paycheque - and nothing moves that you did not enable.',
    ),
    ConciergeIntent(
      RegExp(r'\b(safe|security|custody|hold my|fall|decline|fail)\b', caseSensitive: false),
      'open-account',
      'Your assets stay yours and nothing is sold when you spend. Every '
          'decision is on record, and a slow or missing answer on a payment '
          'always declines.',
    ),
    ConciergeIntent(
      RegExp(r'\b(rate|fee|interest|foreign|exchange|charge a fee)\b', caseSensitive: false),
      'help',
      'Interest is charged only on what you draw. The annual fee is stated once '
          'before you open an account, and foreign spending uses the rate the '
          'scheme sets, shown on your statement.',
    ),
    ConciergeIntent(
      RegExp(r'\b(which card|for me|choose|recommend|best card)\b', caseSensitive: false),
      'earn',
      'Earn and Business Earn spend your own money from an account kept near '
          'zero; Equity is a credit line against your home. If you share your '
          'portfolio, Business Earn is the business account. Walk the two desks '
          'to compare them.',
    ),
    ConciergeIntent(
      RegExp(r'\b(open|account|sign|start|apply)\b', caseSensitive: false),
      'open-account',
      'Open an account in minutes - bring the assets you already own, and we '
          'will show you your limit before you spend a cent.',
    ),
    ConciergeIntent(
      RegExp(r'\b(help|support|person|contact|question)\b', caseSensitive: false),
      'help',
      'Support is in the app and by email. A demonstration bank has no live '
          'contact line; this site exists to show the product.',
    ),
  ];

  /// The reply to [question]: the matched intent or the guide's closest room,
  /// together with the station to walk to (or null).
  ({ConciergeMessage reply, String? station}) answer(String question) {
    final q = question.trim();
    final intent = _intents.where((it) => it.pattern.hasMatch(q)).firstOrNull;
    if (intent != null) {
      final station = _byId[intent.station];
      return (
        reply: ConciergeMessage(
          kind: 'guide',
          text: intent.reply,
          cite: station == null ? null : 'From: ${station.short} - ${station.title}',
        ),
        station: intent.station,
      );
    }

    // No intent matched: the guide's own text, first sentence of the closest
    // room by shared words. Never a number, never a claim outside the guide.
    final words = q
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.length > 3)
        .toList();
    String? bestId;
    var bestScore = 0;
    for (final entry in _text.entries) {
      final lower = entry.value.toLowerCase();
      var score = 0;
      for (final w in words) {
        if (lower.contains(w)) score += 1;
      }
      if (score > bestScore) {
        bestScore = score;
        bestId = entry.key;
      }
    }
    if (bestId != null && bestScore > 0) {
      final station = _byId[bestId]!;
      final text = _text[bestId]!;
      final first = text.split(RegExp(r'(?<=\.)\s')).first;
      return (
        reply: ConciergeMessage(
          kind: 'guide',
          text: first.isEmpty ? station.title : first,
          cite: 'From: ${station.short} - ${station.title}',
        ),
        station: bestId,
      );
    }

    return (
      reply: const ConciergeMessage(
        kind: 'guide',
        text: 'I can walk you to a desk: Personal Banking for Earn and Equity, '
            'or Business Banking for Business Earn. Ask about one of those, or '
            'open the guide below.',
      ),
      station: null,
    );
  }
}
