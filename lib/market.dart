// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-FileCopyrightText: Copyright Contributors to the Loon8:3D
// SPDX-License-Identifier: Apache-2.0
//
// The brand line, the market name, the currency, the disclosures and the
// customer app origin are market data, resolved at build time from
// --dart-define values (LOON8_MARKETS, LOON8_MARKET, LOON8_APP_URL,
// LOON8_APP_STORE_URL), never written into the source. See DESIGN.md 5.

import 'dart:convert';

class MarketData {
  const MarketData({
    required this.code,
    required this.name,
    required this.currency,
    required this.tagline,
    required this.disclosures,
    required this.appUrl,
    required this.appStoreUrl,
  });

  final String code;
  final String name;
  final String currency;
  final String tagline;
  final String disclosures;
  final String appUrl;
  final String appStoreUrl;

  static MarketData fromEnvironment() {
    const records = String.fromEnvironment('LOON8_MARKETS');
    const market = String.fromEnvironment('LOON8_MARKET');
    const appUrl = String.fromEnvironment('LOON8_APP_URL');
    const appStoreUrl = String.fromEnvironment('LOON8_APP_STORE_URL');
    List<Map<String, dynamic>> parsed = const [];
    if (records.isNotEmpty) {
      try {
        final decoded = jsonDecode(records);
        if (decoded is List) {
          parsed = [
            for (final item in decoded)
              if (item is Map) Map<String, dynamic>.from(item),
          ];
        }
      } catch (_) {
        parsed = const [];
      }
    }
    Map<String, dynamic>? chosen;
    if (parsed.isNotEmpty) {
      chosen = parsed.firstWhere(
        (m) => (m['code'] as String?)?.toLowerCase() == market.toLowerCase(),
        orElse: () => parsed.first,
      );
    }
    String pick(String key) {
      final v = chosen?[key];
      return v is String ? v : '';
    }

    return MarketData(
      code: (pick('code')).toLowerCase(),
      name: pick('name'),
      currency: pick('currency'),
      tagline: pick('tagline'),
      disclosures: pick('disclosures'),
      appUrl: appUrl,
      appStoreUrl: appStoreUrl,
    );
  }

  /// The hero title: the market tagline, or the brand name when no market
  /// record was supplied.
  String get heroTitle => tagline.isEmpty ? 'Loon8' : tagline;
}
