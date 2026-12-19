# Fresh Hyprland setup (does not reuse the old wayland.windowManager.hyprland
# block that used to live in home.nix):
#   - Hyprland 0.57 only reads ~/.config/hypr/hyprland.lua; the config lives
#     in ./hyprland.lua next to this file, with store paths and stylix colors
#     substituted in via replaceVars placeholder tokens
#   - Quickshell provides the bar and the menu (./quickshell/*.qml)
#   - Keybinds:
#       Super = window scope (J/K cycle, H/L & Arrows directional),
#       Super+Ctrl = monitor scope, Super+Alt = workspace scope,
#       +Shift moves the focused window in all three scopes,
#       Super+V toggles floating, Super+M/Shift+M minimize/restore,
#       Super+F/Shift+F fullscreen/maximize, Super+Y toggles workspace layout
#       (dwindle / scrolling; `hypr-layout-default` sets the default)
{
  config,
  pkgs,
  ...
}:
let
  accent = config.lib.stylix.colors.base0D;
  inactive = config.lib.stylix.colors.base03;

  # Bump nixpkgs' hyprshell 4.10.9 -> 4.10.11 for commit 2aef1d3, which fixes
  # fast Alt/Super+Tab taps leaving the switcher stuck open when the modifier
  # is released before Tab, plus click-to-focus in switch mode.
  hyprshell = pkgs.hyprshell.overrideAttrs (old: rec {
    version = "4.10.11";
    src = pkgs.fetchFromGitHub {
      owner = "H3rmt";
      repo = "hyprshell";
      tag = "v${version}";
      hash = "sha256-2asfSD4QgPOx28VCRCLhh65NQ+++RDc4T9v3v6DI5oY=";
    };
    cargoDeps = pkgs.rustPlatform.fetchCargoVendor {
      inherit src;
      name = "${old.pname}-${version}";
      hash = "sha256-zmnZsZJSLy3mxuf9dMVP5uDxV0sFkkBCYKuumCFqtJc=";
    };
  });
in
{
  home.packages =
    (with pkgs; [
      quickshell
      libqalculate # qalc, used by the menu calculator
      hyprshot
      wl-clipboard # wl-copy, used to copy calculator results
      # Show or set the layout of workspaces without one of their own
      (writeShellScriptBin "hypr-layout-default" ''
        case "''${1:-}" in
          "")
            mode=$(sed -n 's/.*"default":"\([a-z]*\)".*/\1/p' "''${XDG_STATE_HOME:-$HOME/.local/state}/hypr/layouts.json" 2>/dev/null)
            echo "''${mode:-dwindle}"
            ;;
          dwindle | scrolling)
            ${pkgs.hyprland}/bin/hyprctl eval "SetDefaultLayout(\"$1\")" >/dev/null
            ;;
          *)
            echo "usage: hypr-layout-default [dwindle|scrolling]" >&2
            exit 1
            ;;
        esac
      '')
    ])
    ++ [
      hyprshell # Super+Tab window switcher daemon (4.10.11)
    ];

  xdg.configFile."hypr/hyprland.lua".source = pkgs.replaceVars ./hyprland.lua {
    kitty = "${pkgs.kitty}/bin/kitty";
    firefox = "${pkgs.firefox}/bin/firefox";
    yazi = "${pkgs.yazi}/bin/yazi";
    hyprlock = "${pkgs.hyprlock}/bin/hyprlock";
    quickshell = "${pkgs.quickshell}/bin/qs";
    hyprshell = "${hyprshell}/bin/hyprshell";
    hyprshot = "${pkgs.hyprshot}/bin/hyprshot";
    awwwDaemon = "${pkgs.awww}/bin/awww-daemon";
    dunst = "${pkgs.dunst}/bin/dunst";
    wayvnc = "${pkgs.wayvnc}/bin/wayvnc";
    hyprctl = "${pkgs.hyprland}/bin/hyprctl";
    inherit accent inactive;
    cursorName = config.home.pointerCursor.name;
    cursorSize = toString config.home.pointerCursor.size;
  };

  # Quickshell theme; accent comes from stylix (waybar used @base0D the same way).
  xdg.configFile."quickshell/Theme.qml".text = ''
    import QtQuick

    QtObject {
        readonly property color bg: "#000000"
        readonly property color fg: "#ffffff"
        readonly property color dim: "#888888"
        readonly property color border: "#323232"
        readonly property color accent: "#${accent}"
        readonly property color panelBg: "#0a0a0a"
        readonly property color hoverBg: "#1a1a1a"
        readonly property string fontFamily: "Berkeley Mono Variable"
        readonly property int fontSize: 14
        readonly property int smallSize: 11
    }
  '';

  xdg.configFile."quickshell/shell.qml".source = ./quickshell/shell.qml;
  xdg.configFile."quickshell/Bar.qml".source = ./quickshell/Bar.qml;
  xdg.configFile."quickshell/Menu.qml".source = ./quickshell/Menu.qml;
  xdg.configFile."quickshell/ControlCenter.qml".source = ./quickshell/ControlCenter.qml;
  xdg.configFile."quickshell/WifiPanel.qml".source = ./quickshell/WifiPanel.qml;
  xdg.configFile."quickshell/SoundPanel.qml".source = ./quickshell/SoundPanel.qml;
  xdg.configFile."quickshell/PowerPanel.qml".source = ./quickshell/PowerPanel.qml;
  xdg.configFile."quickshell/BluetoothPanel.qml".source = ./quickshell/BluetoothPanel.qml;
  xdg.configFile."quickshell/KeysPanel.qml".source = ./quickshell/KeysPanel.qml;
  xdg.configFile."quickshell/VolumeSlider.qml".source = ./quickshell/VolumeSlider.qml;

  xdg.configFile."hyprshell/config.ron".source = ./hyprshell/config.ron;

  # Hyprshell theme, matching the bar (black, square, stylix accent).
  xdg.configFile."hyprshell/styles.css".text = ''
    :root {
        --bg-window-color: rgba(0, 0, 0, 0.95);
        --bg-color: rgba(10, 10, 10, 0.95);
        --bg-color-hover: #1a1a1a;
        --border-color: #323232;
        --border-color-active: #${accent};
        --border-radius: 0px;
        --border-size: 1px;
        --border-style: solid;
    }
  '';

  # Icon theme for Quickshell's icon lookups (bar, launcher, tray).
  gtk = {
    enable = true;
    iconTheme = {
      package = pkgs.papirus-icon-theme;
      name = "Papirus-Dark";
    };
  };
}
