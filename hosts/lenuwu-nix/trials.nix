{ ... }:

{
  specialisation = {
    wifi-5s.configuration.cirnos.wifiLoadDelaySeconds = 5;
    nftables.configuration.networking.nftables.enable = true;
    suspend-then-hibernate.configuration = {
      services.logind.settings.Login = {
        HandleLidSwitch = "suspend-then-hibernate";
        HandleLidSwitchExternalPower = "suspend-then-hibernate";
        HandleLidSwitchDocked = "suspend-then-hibernate";
      };
      systemd.sleep.settings.Sleep = {
        AllowSuspendThenHibernate = true;
        HibernateDelaySec = "30min";
        HibernateOnACPower = true;
      };
    };
    fast-lockscreen.configuration.home-manager.users.krieger.programs.noctalia.settings.lockscreen.transition_duration = 250;
    scheduled-store-optimisation.configuration.nix = {
      settings.auto-optimise-store = false;
      optimise = {
        automatic = true;
        dates = [ "Sat *-*-* 03:45:00" ];
      };
    };
  };
}
