# Niri compositor configuration
{ lib, pkgs, ... }:

let
  waylandEnvironment = {
    "NIXOS_OZONE_WL" = "1";
    "ELECTRON_OZONE_PLATFORM_HINT" = "wayland";
    "MOZ_ENABLE_WAYLAND" = "1";
    "QT_QPA_PLATFORM" = "wayland";
    "QT_QPA_PLATFORMTHEME" = "gtk3";
    "SDL_VIDEODRIVER" = "wayland";
    "GDK_BACKEND" = "wayland";
  };

  laptopOutputs = {
    "eDP-1" = {
      mode = {
        width = 1920;
        height = 1200;
        refresh = 60.010;
      };
      scale = 1.0;
      position = {
        x = 0;
        y = 0;
      };
      focus-at-startup = true;
    };
  };

  noctaliaLockOnStartup = pkgs.writeShellScriptBin "noctalia-lock-on-startup" ''
    set -eu

    attempts=120
    attempt=1

    while [ "$attempt" -le "$attempts" ]; do
      if noctalia msg session lock >/dev/null 2>&1; then
        exit 0
      fi

      attempt=$((attempt + 1))
      sleep 0.1
    done

    echo "noctalia-lock-on-startup: Noctalia lock IPC did not become available; ending niri session" >&2

    niri msg action quit --skip-confirmation >/dev/null 2>&1 || true
    systemctl --user stop niri.service >/dev/null 2>&1 || true

    exit 1
  '';

  internalPointerToggle = pkgs.writeShellScriptBin "niri-toggle-internal-pointer" ''
    set -eu

    niri="${lib.getExe pkgs.niri}"
    base="''${XDG_CONFIG_HOME:-$HOME/.config}/niri/config.kdl"
    runtime="''${XDG_RUNTIME_DIR:?Niri session runtime directory required}/niri"
    socket="''${NIRI_SOCKET:?Niri IPC socket required}"
    override="$runtime/''${socket##*/}-internal-pointers.kdl"

    notify() {
      ${pkgs.libnotify}/bin/notify-send "Niri" "$1" >/dev/null 2>&1 || true
    }

    mkdir -p -m 700 "$runtime"
    exec 9>"$override.lock"
    ${pkgs.util-linux}/bin/flock 9

    if [ -f "$override" ]; then
      if "$niri" msg action load-config-file --path "$base"; then
        rm -f -- "$override"
        notify "Internal pointers enabled"
      else
        notify "Could not restore the Niri configuration"
        exit 1
      fi
      exit 0
    fi

    tmp=$(mktemp "$runtime/internal-pointers.XXXXXX")
    trap 'rm -f -- "$tmp"' EXIT
    quoted_base=$(${lib.getExe pkgs.jq} -n --arg path "$base" '$path')
    printf 'include %s\ninput { touchpad { off; }; trackpoint { off; }; }\n' "$quoted_base" > "$tmp"

    if ! "$niri" validate -c "$tmp"; then
      notify "Internal pointer configuration is invalid"
      exit 1
    fi

    mv -- "$tmp" "$override"
    if "$niri" msg action load-config-file --path "$override"; then
      notify "Internal pointers disabled"
    else
      rm -f -- "$override"
      notify "Could not load the internal pointer configuration"
      exit 1
    fi
  '';
in

{
  # Replace the legacy runtime-written file during migration to the overlay.
  xdg.configFile."niri-config".force = true;

  # Niri packages and tools
  home.packages = with pkgs; [
    # === Clipboard (Noctalia launcher) ===
    wtype                     # Types selected clipboard entries into the active window
    cliphist                  # Clipboard history backend used by Noctalia
    # === Screenshots ===
    grim                      # Screenshot tool
    slurp                     # Area selector
    swappy                    # Screenshot editor      

    # === XWayland ===
    xwayland-satellite        # XWayland support for Niri

    # === Internal pointer toggle ===
    internalPointerToggle     # Toggle touchpad + TrackPoint buttons through Niri
  ];
  # Niri compositor configuration using niri-flake settings
  programs.niri = {
    settings = {
      
      
      # === Environment Variables ===
      environment = waylandEnvironment;

      # === Startup Applications ===
      spawn-at-startup = [
        { command = [ "noctalia" ]; }
        { command = [ "${noctaliaLockOnStartup}/bin/noctalia-lock-on-startup" ]; }
        {
          command = [
            "ghostty"
            "--initial-window=false"
            "--quit-after-last-window-closed=false"
          ];
        }
      ];

      # === Monitor Configuration ===
      outputs = laptopOutputs;
      workspaces = {
        A = { };
        B = { };
        C = { };
      };

      # === Input Configuration ===
      input = {
        keyboard = {
          xkb = {
            layout = "de";
          };
        };
        mouse = {
          accel-profile = "flat";
          accel-speed = 0.0;
        };
        touchpad = {
          tap = true;
          natural-scroll = true;
        };
        # Focus follows mouse
        focus-follows-mouse = {
          enable = false;
          max-scroll-amount = "0%";
        };

        # Trackpoint is separate from `mouse` in Niri; defaults use accel-speed 0.2.
        trackpoint = {
          accel-profile = "flat";
          accel-speed = -0.35;
        };
      };

      # === Gestures ===
      # Prevent opening overview by moving cursor to top-left screen corner.
      gestures.hot-corners.enable = false;

      # === Hotkey Overlay ===
      # Don't show the built-in important hotkeys popup at session startup.
      hotkey-overlay.skip-at-startup = true;

      # === Layout Configuration ===
      layout = {
        gaps = 3;

        center-focused-column = "never";
        
        # Preset column widths (cycle with Super+R)
        preset-column-widths = [
          { proportion = 1.0 / 3.0; }
          { proportion = 1.0 / 2.0; }
          { proportion = 2.0 / 3.0; }
        ];
        
        # Default window width
        default-column-width = { proportion = 1.0 / 2.0; };
        
        # Focus ring
        focus-ring = {
          enable = true;
          width = 3;
          active.color = "#fff59b";
          inactive.color = "#21215F";
        };
        
        # Window border
        border = {
          enable = false;
        };


  
        
        
        
      };
      

      # === Cursor ===
      cursor = {
        theme = "catppuccin-mocha-blue-cursors";
        size = 24;
      };

      # === Prefer GTK/GNOME dialogs ===
      prefer-no-csd = true;

      # === Screenshot Path ===
      screenshot-path = "~/Pictures/Screenshots/%Y-%m-%d_%H-%M-%S.png";

      # === Animations ===
      animations = {
        # Enable smooth animations
        slowdown = 1.0;
      };

      # === Window Rules ===
      window-rules = [
        # Picture-in-picture
        {
          matches = [{ title = "Picture-in-Picture"; }];
          open-floating = true;
        }
        # File dialogs
        {
          matches = [{ app-id = "^xdg-desktop-portal-gtk$"; }];
          open-floating = true;
        }
      ];

      # === Keybindings ===
      binds = {
        # === Window Management ===
        "Super+Q".action.close-window = [];
        "Super+F".action.maximize-column = [];
        "Super+T".action.toggle-window-floating = [];  # Toggle floating mode
        "Super+Ctrl+T".action.spawn = ["${internalPointerToggle}/bin/niri-toggle-internal-pointer"];
        
        
        
        # === Focus Window or Workspace (Super+Up/Down) ===
        "Super+Up".action.focus-window-or-workspace-up = [];
        "Super+Down".action.focus-window-or-workspace-down = [];
        
        # === Move Windows (Super+Shift+Arrows) ===
        "Super+Shift+Left".action.move-column-left = [];
        "Super+Shift+Right".action.move-column-right = [];
        "Super+Shift+Up".action.move-window-to-workspace-up = [];
        "Super+Shift+Down".action.move-window-to-workspace-down = [];
        
        # === Overview ===
        "Super+X".action.toggle-overview = [];
        
        # === Scroll View (Super+Arrows) ===
        "Super+Left".action.focus-column-left = [];
        "Super+Right".action.focus-column-right = [];
        
        # === Column Management ===
        "Super+BracketLeft".action.consume-window-into-column = [];
        "Super+BracketRight".action.expel-window-from-column = [];
        
        # === Resize ===
        "Super+R".action.switch-preset-column-width = [];
        "Super+Minus".action.set-column-width = "-10%";
        "Super+Equal".action.set-column-width = "+10%";
        
        # === Workspaces (1-9) ===
        "Super+1".action.focus-workspace = 1;
        "Super+2".action.focus-workspace = 2;
        "Super+3".action.focus-workspace = 3;
        "Super+4".action.focus-workspace = 4;
        "Super+5".action.focus-workspace = 5;
        "Super+6".action.focus-workspace = 6;
        "Super+7".action.focus-workspace = 7;
        "Super+8".action.focus-workspace = 8;
        "Super+9".action.focus-workspace = 9;
        
        # === Move to Workspace ===
        "Super+Shift+1".action.move-column-to-workspace = 1;
        "Super+Shift+2".action.move-column-to-workspace = 2;
        "Super+Shift+3".action.move-column-to-workspace = 3;
        "Super+Shift+4".action.move-column-to-workspace = 4;
        "Super+Shift+5".action.move-column-to-workspace = 5;
        "Super+Shift+6".action.move-column-to-workspace = 6;
        "Super+Shift+7".action.move-column-to-workspace = 7;
        "Super+Shift+8".action.move-column-to-workspace = 8;
        "Super+Shift+9".action.move-column-to-workspace = 9;
        
        # === Monitor Focus ===
        "Super+Ctrl+Left".action.focus-monitor-left = [];
        "Super+Ctrl+Right".action.focus-monitor-right = [];
        
        # === Move to Monitor ===
        "Super+Shift+Ctrl+Left".action.move-column-to-monitor-left = [];
        "Super+Shift+Ctrl+Right".action.move-column-to-monitor-right = [];
        
        # === Scroll/Navigation ===
        "Super+Home".action.focus-column-first = [];
        "Super+End".action.focus-column-last = [];
        "Super+C".action.center-column = [];
        
        # === Launchers ===
        "Super+Return".action.spawn = ["ghostty" "+new-window"];
        "Super+D".action.spawn = ["noctalia" "msg" "panel-toggle" "launcher"];
        "Super+B".action.spawn = ["noctalia" "msg" "panel-toggle" "control-center"];
        "Super+N".action.spawn = ["noctalia" "msg" "panel-toggle" "control-center" "notifications"];
        
        # === Screenshots ===
        "Super+Shift+S".action.spawn = ["sh" "-c" "grim -g \"$(slurp)\" - | wl-copy --type image/png"];
        "Super+Ctrl+S".action.spawn = ["sh" "-c" "grim -g \"$(slurp)\" - | swappy -f -"];
        "Print".action.screenshot-screen = [];
        "Super+Print".action.screenshot-window = [];
        
        # === System ===
        "Super+Escape".action.spawn = ["noctalia" "msg" "session" "lock"];
        "Super+Shift+E".action.quit = [];
        "Super+Shift+R".action.spawn = [ "niri" "msg" "action" "load-config-file" ];
        
        # === Media Keys ===
        "XF86AudioRaiseVolume".action.spawn = ["noctalia" "msg" "volume-up"];
        "XF86AudioLowerVolume".action.spawn = ["noctalia" "msg" "volume-down"];
        "XF86AudioMute".action.spawn = ["noctalia" "msg" "volume-mute"];
        "XF86AudioPlay".action.spawn = ["noctalia" "msg" "media" "toggle"];
        "XF86AudioNext".action.spawn = ["noctalia" "msg" "media" "next"];
        "XF86AudioPrev".action.spawn = ["noctalia" "msg" "media" "previous"];
        
        # === Brightness ===
        "XF86MonBrightnessUp".action.spawn = ["noctalia" "msg" "brightness-up"];
        "XF86MonBrightnessDown".action.spawn = ["noctalia" "msg" "brightness-down"];
        
        # === Noctalia Clipboard ===
        "Super+V".action.spawn = ["noctalia" "msg" "panel-toggle" "clipboard"];
        
      };
    };
  };

}
