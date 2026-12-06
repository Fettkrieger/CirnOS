# Lenovo ThinkPad E16 Gen 2 AMD configuration
{ lib, pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./networking.nix
    ./power.nix
    ../../modules/desktop.nix
    ../../modules/nix.nix
    ../../modules/steam-millennium.nix
  ];

  networking.hostName = "lenuwu-nix";
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  system.stateVersion = "24.11";

  # Official Nixpkgs latest kernel. If RTL8852CE Wi-Fi regresses on this track,
  # rollback to pkgs.linuxPackages if needed (see AGENTS.md).
  boot.kernelPackages = pkgs.linuxPackages_latest;

  hardware.enableAllFirmware = true;

  # Integrated Radeon graphics.
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  hardware.cpu.amd.updateMicrocode = lib.mkDefault true;

  # Install libinput's udev rules. Niri configures Wayland input.
  services.libinput.enable = true;

  # Kernel trackpoint tuning (0–255; lower = less sensitive / slower cursor).
  hardware.trackpoint = {
    enable = true;
    sensitivity = 100;
    speed = 75;
  };

  console.keyMap = "de";

  # Bluetooth
  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = false;
  services.blueman.enable = true;

  services.upower.enable = true;

  programs.steam.enable = true;
  hardware.steam-hardware.enable = true;
  programs.gamemode.enable = true;
  programs.gamescope = {
    enable = true;
    capSysNice = true;
  };
  programs.gpu-screen-recorder.enable = true;

  environment.systemPackages = with pkgs; [
    brightnessctl
    pciutils
    usbutils
    iw
    lm_sensors
    smartmontools
    nvme-cli
    powertop
  ];
}
