# loon8-3d security

## What this repository is

A Flutter app: the walkable Loon8 bank rendered with `flutter_scene` plus an
overlay of Flutter widgets. It has no server, no database and no credential,
and it cannot move money.

## The boundary

The app collects nothing. No account is created, no credential is stored,
there is no analytics and no third-party request. The concierge answers from
the guide's own text on the device. "Open an account" and "Sign in" leave for
the customer app at the configured origin; this app does not handle a
password, a one-time code or a session.

## Dependencies

`flutter_scene` and the Flutter SDK (`material_ui`, `flutter_svg`,
`url_launcher`). Assets ship in the bundle: the model, its textures, the
environment panorama, the logo masters and the brand face.

## Content integrity

- Every asset is in the app bundle; nothing is fetched at runtime.
- The logo masters live in `assets/logos/` and every platform icon is
  rendered from the mark (`make brand`).
- Market copy is data: the tagline, market name, currency and disclosures
  come from the build's market records.

## Reporting

Report a suspected issue through the group's security process in `SECURITY.md`
at the group root. This repository holds no customer data.

## What is deliberately not here

No environment identifier, licence identifier, pricing table or vendor name.
Those are environment data; this repository is a public artifact.
