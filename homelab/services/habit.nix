{
  config,
  inputs,
  lib,
  options,
  pkgs,
  ...
}:

let
  cfg = config.services.habit;
  publicHost = "habit.${config.homelab.publicDomain}";
  logFormat = config.services.caddy.virtualHosts.${publicHost}.logFormat;
  sanitized =
    logFormat != null
    && lib.hasInfix "request delete" logFormat
    && lib.hasInfix "resp_headers delete" logFormat;
in
{
  imports = [ inputs.habit.nixosModules.default ];

  services.habit = {
    enable = true;
    port = 8788;
    storagePeer =
      { enable = true; }
      # Keep the current pin usable until the hosted peer module reaches main.
      // lib.optionalAttrs (lib.hasAttrByPath [ "hosted" "useExistingProfile" ] options.services.habit.storagePeer) {
        hosted = {
          enable = true;
          useExistingProfile = true;
        };
      };
  };

  services.caddy.virtualHosts.${publicHost} = {
    useACMEHost = publicHost;
    extraConfig = ''
      # Keep pairing room paths and MCP session headers out of access logs.
      ${lib.optionalString (!sanitized) "log_skip"}
      # Keep storage discovery and pairing off the public site.
      respond /api/storage/* 404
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
