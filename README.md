# Motorway Tycoon

Open `project.godot` in Godot 4 and run the main scene. Hold Space or press and hold the roadside control to spin. Construction lets you place road tiles, four-bay parking modules and shops, rotate frontage, inspect connections, upgrade the pumps and buy the neighbouring field. Settings includes key rebinding, toggle input, and reduced motion.

Two adjacent 16 × 16 plots share a road network. Abandoned vehicles occupy one bay each. Use the return receipt or construction toolbar to tow them for free. Progress and settings are saved automatically to Godot's `user://` directory.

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
