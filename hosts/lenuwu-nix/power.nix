# ThinkPad E16 Gen 2 AMD power and laptop reliability defaults.
{ lib, pkgs, ... }:

let
  lenuwuPowerPolicy = pkgs.writeShellScript "lenuwu-power-policy" ''
    set -eu

    export PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.iw pkgs.tlp pkgs.tlp-pd ]}

    # TLP can update its profile state before the driver's settings settle.
    sleep 0.2

    ac_online=0
    battery_low=0
    for supply in /sys/class/power_supply/*; do
      [ -r "$supply/type" ] || continue
      case "$(cat "$supply/type")" in
        Mains)
          if [ -r "$supply/online" ] && [ "$(cat "$supply/online")" = 1 ]; then
            ac_online=1
          fi
          ;;
        Battery)
          [ -r "$supply/capacity" ] || continue
          capacity=$(cat "$supply/capacity")
          case "$capacity" in
            ""|*[!0-9]*) ;;
            *) if [ "$capacity" -le 40 ]; then battery_low=1; fi ;;
          esac
          ;;
      esac
    done

    if [ "$ac_online" = 1 ]; then
      power_band=ac
      target_profile=balanced
      brightness=100
    elif [ "$battery_low" = 1 ]; then
      power_band=battery-low
      target_profile=power-saver
      brightness=40
    else
      power_band=battery
      target_profile=balanced
      brightness=80
    fi

    state_dir=/run/lenuwu-power-policy
    mkdir -p "$state_dir"
    previous_band=$(cat "$state_dir/band" 2>/dev/null || true)
    if [ "$power_band" != "$previous_band" ]; then
      touch "$state_dir/profile-pending"
      for backlight in /sys/class/backlight/*; do
        [ -r "$backlight/max_brightness" ] || continue
        [ -w "$backlight/brightness" ] || continue
        max=$(cat "$backlight/max_brightness")
        target=$((max * brightness / 100))
        if [ "$target" -lt 1 ]; then target=1; fi
        printf '%s\n' "$target" > "$backlight/brightness"
      done
      printf '%s\n' "$power_band" > "$state_dir/band"
    fi

    if [ -f "$state_dir/profile-pending" ] && holds=$(tlpctl list-holds 2>/dev/null) && [ -z "$holds" ]; then
      # Refresh tlp-pd's selected profile even if TLP already applied it.
      # tlp-pd restores that selection when the last hold ends.
      tlpctl set "$target_profile" >/dev/null
      profile=$target_profile
      rm "$state_dir/profile-pending"
    else
      profile=$(tlpctl get 2>/dev/null || true)
    fi

    if [ "$profile" = power-saver ]; then
      wifi_power_save=on
      runtime_pm=auto
    else
      wifi_power_save=off
      runtime_pm=on
    fi

    for iface_path in /sys/class/net/*; do
      [ -d "$iface_path/wireless" ] || continue
      iw dev "''${iface_path##*/}" set power_save "$wifi_power_save" >/dev/null 2>&1 || true
      if [ -w "$iface_path/device/power/control" ]; then
        (printf '%s\n' "$runtime_pm" > "$iface_path/device/power/control") || true
      fi
    done
  '';
in

{
  # systemd 260 records the selected swap file and resume offset in the EFI
  # HibernateLocation variable before hibernating; the (now-unconditional)
  # systemd initrd reads it back during the next boot, so no static
  # resume_offset is needed here.

  swapDevices = [
    {
      device = "/var/lib/hibernate-swapfile";
      size = 36 * 1024;
      priority = 1;
    }
  ];

  services.power-profiles-daemon.enable = lib.mkForce false;

  services.logind.settings.Login = {
    HandleLidSwitch = lib.mkDefault "hibernate";
    HandleLidSwitchExternalPower = lib.mkDefault "hibernate";
    HandleLidSwitchDocked = lib.mkDefault "hibernate";
    # Noctalia tracks Wayland idle and honors application idle inhibitors.
    IdleAction = "ignore";
  };

  systemd.sleep.settings.Sleep = {
    AllowHibernation = true;
    HibernateMode = "platform shutdown";
    HibernateState = "disk";
  };

  services.tlp = {
    enable = true;
    pd.enable = true;

    settings = {
      # The custom policy service below owns AC-transition profile changes.
      TLP_AUTO_SWITCH = 0;
      TLP_DEFAULT_MODE = "BAL";

      PLATFORM_PROFILE_ON_AC = "performance";
      PLATFORM_PROFILE_ON_BAT = "balanced";
      PLATFORM_PROFILE_ON_SAV = "low-power";

      CPU_DRIVER_OPMODE_ON_AC = "active";
      CPU_DRIVER_OPMODE_ON_BAT = "active";
      CPU_DRIVER_OPMODE_ON_SAV = "active";
      CPU_SCALING_GOVERNOR_ON_AC = "performance";
      CPU_SCALING_GOVERNOR_ON_BAT = "powersave";
      CPU_SCALING_GOVERNOR_ON_SAV = "powersave";
      CPU_ENERGY_PERF_POLICY_ON_AC = "performance";
      CPU_ENERGY_PERF_POLICY_ON_BAT = "balance_power";
      CPU_ENERGY_PERF_POLICY_ON_SAV = "power";
      CPU_BOOST_ON_AC = 1;
      CPU_BOOST_ON_BAT = 1;
      CPU_BOOST_ON_SAV = 0;

      RADEON_DPM_PERF_LEVEL_ON_AC = "high";
      RADEON_DPM_PERF_LEVEL_ON_BAT = "auto";
      AMDGPU_ABM_LEVEL_ON_AC = 0;
      AMDGPU_ABM_LEVEL_ON_BAT = 1;
      AMDGPU_ABM_LEVEL_ON_SAV = 3;

      SOUND_POWER_SAVE_ON_AC = 0;
      SOUND_POWER_SAVE_ON_BAT = 1;
      PCIE_ASPM_ON_AC = "performance";
      PCIE_ASPM_ON_BAT = "powersave";
      RUNTIME_PM_ON_AC = "on";
      RUNTIME_PM_ON_BAT = "auto";

      WIFI_PWR_ON_AC = "off";
      # TLP maps balanced and power-saver to WIFI_PWR_ON_BAT; a local service
      # below re-enables Wi-Fi power saving only when the active profile is SAV.
      WIFI_PWR_ON_BAT = "off";

      RUNTIME_PM_DRIVER_DENYLIST = "amdgpu rtw89_8852ce rtw89_pci btusb xhci_hcd";
    };
  };

  systemd.services.lenuwu-power-policy = {
    description = "Apply ThinkPad power, backlight and Wi-Fi policy";
    wants = [ "tlp.service" "tlp-pd.service" ];
    after = [ "tlp.service" "tlp-pd.service" ];
    # Power and wireless uevents start this service without making
    # multi-user.target wait for TLP.
    serviceConfig = {
      Type = "oneshot";
      ExecStart = lenuwuPowerPolicy;
    };
  };

  systemd.timers.lenuwu-power-policy = {
    description = "Apply the ThinkPad power policy at boot";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "1s";
      AccuracySec = "1s";
    };
  };

  systemd.paths.lenuwu-power-policy-profile = {
    description = "Apply ThinkPad power policy after TLP profile changes";
    wantedBy = [ "multi-user.target" ];
    pathConfig = {
      PathChanged = "/run/tlp/last_pwr";
      Unit = "lenuwu-power-policy.service";
    };
  };

  services.udev.extraRules = ''
    SUBSYSTEM=="power_supply", ACTION=="add|change", RUN+="${pkgs.systemd}/bin/systemctl start --no-block lenuwu-power-policy.service"
    SUBSYSTEM=="net", ACTION=="add", ENV{DEVTYPE}=="wlan", RUN+="${pkgs.systemd}/bin/systemctl start --no-block lenuwu-power-policy.service"
  '';

  zramSwap = {
    enable = true;
    memoryPercent = 25;
    algorithm = "zstd";
    priority = 100;
  };

  services.fstrim.enable = true;
  boot.loader.systemd-boot.configurationLimit = 10;
}
