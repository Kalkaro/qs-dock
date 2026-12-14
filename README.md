# QS Dock

A macOS-style dock for Hyprland, written in Quickshell and Qt Quick. It supports magnification, launch animations, running indicators, window switching, a Downloads stack and Trash. Configure it through Home Manager or JSON. There is no settings window.

## Home Manager

Add the input to your flake.

```nix
inputs.qs-dock = {
  url = "github:Kalkaro/qs-dock";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

Import the module in your Home Manager configuration. Both `homeModules.default` and `homeManagerModules.default` work.

```nix
imports = [ inputs.qs-dock.homeModules.default ];

programs.qs-dock = {
  enable = true;
  opacity = 0.8;
  cornerRadius = 16;
  borderColor = "#cdd6f4";
  borderOpacity = 0.2;
  colors.base0D = "#89b4fa";
  iconSize = 48;
  pinnedApps = [ "zen-beta" "kitty" "org.gnome.Nautilus" ];
};
```

To share an existing `aial` theme, use the same options directly in a Home Manager module that receives `config`.

```nix
programs.qs-dock = {
  enable = true;
  inherit (config.programs.aial) opacity borderOpacity cornerRadius colors palette;
  font = { inherit (config.programs.aial.font) family size packages; };
};
```

Home Manager writes `$XDG_CONFIG_HOME/qs-dock/config.json` (normally `~/.config/qs-dock/config.json`). The dock only reads this file. **Before the first switch**, back up any existing unmanaged file at that path. To keep an old pin order, copy its desktop IDs into `pinnedApps`. If you previously created a user service manually, move that unit aside before enabling the Home Manager service.

The service starts with `hyprland-session.target` by default. Set `autostart = false;` or `service.enable = false;` if you start the dock yourself.

## Colors and appearance

The dock, app menu and Downloads popup share the background, border and font. Colors accept six hex digits with or without a leading `#`.

| Option | Default | Effect |
| --- | --- | --- |
| `opacity` | `0.8` | Background alpha from 0 to 1. Icons and text keep their opacity. |
| `borderColor` | `null` | Override the palette border independently of text. |
| `borderOpacity` | `0.2` | Border alpha from 0 to 1. Zero also hides the glass rim. |
| `borderWidth` | `1` | Border width in pixels, from 0 to 4. |
| `cornerRadius` | `22` | Corner radius in pixels, from 0 to 40. |
| `font.family`, `font.size` | Inter, 15 px | Menu text and tooltip typography. Install extra fonts with `font.packages`. |
| `namespace` | `"qs-dock"` | Wayland layer name. Menus append `-menu`. |

The default `themeMode = "auto"` watches `$XDG_CONFIG_HOME/stylix/palette.json`. Set `palette` to another Base16 JSON path to watch it instead. Without a palette, the dock falls back to `$XDG_CACHE_HOME/wal/colors.json` and then built-in colors. Choose `"pywal"` to skip the Base16 file or `"custom"` to skip both files.

Set `stylix.enable = true;` under `programs.qs-dock` to take colors from the Stylix Home Manager module at evaluation time. Individual `colors` overrides always win. The module accepts `base00` through `base0F`. The dock uses the following roles.

| Color | Role |
| --- | --- |
| `base00` | Background |
| `base02` | Menu hover |
| `base04` | Secondary labels |
| `base05` | Text and default border |
| `base08` | Urgent indicators and destructive actions |
| `base0D` | Active indicator and accents |

## Apps and behavior

Leave `pinnedApps` unset to pin or unpin apps from their context menus and drag to reorder. The dock stores these changes in `$XDG_STATE_HOME/qs-dock/pins.json` (normally `~/.local/state/qs-dock/pins.json`). A declared list fixes the order and disables those controls. Use `[]` for no pins. Custom launchers can appear alongside desktop IDs.

```nix
programs.qs-dock.pinnedApps = [
  "kitty"
  { id = "files"; name = "Files"; exec = "xdg-open ~"; icon = "folder"; }
];
```

Right-click an app and choose **Hide from Dock** to hide its icon while keeping its windows open and its pin intact. Right-click the dock background or a separator and choose **Show** beside the app name to restore it. These choices persist in `$XDG_STATE_HOME/qs-dock/hidden-apps.json`.

You can also set `programs.qs-dock.hiddenApps = [ "firefox" "org.gnome.Nautilus" ];` or use `"hiddenApps": ["firefox", "org.gnome.Nautilus"]` in JSON. Entries match desktop IDs, custom launcher IDs or the window class for apps without a desktop entry. Remove an entry from this list to undo a configured exclusion.

- Choose which items appear with `showOnlyPinned`, `showRunningUnpinned`, `showSeparator`, `showDownloads` and `showTrash`.
- Adjust layout with `iconSize`, `iconSpacing` and `bottomMargin`. Tune motion with `magnificationScale`, `magnificationRadius` and `animationSpeed`. Set `animationEasing` to `"smooth"` (default), `"snappy"`, `"bouncy"` or `"gentle"`.
- Toggle individual effects with `enableMagnification`, `enableLaunchBounce`, `enableTooltips`, `enableRunningIndicators` and `enableGlassHighlight`.
- The dock starts hidden when edge reveal is enabled. Move the pointer to the bottom center of the screen to show it.
- The dock hides on occupied workspaces by default. For overlap-only hiding, set `hideWhenOccupied = false;` and `smartHide = true;`. For an always-visible dock from startup, set `hideWhenOccupied = false;` and `revealOnEdge = false;` and optionally `reserveSpace = true;`.
- Set `autoHide`, `revealOnEdge`, `showDelayMs`, `hideDelayMs` and `fullscreenBehavior` (`"hide"`, `"below"` or `"overlay"`) to adjust visibility.
- Edge reveal is disabled during fullscreen unless you set `fullscreenBehavior = "overlay";`. A solo Gamescope or Proton window also suppresses edge reveal.
- Choose `monitorMode` from `"primary"`, `"focused"`, `"all"` or `"specific"`. For a specific output set `selectedMonitor` to its name.
- Left-click focuses or launches, middle-click launches another instance, and right-click opens window actions. Set `clickAction = "launch";` to always launch on left-click.

## Standalone use

Run `nix run .` or `quickshell --path . --no-duplicate` from the checkout. The JSON file uses the same keys as the Home Manager options for appearance, apps and behavior. All keys are optional. Older nested `apps`, `appearance` and `behavior` files are still read.

```json
{
  "colors": { "base00": "#181818", "base05": "#eeeeee" },
  "opacity": 0.8,
  "borderOpacity": 0.2,
  "cornerRadius": 16
}
```

The packaged command supports `--show`, `--hide`, `--toggle`, `--reload-theme`, `--status` and `--help`. Use `--reload-theme` to reread the configuration and palettes after replacing a symlink.

## Hyprland blur

Configure blur in the compositor. Match both layer namespaces and keep the alpha threshold below the chosen opacity.

```lua
hl.layer_rule({ match = { namespace = "qs-dock" }, blur = true, no_anim = true, ignore_alpha = 0.15 })
hl.layer_rule({ match = { namespace = "qs-dock-menu" }, blur = true, no_anim = true, ignore_alpha = 0.15 })
```

For classic `hyprland.conf` use the equivalent layer rules.

```ini
layerrule = blur, qs-dock
layerrule = ignorealpha 0.15, qs-dock
layerrule = noanim, qs-dock
layerrule = blur, qs-dock-menu
layerrule = ignorealpha 0.15, qs-dock-menu
layerrule = noanim, qs-dock-menu
```

## Verification

Run `nix flake check` to evaluate the module and exercise its generated JSON in an offscreen Quickshell instance. Run `nix build` to build the package.

Licensed under the [MIT license](LICENSE).
