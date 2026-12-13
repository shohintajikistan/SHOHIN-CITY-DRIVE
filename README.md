# SHOHIN CITY DRIVE

SHOHIN CITY DRIVE now contains two development tracks: a browser-playable Three.js Manhattan driving preview and the native Unity Android game.

## Browser preview — New York / Manhattan

The first browser prototype is in `web/index.html`.
- Procedurally generated Manhattan-inspired street grid and city blocks
- Central Park green space, river edges, bridge silhouette, and landmark-inspired skyline
- Arcade driving, chase camera, keyboard controls, and mobile touch controls
- Lightweight rendering settings for Android browsers

The browser build is a playable first blockout, **not yet a 1:1 surveyed reconstruction of every New York building or street**. The next stages are to replace approximate blocks with verified OpenStreetMap geometry, improve landmark models, add traffic/pedestrians, and tune driving/collisions.

### Publish the browser preview

The workflow `.github/workflows/manhattan-pages.yml` deploys the `web/` folder to GitHub Pages. In repository Settings → Pages, set the build source to **GitHub Actions** if it is not already enabled. After the workflow succeeds, the public preview will be available at:

https://shohintajikistan.github.io/SHOHIN-CITY-DRIVE/

## Native Android game

The Unity project lives in `UnityProject/`.

### Technology
- Unity 6.3 LTS (pinned editor: 6000.3.28f1)
- C#
- Universal Render Pipeline (URP) 17.3.0
- Unity WheelCollider vehicle physics
- Android ARM64 build target
- GitHub Actions + GameCI for automated APK builds

The Editor build script generates a starter scene: a small procedural city blockout, temporary physics test chassis, WheelColliders, chase camera, speed HUD, and touch controls. The scene has not yet been built or tested in Unity. **The temporary chassis is not a finished realistic car model.**

No APK has been built yet. Unity compilation and on-device testing are still pending.

## Unity build requirements

Unity Personal is free if the account meets Unity's eligibility terms. GameCI requires a valid Unity Personal license and account credentials.

1. On a Windows, macOS, or Linux computer, install Unity Hub and sign in.
2. In Unity Hub → Preferences → Licenses, add a free Personal license and obtain the `.ulf` file.
3. In GitHub repository Settings → Secrets and variables → Actions, add `UNITY_LICENSE`, `UNITY_EMAIL`, and `UNITY_PASSWORD`.
4. Open Actions and manually run **SHOHIN CITY DRIVE - Unity Android Build**. The APK is uploaded as a workflow artifact.

**Phone-only limitation:** the official GameCI Personal-license process requires a license file created through Unity Hub; it cannot reliably be completed solely from Android. Do not send account passwords or license contents in chat.

A successful workflow build is not the same as a tested game. The APK must still be installed and tested on a real Android device.

## Project notes

See [PROJECT_RESEARCH.md](PROJECT_RESEARCH.md) for technical decisions, performance targets, physics, asset licensing, and known limitations.
