{ hostname, pkgs, ... }:

let
  toml = pkgs.formats.toml { };
in
{
  xdg.configFile."umbriel/config.toml".source = toml.generate "umbriel-config.toml" {
    # Use Umbriel's packaged defaults and let the plugin manage its own include.
    include = {
      files = [ "${pkgs.umbriel}/share/umbriel/config.toml" ];
      optional.files = [ "noctalia-shaders.toml" ];
    };

    general.autostart = [ "noctalia" ];
    environment.NOCTALIA_PAM_SERVICE = "noctalia-lock";

    input = {
      keyboard.layout = if hostname == "lenuwu-nix" then "de" else "ch";
      touchpad = {
        tap = true;
        natural_scroll = true;
      };
      cursor = {
        theme = "catppuccin-mocha-blue-cursors";
        size = 24;
      };
    };

    keybinds = {
      "Mod+Return" = "spawn ghostty";
      "Mod+D" = "spawn noctalia msg panel-toggle launcher";
      "Mod+B" = "spawn noctalia msg panel-toggle control-center";
      "Mod+Shift+D" = "spawn noctalia msg panel-toggle barrulus/umbriel-shaders:shaders";
      "Mod+X" = "overview-toggle";
      "Mod+F" = "window-toggle-maximize";
      "Mod+Escape" = "spawn noctalia msg session lock";
      "Mod+Shift+E" = "session-quit";
    };
  };
}
