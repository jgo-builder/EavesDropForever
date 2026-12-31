# Preview renders

This folder is not part of the shipped addon. `run.sh` loads EavesDrop Forever against the offline stub, reads the live frame layout, and writes PNG previews.

```sh
sh tools/preview/run.sh
```

Each image is a preview render, not an in-game screenshot. The corner tag on every PNG says so. Output goes to `docs/screenshots/` unless another folder is passed as the first argument.

The dump records frame size, points, shown state, font strings, and theme colours from the addon itself. Sample data is filled in by `dump.lua`. After a version bump, run the script again and replace the PNGs.
