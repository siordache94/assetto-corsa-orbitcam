# OrbitCam for Assetto Corsa

**A calm, smooth chase camera for Assetto Corsa, with the feel of the BeamNG.drive orbit camera.**

OrbitCam follows your car the relaxed way BeamNG's camera does: no shake, no snapping. You can orbit it with the mouse or a stick, zoom with the wheel, and it moves out of the way of walls and the ground. It can also keep nearby cars in shot, which makes racing replays and streams look much better.

## Features

- **The BeamNG camera feel.** Relaxed heading, gentle follow, reverse flip and recentering, ported closely from BeamNG.drive.
- **Orbit and zoom.** Right-drag with the mouse, use the gamepad's right stick, or bind keys. The mouse wheel moves the camera, changes the lens, or does a dolly zoom.
- **Speed effects.** Optional wider lens, lower angle and higher aim as you go faster.
- **Smart collisions.** The camera rises over the ground, ducks under ceilings and pulls in smoothly at walls.
- **Group framing.** Keeps nearby cars in the shot with yours, widening the lens before backing off. On your own, it leaves your view alone.
- **Presets.** Chase and helicopter built in, plus as many of your own as you like. Switch them with a key.
- **Replay friendly.** The angle stays with the car while you rewind, scrub or step frames.
- **OBS output.** Send the camera to OBS as its own source.

## Requirements

- Assetto Corsa with Custom Shaders Patch (CSP).
- CSP **0.3.0-preview120 or newer** for mouse control and collisions. On older CSP these features are hidden.
- Content Manager is recommended.

## Install

1. Download `orbitcam-<version>.zip` from [Releases](../../releases), drag it into Content Manager and press install. Or extract it into your Assetto Corsa folder so the `apps` and `extension` folders merge.
2. In Content Manager, go to **Settings → Custom Shaders Patch → Camera: General** and turn on **Allow first chase camera** (or second).
3. In **Camera: Chase**, enable that chase camera and pick **OrbitCam** as its script.
4. Check that **OrbitCam** is enabled under **Content → Miscellaneous → Lua Apps**.

In-game, cycle to the chase camera and open the **OrbitCam** app to tune it.

**Coming from BeamNG Orbit Camera?** OrbitCam can sit next to it. To switch cleanly, delete `apps/lua/beamng-orbit-camera/` and `extension/lua/chaser-camera/beamng-orbit/`, then pick OrbitCam as the chase script. You'll need to set your bindings again.

## Settings

Everything is in one window with eight tabs. Right-click any slider to reset it.

- **Main**: presets and the everyday sliders, grouped as *Where the camera sits* (distance, lens, angle, aim point) and *How it follows* (turns with car, steady at low speed, tilts with hills). **Straighten** puts the camera back behind the car; **Save view** copies your current orbit into the sliders.
- **At speed**: wider lens, look up and higher aim as speed rises.
- **Group**: turns group framing on, sets how many cars and how far away count, and the Hero window that keeps your car placed in the frame.
- **Smoothing**: how quickly the group shot reacts.
- **Obstacles**: what the camera collides with, how it pulls in or rises, and the closest it may get.
- **Streaming**: the OBS source.
- **Controls**: mouse, gamepad, keys, glance and car-switch behaviour.
- **Diagnostics**: off by default; a live graph of the collision solver and a CSV recorder, for tuning.

### Presets

Pick a preset from the **Presets** row and the sliders edit it. **+** makes a new one from the current sliders. Right-click a preset to rename, clone or delete it. **Save** writes the sliders into it, and **Reset** puts the view sliders back. The built-in BeamNG and Helicopter presets are fixed; clone them to make your own version.

Presets are `.ini` files in `Documents/Assetto Corsa/cfg/extension/state/lua`.

### Controls

- **Mouse**: right-drag to orbit. The wheel does a dolly zoom by default; Ctrl + wheel moves the camera and Alt + wheel changes the lens. While dragging, a left-click toggles group framing.
- **Gamepad**: right stick to orbit, and a stick (with an optional hold button) to zoom. It uses the gamepad chosen in AC's controls.
- **Keys**: orbit, tilt, zoom, straighten and next/previous preset can all be bound.
- **Glance**: AC's glance left/right/back works. Hold left + back or right + back for a 45° front view.
- **Keep view when switching cars**: off by default. In replays the view is always kept.

The camera uses its own distance, height and pitch, not AC's chase camera settings, so everything is tuned from one place.

### OBS

Turn on **Streaming → Send camera to OBS** and add the `OrbitCam` source in OBS. When OrbitCam is the active chase camera, OBS gets exactly what you see.

## Uninstall

Content Manager's remove option leaves the camera script behind, so delete both folders by hand:

```text
apps/lua/orbitcam/
extension/lua/chaser-camera/orbitcam/
```

## Support

OrbitCam is free. If you enjoy it, you can support me on [Ko-fi](https://ko-fi.com/bashiordache) or [Patreon](https://www.patreon.com/c/bashiordache). Bugs and ideas go in [Issues](../../issues).

## Credits

- **The BeamNG.drive developers**, for `orbit.lua` and `collision.lua` and the camera this is modelled on. This project wouldn't exist without their work.
- **Brown2Fox**, for the original BeamNG Orbit Camera port that OrbitCam grew out of.

OrbitCam is an independent app, not affiliated with BeamNG GmbH or Kunos Simulazioni. It was built with the help of an LLM, which helped me understand the BeamNG camera scripts.

