# ThinkPad networking and RTL8852CE startup workaround
{ config, lib, pkgs, ... }:

{
  options.cirnos.wifiLoadDelaySeconds = lib.mkOption {
    type = lib.types.ints.unsigned;
    default = 10;
    description = "Delay between Bluetooth initialization and loading the ThinkPad Wi-Fi driver.";
  };

  config = {
    # OpenVPN profiles are also visible in Noctalia's VPN widget.
    networking.networkmanager = {
      enable = true;
      plugins = [ pkgs.networkmanager-openvpn ];
    };

    networking.firewall = {
      enable = true;
      allowedTCPPorts = [ 22000 ];
      allowedUDPPorts = [ 21027 22000 ];
      allowPing = true;
      logReversePathDrops = false;
      logRefusedConnections = false;
    };
    services.openssh.enable = false;

    # Wi-Fi and Bluetooth can read efuse concurrently during boot, leaving
    # Wi-Fi unavailable. Run the wait outside multi-user.target's startup.
    boot.blacklistedKernelModules = [ "rtw89_8852ce" ];
    systemd.timers.rtw89-8852ce-delayed = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec = "1s";
        AccuracySec = "100ms";
      };
    };
    systemd.services.rtw89-8852ce-delayed = {
      description = "Load RTL8852CE Wi-Fi after Bluetooth";
      wants = [ "bluetooth.service" ];
      after = [ "bluetooth.service" ];
      restartIfChanged = false;
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = pkgs.writeShellScript "load-rtw89-8852ce-delayed" ''
          set -eu
          ${pkgs.kmod}/bin/modprobe btusb || true
          ${pkgs.coreutils}/bin/sleep ${toString config.cirnos.wifiLoadDelaySeconds}
          ${pkgs.kmod}/bin/modprobe rtw89_8852ce
        '';
      };
    };
  };
}
