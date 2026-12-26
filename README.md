# Desk Hooks

Make a 3D-printable hook that clamps over the edge of a table, for hanging a backpack or a bag. Set the table
thickness and the size of the hook with sliders, watch the 3D preview, and download the STL.

The hook is shaped for a heavy bag: the spine and the U-shaped hook, which carry the weight, are 1.5 times the
thickness, a brace ties the bottom arm to the spine, and the clamp's inside corners have round reliefs instead of
sharp corners, where a crack would start. The edges are chamfered. It prints lying flat, so it bends along its layers. Everything runs in the
browser: the hook is written in Swift with [Cadova](https://cadova.org) and compiled to WebAssembly, so there is no
server and nothing is uploaded.

## Layout

| Path | What it is |
|---|---|
| `Web/index.html` | The page: 3D preview and the sliders, which come from the model's own parameters |
| `Sources/Hook` | The hook model (Cadova, Swift) |
| `Sources/Customizer` | Exposes the model and its settings to the page |
| `Scripts/build-site.sh` | Builds the static site into `Site/` |
| `Scripts/playground-source.sh` | Writes the hook as one Swift file, for the [Cadova Playground](https://playground.cadova.org) |
| `Scripts/finish-site.sh` | Adds our page to a built customizer (run by `build-site.sh` and the publish workflow) |
| `.github/workflows/publish.yml` | Builds, tests and publishes the site to GitHub Pages on every push to `main` |

## Build and run

The model is compiled to WebAssembly, which needs the Swift 6.4.0 toolchain from swift.org (the Swift that comes with
Xcode cannot do it). See the Cadova documentation, "Publishing a Web Customizer".

```
./Scripts/build-site.sh
python3 -m http.server --directory Site 8020
```

Then open http://localhost:8020. Serve it over HTTP: opening the file directly does not work.

## Test

```
swift test      # the hook model
npm install     # once, for the page tests
npm test        # the page in a simulated browser, wired to the real model
```

The page tests need the built site and are skipped without it.

## Printing

Print the hook lying flat, as it is in the file, so the layer lines run along the hook. No supports are needed. PETG
bends a little under load instead of snapping, which suits a hook; PLA works for lighter bags. Use 4 or more walls.

## Licence

MIT, see `LICENSE`. The built site includes `licenses.html` with the licences of Cadova and what it is built from.
