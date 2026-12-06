# Shell aliases for bash
{ config, ... }:

let
  repo = "${config.home.homeDirectory}/CirnOS";
  host = "path:${repo}#lenuwu-nix";
in
{
  programs.bash = {
    shellAliases = {
      # Navigation
      ll = "ls -la";
      la = "ls -A";
      l = "ls -CF";
      
      # Only the system switch needs elevated privileges.
      rebuild = "nixos-rebuild switch --sudo --flake ${host} --no-update-lock-file";
      update = "nix flake update --flake path:${repo} && nixos-rebuild switch --sudo --flake ${host} --no-update-lock-file";
      cleanup = "sudo nix-collect-garbage";
      
      # Git shortcuts for CirnOS
      gaaCirnOS = "cd ${config.home.homeDirectory}/CirnOS && git add .";
      gcCirnOS = "cd ${config.home.homeDirectory}/CirnOS && git commit";
      gpCirnOS = "cd ${config.home.homeDirectory}/CirnOS && git push";
      gsCirnOS = "cd ${config.home.homeDirectory}/CirnOS && git status";
      
      # Git shortcuts (general)
      gs = "git status";
      ga = "git add";
      gc = "git commit";
      gp = "git push";
      gl = "git log --oneline --graph";
      gd = "git diff";
      
      # TLP profile switching
      pp = "tlpctl get";
      pp-list = "tlpctl list";
      pp-perf = "tlpctl set performance";
      pp-bal = "tlpctl set balanced";
      pp-save = "tlpctl set power-saver";
      steam-perf = "tlpctl launch --profile performance --reason Gaming steam";
      game-perf = "tlpctl launch --profile performance --reason Gaming";
      build-perf = "tlpctl launch --profile performance --reason CirnOS-build nix build --no-link --no-update-lock-file path:${repo}#nixosConfigurations.lenuwu-nix.config.system.build.toplevel";

      # System info
      sysinfo = "fastfetch";

      # Better ls with eza
      ls = "eza";

      # Better cat with bat
      cat = "bat";
    };
  };
}
