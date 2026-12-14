{
  self,
  pkgs,
}: let
  inherit (pkgs) lib;
  evaluate = module:
    (lib.evalModules {
      specialArgs = {inherit pkgs;};
      modules = [
        self.homeModules.default
        {
          # Stand in for the Home Manager options the module writes.
          _module.freeformType = lib.types.lazyAttrsOf lib.types.raw;
        }
        module
      ];
    }).config;
  settings = config: config.xdg.configFile."qs-dock/config.json".text;
  defaults = builtins.fromJSON (settings (evaluate {programs.qs-dock.enable = true;}));
  styled = evaluate {
    lib.stylix.colors.withHashtag = lib.genAttrs (map (n: "base0${lib.toHexString n}") (lib.range 0 15)) (_: "#123456");
    programs.qs-dock = {
      enable = true;
      stylix.enable = true;
      colors.base05 = "#abcdef";
    };
  };
  styledColors = (builtins.fromJSON (settings styled)).colors;
  configured = evaluate {
    programs.qs-dock = {
      enable = true;
      colors.base0D = "aabbcc";
      opacity = 0.8;
      cornerRadius = 16;
      borderColor = "#bada55";
      borderOpacity = 0.4;
      font.size = 17;
      autoHide = true;
      animationEasing = "bouncy";
      pinnedApps = ["kitty"];
      hiddenApps = ["firefox.desktop"];
    };
  };
in {
  home-manager = assert defaults.opacity == 0.8 && defaults.borderOpacity == 0.2 && !(defaults ? pinnedApps);
  assert defaults.hideDelayMs == 0;
  assert styledColors.base00 == "#123456" && styledColors.base05 == "#abcdef";
    pkgs.runCommand "qs-dock-home-manager" {nativeBuildInputs = [pkgs.quickshell];} ''
      export HOME="$TMPDIR/home" XDG_RUNTIME_DIR="$TMPDIR/runtime"
      export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software LC_ALL=C.UTF-8
      export FONTCONFIG_FILE=${pkgs.makeFontsConf {fontDirectories = [pkgs.inter];}}
      mkdir -p "$HOME/.config/"{qs-dock,stylix} "$XDG_RUNTIME_DIR"
      chmod 700 "$XDG_RUNTIME_DIR"
      ln -s ${pkgs.writeText "config.json" (settings configured)} "$HOME/.config/qs-dock/config.json"
      echo '{"base00":"0b0b1b","base05":"e4e4e8","base0D":"ffffff"}' > "$HOME/.config/stylix/palette.json"
      mkdir probe
      cp ${../ConfigService.qml} probe/ConfigService.qml
      cp ${../ThemeService.qml} probe/ThemeService.qml
      cat > probe/shell.qml <<'QML'
      import QtQuick
      import Quickshell
      ShellRoot {
          Component.onCompleted: {
              ConfigService.unpinById("kitty");
              ConfigService.pinDesktopApp("firefox");
              ConfigService.hideApp({ appId: "kitty", name: "Kitty" });
          }
          Timer {
              running: ThemeService.dockBg.toString() === "#cc0b0b1b"
                  && ThemeService.dockBorder.toString() === "#66bada55"
                  && ThemeService.textPrimary.toString() === "#e4e4e8"
                  && ThemeService.accent.toString() === "#aabbcc"
              interval: 50
              onTriggered: {
                  if (ConfigService.pinnedApps.length === 1 && ConfigService.pinnedApps[0].id === "kitty"
                      && ConfigService.isAppHidden("Firefox") && ConfigService.isAppHidden("kitty")
                      && ConfigService.locallyHidden.length === 1
                      && ConfigService.cornerRadius === 16 && ThemeService.fontSize === 17
                      && ConfigService.animationEasing === "bouncy" && ConfigService.springZeta < 1
                      && ConfigService.autoHide && !ConfigService.hideWhenOccupied)
                      console.log("dock checks passed");
                  Qt.quit();
              }
          }
      }
      QML
      timeout 10 qs -p probe 2>&1 | tee log
      grep -q 'dock checks passed' log
      test -L "$HOME/.config/qs-dock/config.json"
      test ! -e "$HOME/.local/state/qs-dock/pins.json"
      grep -q '"id":"kitty"' "$HOME/.local/state/qs-dock/hidden-apps.json"
      touch "$out"
    '';
}
