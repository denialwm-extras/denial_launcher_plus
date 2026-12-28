# Launcher+ for Denial

A new app launcher for [Denial](https://github.com/denialwm/denial), from
[Licorice Plugins](https://github.com/licorice-plugins).

Launcher+ takes the place of Denial's standard launcher. It shows your apps in
two styles, and one key switches between them:

- **App grid**: big icons in the middle of the screen, with tabs, favorites,
  recent apps and categories.
- **Rofi**: a short list under a search field, good for typing.

The gear in the search bar opens the settings. Changes show up right away.

## Screenshots

<p align="center">
  <img src="docs/screenshots/app-grid.png" width="80%" alt="The App grid: search bar, settings gear, tabs and suggested apps">
</p>

A real capture of the top of the App grid.

## Install

Open a terminal while Denial is running and paste this line. It swaps the
standard launcher for Launcher+:

```sh
denial-plugins remove denial_launcher && denial-plugins add https://github.com/licorice-plugins/licorice_launcher_plus.git && denial-plugins apply
```

Denial can only use one launcher at a time, so the line removes the standard
one first.

To go back to how things were before:

```sh
denial-plugins undo
```

If you ever run `denial-plugins defaults`, Denial turns its standard launcher
back on. With two launchers on, `denial-plugins apply` stops and changes
nothing. To fix it, run the install line again. To keep the standard launcher
instead, run
`denial-plugins remove licorice_launcher_plus && denial-plugins apply`.

### If you had it as `denial_launcher_plus`

The package was renamed, so Denial sees a new plugin. Swap the two in one go;
your settings and shortcuts are kept:

```sh
denial-plugins remove denial_launcher_plus && denial-plugins add https://github.com/licorice-plugins/licorice_launcher_plus.git && denial-plugins apply
```

## Keyboard

| Key | What it does |
| --- | --- |
| Type | Search for an app |
| Arrows, Tab, Shift+Tab | Move the selection |
| Ctrl+N, Ctrl+P | Next or previous row |
| Home, End | First or last app (in the App grid) |
| Page Up, Page Down | Jump a page |
| Enter | Open the selected app |
| Menu key, Shift+F10 or right click | Open the app menu |
| Esc | Close the menu or settings, clear the search, or close Launcher+ |
| Ctrl+M | Switch between App grid and Rofi |
| Ctrl+D | Add the selected app to favorites, or remove it |
| Ctrl+Shift+arrows | Move the selected favorite |
| Ctrl+, | Open or close the settings |

The app menu lets you open an app, add it to favorites or remove it, and hide
it from Launcher+. If you delete the Favorites tab, the menu offers
**Restore Favorites** to bring it back.

## Settings

The settings have five sections. Each one has a **Reset** button, and
**Undo** brings back what you just changed. Everything scrolls, so you can
reach every option even when the launcher is small.

- **Layout:** App grid or Rofi, where the launcher appears on screen, its size,
  columns, icon size, and whether to show favorites, recent apps and
  categories.
- **Look:** light or dark theme, how see-through the background is, the
  highlight color, text size and spacing. Blur and rounded corners come from
  Denial's own settings.
- **Motion:** how Launcher+ opens and closes, icon effects, and animation
  speed. **Reduce motion** turns animations off.
- **Favorites:** add, remove and reorder your favorite apps by dragging or
  with the arrow keys.
- **Behavior:** what search looks at, results from other plugins, hidden apps,
  and the power buttons (lock, log out, sleep, restart, shut down). Power
  buttons always ask before doing anything that closes your apps.

## Super key

The Super key opens and closes Launcher+, just like the standard launcher. You
don't need to change any shortcut.

## Good to know

- Launcher+ always closes after it opens an app. That's how Denial works.
- The **Rise to center** position uses a full-screen area of up to 1400×1200.
  On bigger screens, choose **Bottom** if you see a band around it.
- Some ideas came from [AppGrid](https://appgrid.xarbit.dev/docs/) and
  [rofi](https://github.com/davatorium/rofi). No code or images were copied.

## For developers

Test in a separate copy, not in the Denial session you're using:

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze --fatal-infos
flutter test
```

A `pubspec_overrides.yaml` file (not in the repository) can point
`denial_sdk` and `denial_flutter_sdk` to a local Denial build.

- `lib/src/model/`: search, favorites, tabs, sizes and animation timing.
- `lib/src/options.dart`: the saved settings.
- `lib/src/placement.dart`: where the launcher sits on screen.
- `lib/src/strings.dart`: UI text.
- `lib/src/launcher_plus.dart` and the files next to it: what you see.

## Trademarks

Licorice Plugins is not affiliated with the Denial project. Denial™ and the
Denial logo are trademarks of Doctor Logix. See the
[trademark policy](https://github.com/denialwm/denial/blob/main/TRADEMARKS.md).

## License

GPL-3.0-only. See [LICENSE](LICENSE).
