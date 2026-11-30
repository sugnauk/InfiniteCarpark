# Motorway Tycoon

Open `project.godot` in Godot 4 and run the main scene. Hold Space or press and hold the roadside control to spin. Construction lets you place road tiles, four-bay parking modules and shops, rotate frontage, inspect connections, upgrade the pumps and buy the neighbouring field. Settings includes key rebinding, toggle input, and reduced motion.

Two adjacent 16 × 16 plots share a road network. Abandoned vehicles occupy one bay each. Use the return receipt or construction toolbar to tow them for free. Progress and settings are saved automatically to Godot's `user://` directory.

Cars attracted per minute is the roadside traffic forecast. Drivers can make several purchases in one visit or leave without buying. Completed sales go into two payouts per active minute, at 30 and 60 seconds. The payout timer, actual arrivals and pending revenue are saved across sessions. Offline receipts add up separate whole sales at reduced traffic productivity.

## Run the acceptance checks

Use a fresh data directory so the tests neither read nor replace your game save.

```sh
test_data=$(mktemp -d)
XDG_DATA_HOME="$test_data" godot --headless --path . --script tests/acceptance.gd
```

## Export for the browser

Install the export templates matching your Godot editor version. The **Web** preset uses the Compatibility renderer and single-threaded templates.

```sh
mkdir -p build/web
godot --headless --path . --export-release Web build/web/index.html
python3 -m http.server 8765 --bind 127.0.0.1 --directory build/web
```

## GitHub Pages

In the repository's **Settings → Pages**, set **Build and deployment → Source** to **GitHub Actions**. Run **Godot Web** from the **Actions** tab, or push to `main` after enabling Pages. The deployment job reports the live URL. Pull requests run the same checks and produce a downloadable Web build.

The workflow pins Godot and its export templates to 4.7.2 and verifies both release files before use. Keep all exported files together when hosting under a project subpath. Browser saves are local to the published site's origin and browser profile.

## Mobile controls

A narrow window switches to the portrait layout. Use **Station** to trade and hold the sign, **Build** for shops and road work, and **Manage** for access and towing. In Build, select a tool, tap a grid square to preview it, then tap **Confirm**. Use **View field** to switch plots and **Zoom in** to inspect eight tiles around the selected square. Rotating between portrait and landscape clears the current hold and unconfirmed placement.

## Progression and balance

Open [the expansion roadmap](docs/progression-roadmap.md) for the complete design coverage, architecture decisions, staged implementation and current changelog. Open **Manage** in the game to preview sign, billboard, campaign and recovery investments. Select the same investment again to confirm the displayed price.

Run the deterministic balance comparison with:

```sh
godot --headless --script tests/progression_simulation.gd
```

The map fills the game window, and **Settings → Full screen** can request browser or native fullscreen. In construction, use the plot arrows and **More builds** to access additional businesses and landmarks. Select any reserved landmark plot to fund its next phase. **Manage → Portfolio** holds corporate and freight milestones, and **Vehicle collection** records special traffic.

The developed-world regression and stress fixture uses a separate data directory:

```sh
empire_data=$(mktemp -d)
XDG_DATA_HOME="$empire_data" godot --headless --script tests/empire.gd
```

## Release version

Update `application/config/version` in `project.godot` when cutting a release. The title screen and station settings display this value. The station save schema is versioned separately.

## Controls in v0.4.0

Hold the roadside spinner or sign button and drag to steer. Trace a circle in either direction to roll the sign at your pace. Swipe sideways for a sweep or up for a high lift. A still hold or the assigned key runs the four-trick routine. With toggle controls, drag to steer and tap to stop.

In Build, open the shop to browse, filter or search the full catalogue. Select a build, pick a map tile, and confirm placement. On desktop, B opens the shop, R rotates a footprint, Enter confirms a valid placement and Escape cancels or closes the current overlay. Manage contains the full business ledger.

The [interface playbook](docs/interface-research.md) records the research and implemented improvement list.

## Playability in v0.5.0

Swipe or pinch the station map, or middle-drag and use the wheel on desktop. **Focus station** resets the view. Use **Follow visitor** to track a sign-led arrival. **Compare investments** explains the first shop, pump and parking choices, and the shop can pin a specific build. Settings has independent ambience and effects levels. See the [playability checklist](docs/playability-pass.md) for all twelve improvements.
