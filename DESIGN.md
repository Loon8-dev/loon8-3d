# loon8-3d design

## 1. What this is

The Loon8 bank as a native Flutter app: a 3D hall rendered with `flutter_scene`
on Flutter GPU, with the guide, menu tree and concierge as real Flutter
widgets over it. It is the native companion of `loon8-app`, the customer app.

## 2. Shape

- **One engine, one app.** `flutter_scene` renders the hall on every target
  (Impeller + Flutter GPU on native, its WebGL2 backend on web). The overlay
  in `lib/ui.dart` is real Flutter: the room panel and the chips are widgets
  with semantics, not HTML.
- **The hall is the model.** The branch interior is a glTF model whose
  materials arrive named; the photographed textures are bound by material
  name and tiled where the UVs run past one. Everything the visitor walks
  around is the model's own: the island, the desks, the chairs, the walls,
  the plants and the screens. The app adds only the product cards and the
  two wall signs.
- **Two desks in the south bays.** East: Personal Banking (Earn, Equity).
  West: Business Banking (Business Earn). Each is the model's consultation
  desk (a white counter with a monitor and keyboard on top); the desk's
  name is a wall sign behind it on the south wall. The centre bay is the
  entrance corridor.
- **The cards.** Each desk carries its product cards, upright and leaning
  back 8 degrees, 2x life size, painted with the public site's design: the
  ISO 1.586 shape, the 150-degree gradient (violet to cyan for Earn, coral to
  magenta for Equity, brushed silver for Business Earn), the sheen, the
  Loon8 wordmark, the product name, the chip, the masked number and expiry.
- **Focus and pick.** A hover rings the card under the pointer and the
  cursor becomes a click. A click (a press that does not turn the gaze) picks
  the product: the camera zooms (field of view 20 degrees at seat height), the
  focused card keeps its ring and the others dim to 45%. Walking, dragging,
  the turn keys or the wheel leave the zoom and restore the standing eye
  (1.62 m) and the wide field of view (58 degrees).
- **The menu is the tree.** The Lobby at the root, the two desks and Help
  under it, each desk's cards under the desk. The Lobby offers both desks
  and Help; once a desk is chosen the other desk leaves the menu and only
  that desk's cards join it. Walking near a desk selects the desk, never a
  card.
- **Walking.** A floor-plane controller with yaw, pitch, eye height and
  field of view, eased toward the target pose. The collision grid is measured
  from the model's own triangles with the desks and the kept chairs stamped
  in. Drag turns the gaze; the wheel or W/S steps; A/D turns; touch devices
  get hold-to-walk buttons. A chip or a concierge answer sets the pose and
  the room panel opens when the walk settles.
- **The guide is the source of truth.** Every station is a record in
  `lib/stations.dart` with its copy, its facts and its camera pose. The room
  panel is built from the record; the guide lists the same records; the
  concierge answers from the same text and cites the station it read.
- **Realism.** The model's textures are photographed maps. The image-based
  lighting is a real photographed daylight panorama. The lighting adds a
  hemisphere fill, a shadow-casting key sun and its back light, five ceiling
  area lights, a restrained exponential fog. The scene finishes with ambient
  occlusion, bloom and SMAA under ACES tone mapping. Creased normals at 60
  degrees smooth the chairs, chrome, glass, joinery and walls.
- **Reduced motion.** With the platform's reduced-motion setting on, the
  pose snaps instead of easing and the scene renders on demand.

## 3. Constraints

- **Same origin only.** The model, textures, environment, logo and font ship
  in the bundle. Nothing is fetched at runtime.
- **The content is never only in the 3D view.** Every claim the hall shows is
  a record in the guide and appears in the room panel and the text guide.
- **The guide is not the customer's bank.** The app shows the product; it
  does not open accounts, hold credentials or move money. "Open an account"
  and "Sign in" leave for the customer app (`LOON8_APP_URL`).
- **Market data is data.** The tagline, market name, currency and disclosures
  come from the build's market records; the source carries no currency phrase.

## 4. The concierge

A grounded guide, not a general assistant: it answers from the guide's own
text (a short intent map, then a word-overlap fallback), cites the room it
read and walks the camera there. It never computes a limit: a question about
"my limit" says the figure comes from today's letter in the app.

## 5. Markets and pages

The hero is the illustrated coin (`assets/logos/loon8-logo-big.svg`) over the
market tagline set in the brand face, then the walking guidance and the market
line. The market record sets the tagline, the market line and the disclosures;
an empty tagline falls back to the brand name. The app has no page routing of
its own: "Open an account" and "Sign in" hand off to the customer app.

On a narrow screen (under 600 px) the head-up bar drops the wordmark, as the
public site hides its links, and sets the three actions densely in one row;
the hero lowers its top inset, sizes the coin and tagline down, and the
guidance names the touch walk button instead of the keyboard.

## 6. What is deliberately absent

- No backend calls, no analytics, no tracking, no account creation.
- No external model call: the concierge is local and deterministic.
- No bundled web engine: `flutter_scene` is the 3D dependency.
