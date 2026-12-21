# loon8-3d

The Loon8 bank as a place you walk into, as a native Flutter app on
`flutter_scene`: a futuristic branch interior with the two consulting desks
and their product cards, a guide, a menu tree and a concierge - running on
the GPU in Flutter, on Android, iOS, web, macOS, Windows and Linux.

## What it is

A bright, walkable branch hall built from a glTF model of the futuristic
interior: the reception island with its LED-edged disc and feature screen,
the three consulting desks in the south bays with their monitors and
keyboards, shell chairs on chrome pedestals, columnar evergreens in white
planters, and a hex-tiled floor. The hall is the model's own; the app adds
only the product cards on the desks and the two desk names on the wall behind
them - Personal Banking in the east bay (Earn and Equity) and Business
Banking in the west bay (Business Earn).

The cards are the public site's design at 2x life size, standing upright on
the model's desk tops. They are clickable: a hover rings a card, a click selects the
product and zooms the camera onto it, the other card dims, and the menu
follows the tree (the Lobby offers both desks and Help; once a desk is chosen
the other desk leaves the menu and only that desk's cards join it).

The overlay is real Flutter: the head-up bar with the Loon8 wordmark, the
hero (the illustrated coin, the market tagline in the brand face, the
walking guidance and the market line), the room panel, the place chips, the
touch walk controls, the concierge and the text guide, with semantics for
screen readers. The whole bank is also written out in the guide, reachable
from "Read as text".

## What the hall is built from

- The hall model (`assets/models/bank.glb`) with its photographed textures
  (`assets/banktex/`), bound by material name and tiled where the UVs run
  past one; the third-party brand panels are redrawn with the Loon8 mark.
- The lighting: the daylight environment (`assets/env/outside.jpg`), a
  hemisphere fill, a shadow-casting key sun and its back light, five ceiling
  area lights, a restrained exponential fog.
- The finishing pass: ambient occlusion, bloom and SMAA, with ACES tone
  mapping and the same exposure.
- The smoothing: creased normals at 60 degrees on the chairs, chrome, glass,
  joinery and walls, recomputed here from the model's own vertices.
- The walk: the same floor-plane controller, eye height, field of view,
  easing, collision grid and per-station camera poses (including the
  walk-back fix that restores standing height and the wide field of view).
- The menu tree, the guide copy, the concierge's intent map and word-overlap
  fallback, and the market data substitution.

## Places in the bank

| Place | What it shows |
|---|---|
| Lobby | The futuristic branch interior: the circular reception island, the teal feature screen, shell chairs and the hex-tiled floor |
| Personal Banking | The east desk in the south bay: the model's consultation desk with the Earn and Equity cards on its top and the desk's name on the wall behind it |
| Business Banking | The west desk in the south bay: the model's consultation desk with the Business Earn card on its top and the desk's name on the wall behind it |
| Earn | The Earn card on the Personal desk: violet-to-cyan face, the Loon8 wordmark, the chip, the masked number and expiry |
| Equity | The Equity card beside it: sunset coral to warm magenta |
| Business Earn | The Business Earn card on the Business desk: brushed silver with dark ink |
| Help | The reception island: the frequently asked questions, and where to reach a person |
| Open an account | The exit into the customer app |

## Build and run

```
make pub-get      # flutter pub get
make analyze      # flutter analyze
make test         # unit and widget tests
make check        # analyze, then test
make web          # build the web bundle into build/web
make run-web      # serve build/web locally
make android      # build the debug APK
make run-android  # run on the connected Android device, or the first emulator
make install-android  # install the debug APK on the device and open it
make brand        # re-render the Loon8 platform icons from the bundled mark
```

Market data is deployment data, never source: pass `LOON8_MARKETS` (a JSON
list of `{ code, name, currency, tagline, disclosures }`), `LOON8_MARKET`,
`LOON8_APP_URL` and `LOON8_APP_STORE_URL` to the build.

```
LOON8_MARKETS='[{"code":"CA","name":"Canada","currency":"CAD","tagline":"Watch Your Loonie Rise","disclosures":"Loon8 is a demonstration bank."}]' \
LOON8_MARKET=ca make web
```

Native targets render through Flutter GPU (enabled in each platform runner
and manifest in this repository) and need Flutter 3.47.6+, which is what
`flutter_scene` requires. The web target needs no flags: `flutter_scene` ships
its own WebGL2 backend.

`make run-android` and `make install-android` need `adb` and an Android SDK:
set `ANDROID_HOME` (or have `adb` on `PATH`). When no device is connected
they launch the first available emulator with the host GPU, wait for Android
to boot, and then run or install. The package is `dev.loon8.loon8_3d` and the
launcher label is `Loon8 3D`.

The emulator must draw through the host GPU: the software modes (swiftshader,
swangle, guest) crash the emulator when Flutter GPU starts rendering. Set
`LOON8_EMULATOR_GPU` to override the mode (`host`, `swiftshader_indirect`,
`swangle_indirect`, `guest`, `auto`, `off`). On a headless host with no GPU,
run on a real Android device, or use the web target for a software renderer.

## Layout

```
lib/main.dart        the app: hosts the SceneView, camera, gestures, keys
lib/world.dart       the hall: model load, dressing, lights, post, cards, signs, picking
lib/geometry.dart    procedural geometry: card body, face, focus ring, sign
lib/art.dart         the painted card faces and brand signs
lib/stations.dart    the guide: stations, poses, menu tree, walk grid
lib/walk.dart        the walk controller and pose easing
lib/concierge.dart   the grounded concierge and its intent map
lib/bank.dart        the app controller: stations, walk, menu, concierge
lib/ui.dart          the overlay: HUD, hero, panel, chips, concierge, guide
lib/market.dart      the build-time market data
lib/theme.dart       the palette
assets/models/       the branch interior model (glTF)
assets/banktex/      the model's photographed textures
assets/env/          the daylight environment panorama
assets/fonts/        the brand face and its OFL licence
assets/logos/        the Loon8 logo masters (wordmark, small mark, illustrated coin)
tool/brand_icons.py  renders every platform icon from the mark
tool/android.py      finds the Android device, boots the first emulator when none is running
tool/walk_grid.py    measures the collision grid from the model (Blender)
hook/build.dart      the flutter_scene asset pipeline hook
```

## Licence

Apache-2.0. The Loon8 logos and typeface ship under their own terms beside
them (`assets/fonts/OFL.txt`).
