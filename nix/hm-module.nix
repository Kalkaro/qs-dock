self: {
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (lib) mkEnableOption mkOption mkIf types literalExpression;
  cfg = config.programs.qs-dock;
  baseNames = map (n: "base0${lib.toHexString n}") (lib.range 0 15);
  stylixPalette = lib.attrByPath ["lib" "stylix" "colors" "withHashtag"] null config;
  colors =
    lib.optionalAttrs (cfg.stylix.enable && stylixPalette != null)
    (lib.genAttrs baseNames (name: stylixPalette.${name}))
    // lib.filterAttrs (_: color: color != null) cfg.colors;

  option = type: default: description: mkOption {inherit type default description;};
  flag = option types.bool;
  integer = min: max: option (types.ints.between min max);
  number = min: max: option (types.numbers.between min max);
  hexColor = types.strMatching "#?[0-9a-fA-F]{6}";
  nonEmpty = types.strMatching ".+";
  customApp = types.submodule {
    options = {
      type = option (types.enum ["custom"]) "custom" "Custom launcher entry.";
      id = mkOption {
        type = nonEmpty;
        description = "Unique ID of this launcher.";
      };
      exec = mkOption {
        type = nonEmpty;
        description = "Command to launch.";
      };
      name = option types.str "" "Display name, defaulting to the command.";
      icon = option types.str "" "Icon name or absolute file path.";
      wmClass = option types.str "" "Window class used to match running windows.";
    };
  };

  dockOptions = {
    namespace = option nonEmpty "qs-dock" "Wayland layer namespace. Popups use the same name with -menu appended.";
    opacity = number 0 1 0.8 "Opacity of the base00 surface, independent of the icons and text.";
    borderColor = option (types.nullOr hexColor) null "Override the palette border color with a six-digit hex color.";
    borderOpacity = number 0 1 0.2 "Opacity of the border. Zero hides the border and glass rim.";
    cornerRadius = integer 0 40 22 "Surface corner radius in pixels.";
    borderWidth = number 0 4 1 "Border width in pixels.";
    themeMode =
      option (types.enum ["auto" "pywal" "custom"]) "auto"
      "Use a Base16 palette with Pywal fallback, prefer Pywal, or use only explicit colors and built-in defaults.";

    iconSize = integer 28 84 48 "Resting icon size in pixels.";
    iconSpacing = integer 0 24 6 "Space between icons in pixels.";
    bottomMargin = integer 0 48 10 "Gap between the dock and the screen edge in pixels.";
    magnificationScale = number 1 2.2 1.52 "Maximum scale of a hovered icon.";
    magnificationRadius = number 1 5 2.3 "Reach of magnification in icon slots.";
    animationSpeed = number 0.3 2.5 1 "Animation speed multiplier.";
    animationEasing = option (types.enum ["smooth" "snappy" "bouncy" "gentle"]) "smooth" "Easing preset for the dock, icons and menus.";
    enableMagnification = flag true "Magnify icons under the pointer.";
    enableLaunchBounce = flag true "Bounce an icon when launching its application.";
    enableTooltips = flag true "Show the hovered application's name.";
    enableRunningIndicators = flag true "Mark running applications with dots.";
    enableGlassHighlight = flag true "Draw an inner rim and top highlight.";

    hiddenApps = option (types.listOf nonEmpty) [] "Desktop IDs, custom launcher IDs or unmatched window classes to hide from the dock.";
    showOnlyPinned = flag false "Hide running applications that are not pinned.";
    showRunningUnpinned = flag (!cfg.showOnlyPinned) "Show unpinned running applications unless showOnlyPinned is set.";
    showSeparator = flag true "Separate pinned applications from other running applications.";
    showDownloads = flag true "Include the Downloads stack.";
    showTrash = flag true "Include Trash.";

    autoHide = flag false "Hide the dock when the pointer leaves it.";
    hideWhenOccupied = flag (!cfg.autoHide) "Hide on occupied workspaces.";
    smartHide = flag false "Hide when a window overlaps the dock.";
    revealOnEdge = flag true "Reveal a hidden dock at the bottom screen edge.";
    showDelayMs = integer 0 1000 110 "Delay in milliseconds before revealing the dock.";
    hideDelayMs = integer 0 2000 0 "Delay in milliseconds before hiding the dock after the pointer leaves.";
    monitorMode = option (types.enum ["primary" "focused" "all" "specific"]) "primary" "Screens hosting the dock.";
    selectedMonitor = option types.str "" "Output name when monitorMode is specific.";
    fullscreenBehavior = option (types.enum ["hide" "below" "overlay"]) "hide" "Dock behavior around fullscreen windows.";
    clickAction = option (types.enum ["focus-or-launch" "launch"]) "focus-or-launch" "Action when left-clicking an application.";
    reserveSpace = flag false "Reserve screen space when all automatic hiding modes are disabled.";
  };

  settings =
    lib.getAttrs (builtins.attrNames dockOptions) cfg
    // {
      inherit colors;
      font = {inherit (cfg.font) size;} // lib.optionalAttrs (cfg.font.family != null) {inherit (cfg.font) family;};
    }
    // lib.optionalAttrs (cfg.palette != null) {palette = toString cfg.palette;}
    // lib.optionalAttrs (cfg.pinnedApps != null) {inherit (cfg) pinnedApps;};
in {
  imports = [
    (lib.mkAliasOptionModule ["programs" "qs-dock" "service" "enable"] ["programs" "qs-dock" "autostart"])
  ];

  options.programs.qs-dock =
    dockOptions
    // {
      enable = mkEnableOption "QS Dock, a macOS-style Wayland dock for Hyprland built with Quickshell";

      package = mkOption {
        type = types.package;
        default = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
        defaultText = literalExpression "qs-dock.packages.\${pkgs.stdenv.hostPlatform.system}.default";
        description = "The qs-dock package to install.";
      };

      autostart = flag true "Start qs-dock automatically with hyprland-session.target.";
      colors = mkOption {
        type = types.submodule {
          options =
            lib.genAttrs baseNames (name:
              option (types.nullOr hexColor) null "Override Base16 ${name} with a six-digit hex color.");
        };
        default = {};
        description = "Base16 overrides for the surface (base00), hover (base02), secondary text (base04), text and border (base05), urgent actions (base08) and accent (base0D).";
      };
      stylix.enable = flag false "Fill unset colors from Home Manager's Stylix palette at evaluation time.";
      palette =
        option (types.nullOr (types.either types.path types.str)) null
        "Base16 JSON file to watch at runtime. Defaults to the Stylix palette in the XDG configuration directory.";
      font = {
        family = option (types.nullOr types.str) null "Text font family. Null uses the bundled Inter.";
        size = integer 8 40 15 "Menu text size in pixels. Tooltips and secondary labels scale with it.";
        packages = option (types.listOf types.package) [] "Extra fonts to install.";
      };
      pinnedApps = mkOption {
        type = types.nullOr (types.listOf (types.either nonEmpty customApp));
        default = null;
        example = ["org.gnome.Nautilus" "kitty" "firefox"];
        description = "Ordered desktop IDs or custom launchers. Null keeps interactive pinning and reordering. An empty list pins nothing.";
      };
    };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = !cfg.stylix.enable || stylixPalette != null;
        message = "programs.qs-dock.stylix.enable requires the Stylix Home Manager module and stylix.enable = true.";
      }
    ];
    home.packages = [cfg.package] ++ cfg.font.packages;
    fonts.fontconfig.enable = mkIf (cfg.font.packages != []) (lib.mkDefault true);
    xdg.configFile."qs-dock/config.json".text = builtins.toJSON settings;

    systemd.user.services.qs-dock = mkIf cfg.autostart {
      Unit = {
        Description = "QS Dock (macOS-style Wayland Dock)";
        X-Restart-Triggers = ["${config.xdg.configFile."qs-dock/config.json".source}"];
        PartOf = ["hyprland-session.target"];
        After = ["hyprland-session.target"];
      };

      Service = {
        Type = "simple";
        Environment = ["QSG_USE_SIMPLE_ANIMATION_DRIVER=1"];
        ExecStart = "${cfg.package}/bin/qs-dock";
        Restart = "on-failure";
        RestartSec = 2;
      };

      Install.WantedBy = ["hyprland-session.target"];
    };
  };
}
