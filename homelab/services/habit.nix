{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.habit;
  publicHost = "habit.${config.homelab.publicDomain}";
in
{
  imports = [ inputs.habit.nixosModules.default ];

  services.habit = {
    enable = true;
    port = 8788;
    storagePeer.enable = true;
  };

  services.caddy.virtualHosts.${publicHost} = {
    useACMEHost = publicHost;
    extraConfig = ''
      # Keep pairing room paths and MCP session headers out of access logs.
      log_skip
      header /sw.js Cloudflare-CDN-Cache-Control "no-store"
      reverse_proxy 127.0.0.1:${toString cfg.port}
    '';
  };

  # The unattended upgrade runs as root. Use the checkout owner's SSH
  # identity only for read access to the private Habit repository.
  systemd.services.nixos-upgrade.environment.GIT_SSH_COMMAND = toString (
    pkgs.writeShellScript "habit-fetch-ssh" ''
      if [[ "$*" == *"git@github.com git-upload-pack '/geooot/habit.git'" ]]; then
        exec ${pkgs.util-linux}/bin/runuser -u george -- \
          ${pkgs.openssh}/bin/ssh -o BatchMode=yes git@github.com "git-upload-pack '/geooot/habit.git'"
      fi
      exec ${pkgs.openssh}/bin/ssh "$@"
    ''
  );

  # Keep the phone's existing HTTPS origin and let localhost clients connect directly.
  systemd.services.habit-tailscale = {
    description = "Serve Habit over HTTPS on the tailnet";
    wantedBy = [ "multi-user.target" ];
    after = [
      "tailscaled.service"
      "habit.service"
    ];
    wants = [
      "tailscaled.service"
      "habit.service"
    ];
    serviceConfig = {
      ExecStart = "${lib.getExe config.services.tailscale.package} serve --https=8443 http://127.0.0.1:${toString cfg.port}";
      Restart = "always";
      RestartSec = 10;
    };
  };
}
