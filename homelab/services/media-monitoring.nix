{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.homelab;
  arr = lib.filterAttrs (name: _: cfg.services.${name}.enable) {
    sonarr = {
      port = 9708;
      api = 8989;
    };
    radarr = {
      port = 9709;
      api = 7876;
    };
    readarr = {
      port = 9710;
      api = 8787;
    };
    prowlarr = {
      port = 9711;
      api = 9696;
    };
  };
  delugeDir = "${config.services.deluge.dataDir}/.config/deluge";
  delugeAddress = if cfg.vpn.bindDeluge then "10.99.0.2" else "127.0.0.1";
  targets =
    lib.mapAttrs (_: app: "127.0.0.1:${toString app.port}") arr
    // lib.optionalAttrs cfg.services.deluge.enable {
      deluge = "${delugeAddress}:9354";
    }
    // lib.optionalAttrs cfg.services.jellyfin.enable { jellyfin = "127.0.0.1:9712"; };
in
{
  config = lib.mkIf cfg.services.monitoring.enable {
    services.prometheus = {
      exporters = lib.mapAttrs' (
        name: app:
        lib.nameValuePair "exportarr-${name}" {
          enable = true;
          inherit (app) port;
          url = "http://127.0.0.1:${toString app.api}";
          environment = {
            INTERFACE = "127.0.0.1";
            CONFIG = "%d/config.xml";
          };
        }
      ) arr;
      scrapeConfigs = [
        {
          job_name = "media";
          scrape_interval = "30s";
          scrape_timeout = "15s";
          static_configs = lib.mapAttrsToList (name: address: {
            targets = [ address ];
            labels.instance = name;
          }) targets;
        }
      ];
    };

    # Let each exporter read only its own service's runtime configuration.
    systemd.services =
      lib.mapAttrs' (
        name: _:
        lib.nameValuePair "prometheus-exportarr-${name}-exporter" {
          after = [ "${name}.service" ];
          serviceConfig.LoadCredential = lib.mkForce [ "config.xml:/var/lib/${name}/config.xml" ];
        }
      ) arr
      // {
        prometheus-deluge-exporter = lib.mkIf cfg.services.deluge.enable {
          after = [ "deluged.service" ];
          requires = [ "deluged.service" ];
          description = "Deluge session metrics";
          wantedBy = [ "multi-user.target" ];
          environment = {
            DELUGE_CONFIG_DIR = "%d";
            LISTEN_ADDRESS = delugeAddress;
            LISTEN_PORT = "9354";
          };
          serviceConfig = {
            ExecStart = "${pkgs.prometheus-deluge-exporter}/bin/deluge-exporter";
            DynamicUser = true;
            Restart = "on-failure";
            ProtectSystem = "strict";
            ProtectHome = true;
            PrivateDevices = true;
            PrivateTmp = true;
            IPAddressDeny = "any";
            IPAddressAllow = [ "localhost" ] ++ lib.optional cfg.vpn.bindDeluge "10.99.0.1";
            # Connect to local RPC without enabling remote access in Deluge.
            NetworkNamespacePath = lib.mkIf cfg.vpn.bindDeluge "/var/run/netns/surfshark";
            LoadCredential = [
              "auth:${delugeDir}/auth"
              "core.conf:${delugeDir}/core.conf"
            ];
          };
        };
        prometheus-jellyfin-exporter = lib.mkIf cfg.services.jellyfin.enable {
          description = "Aggregate Jellyfin playback and library metrics";
          after = [ "jellyfin.service" ];
          wantedBy = [ "multi-user.target" ];
          serviceConfig = {
            DynamicUser = true;
            LoadCredential = "api-key:/var/lib/jellyfin-secrets/prometheus";
            ExecStart = "${
              pkgs.python3.withPackages (ps: [ ps.prometheus-client ])
            }/bin/python ${./jellyfin-exporter.py}";
            Restart = "on-failure";
            ProtectSystem = "strict";
            ProtectHome = true;
            PrivateDevices = true;
            PrivateTmp = true;
            RestrictAddressFamilies = [ "AF_INET" ];
            IPAddressDeny = "any";
            IPAddressAllow = "localhost";
          };
        };
      };
  };
}
