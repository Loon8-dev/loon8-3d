// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-FileCopyrightText: Copyright Contributors to the Loon8:3D
// SPDX-License-Identifier: Apache-2.0
//
// The Loon8 3D palette: warm paper, pale sky, deep ink and the brand gold,
// matching the public site and the walkable web build. See DESIGN.md 2.

import 'dart:ui' show Color;

const Color kGold = Color(0xFFB8892A);
const Color kGoldBright = Color(0xFFE2B64A);
const Color kGoldDim = Color(0xFF8A6D26);
const Color kBrandGold = Color(0xFFD4A63A);

const Color kPaper = Color(0xFFF7F4EC);
const Color kPaperSoft = Color(0xFFEFEADE);
const Color kSky = Color(0xFFE9F1F8);

const Color kText = Color(0xFF1C2029);
const Color kTextSoft = Color(0xFF46505C);
const Color kTextDim = Color(0xFF67717E);

/// The brand typeface the signs and card text are set in.
const String kBrandFont = 'Loon8';

const Color kInk = Color(0xFF16191F);
const Color kInk900 = Color(0xFF16191F);
const Color kInk800 = Color(0xFF1F242C);

Color lineColor([double alpha = 0.14]) => Color.fromRGBO(28, 32, 41, alpha);
Color lineBright([double alpha = 0.5]) => Color.fromRGBO(184, 137, 42, alpha);
