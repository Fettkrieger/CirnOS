{
  description = "CirnOS - ThinkPad NixOS configuration with Home Manager";

  inputs = {
    # NixOS unstable channel
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    
    # Home Manager for user-level configuration
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    
    # Niri scrolling tiling Wayland compositor
    niri = {
      url = "github:sodiboo/niri-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Noctalia desktop shell (bar, notifications, control center)
    noctalia = {
      url = "github:noctalia-dev/noctalia-shell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, home-manager, niri, ... }@inputs:
    let
      system = "x86_64-linux";
      thinkpad = nixpkgs.lib.nixosSystem {
        inherit system;

        modules = [
          niri.nixosModules.niri
          ./hosts/lenuwu-nix
          home-manager.nixosModules.home-manager
          {
            home-manager = {
              useGlobalPkgs = true;
              useUserPackages = true;
              backupFileExtension = "backup";
              extraSpecialArgs = { inherit inputs; };
              users.krieger = import ./home;
            };
          }
        ];
      };
      thinkpadWithTrials = thinkpad.extendModules {
        modules = [ ./hosts/lenuwu-nix/trials.nix ];
      };
      factorio = import ./pkgs/factorio-space-age-local.nix { pkgs = thinkpad.pkgs; };
    in
    {
      nixosConfigurations.lenuwu-nix = thinkpad;
      packages.${system} = {
        thinkpad-with-trials = thinkpadWithTrials.config.system.build.toplevel;
      } // nixpkgs.lib.optionalAttrs factorio.enable {
        factorio-space-age = factorio.package;
      };
    };
}
