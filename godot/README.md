# SHOHIN CITY DRIVE — Godot 4

This folder is the main game project. The browser build in `web/` is only a quick preview/map-conversion tool.

## Open in Godot
Open this folder (`godot/`) as a Godot 4 project. The project uses the Mobile renderer.

## City map
Export the Dushanbe OSM model from the browser map scanner as GLB, then place/rename it to:

`godot/assets/dushanbe.glb`

Create the `assets` folder if needed. The main scene automatically loads this GLB when it exists. Until then, a lightweight test street is shown so the driving foundation can be tested.

## Current foundation
- Godot 4 3D main scene
- Follow camera
- Basic acceleration, braking and steering
- Mobile renderer settings
- Automatic GLB city loading

This is an early playable foundation, not the finished racing game. Next stages: touch controls, proper vehicle suspension/physics, road collision, optimized city chunks, traffic, pedestrians, missions, audio and Android export.
