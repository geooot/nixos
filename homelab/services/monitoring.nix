{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.homelab;
  inherit (config.services) grafana prometheus;
  domain = "grafana.${cfg.domain}";
  habitMetrics = "http://${prometheusTarget}/api/v1/otlp/v1/metrics";
  prometheusTarget = "127.0.0.1:${toString prometheus.port}";
  # Probe the backends directly so checks do not count as user traffic in Caddy.
  probes = lib.filterAttrs (_: target: target != null) {
    jellyfin = if cfg.services.jellyfin.enable then "127.0.0.1:8096/health" else null;
    sonarr = if cfg.services.sonarr.enable then "127.0.0.1:8989/ping" else null;
    radarr = if cfg.services.radarr.enable then "127.0.0.1:7876/ping" else null;
    prowlarr = if cfg.services.prowlarr.enable then "127.0.0.1:9696/ping" else null;
    readarr = if cfg.services.readarr.enable then "127.0.0.1:8787/ping" else null;
    flaresolverr = if cfg.services.flaresolverr.enable then "127.0.0.1:8191/health" else null;
    calibre-server = if cfg.services.calibre.enable then "127.0.0.1:8090/" else null;
    calibre-web = if cfg.services.calibre.enable then "127.0.0.1:8083/login" else null;
    delugeweb =
      if !cfg.services.deluge.enable then
        null
      else if cfg.vpn.bindDeluge then
        "10.99.0.2:8112/"
      else
        "127.0.0.1:8112/";
    grafana = "127.0.0.1:${toString grafana.settings.server.http_port}/api/health";
    t3-serve =
      if config.t3code.serve.enable or false then
        "127.0.0.1:${toString config.t3code.serve.port}/"
      else
        null;
    geooot-webhook =
      if config.geoootWebhook.enable or false then
        "127.0.0.1:${toString config.geoootWebhook.port}/health"
      else
        null;
    habit =
      if config.services.habit.enable or false then
        "127.0.0.1:${toString config.services.habit.port}/"
      else
        null;
  };
  units = builtins.attrNames probes ++ [
    "caddy"
    "prometheus"
    "prometheus-blackbox-exporter"
    "prometheus-node-exporter"
    "atticd"
    "syncthing"
    "habit-peer"
    "deluged"
  ];
  dashboards = pkgs.linkFarm "homelab-dashboards" (
    lib.mapAttrsToList (name: dashboard: {
      name = "${name}.json";
      path = pkgs.writeText "${name}.json" (builtins.toJSON dashboard);
    }) (import ./dashboards.nix lib config.networking.hostName)
  );
in
{
  imports = [
    ./media-monitoring.nix
    ./public-logs.nix
  ];

  config = lib.mkIf cfg.services.monitoring.enable {
    services.caddy.globalConfig = ''
      metrics {
        per_host
      }
    '';

    # HTTP probes need no raw sockets.
    systemd.services.prometheus-blackbox-exporter.serviceConfig.AmbientCapabilities = lib.mkForce [ ];

    systemd.services.habit.environment = lib.mkIf (config.services.habit.enable or false) {
      OTEL_EXPORTER_OTLP_METRICS_ENDPOINT = habitMetrics;
    };
    systemd.services.habit-peer.environment = lib.mkIf (config.services.habit.storagePeer.enable or false) {
      OTEL_EXPORTER_OTLP_METRICS_ENDPOINT = habitMetrics;
    };

    services.prometheus = {
      extraFlags = lib.optional (config.services.habit.enable or false) "--web.enable-otlp-receiver";
      enable = true;
      listenAddress = "127.0.0.1";
      retentionTime = "30d";
      globalConfig.scrape_interval = "15s";
      exporters.node = {
        enable = true;
        listenAddress = "127.0.0.1";
        enabledCollectors = [ "systemd" ];
        extraFlags = [
          "--collector.systemd.enable-restarts-metrics"
          "--collector.systemd.unit-include=^(${lib.concatStringsSep "|" units})[.]service$"
        ];
      };
      exporters.blackbox = {
        enable = true;
        listenAddress = "127.0.0.1";
        configFile = pkgs.writeText "homelab-probes.yml" (
          builtins.toJSON {
            modules.http = {
              prober = "http";
              timeout = "5s";
              http.follow_redirects = false;
            };
          }
        );
      };
      scrapeConfigs = [
        {
          job_name = "node";
          static_configs = [
            {
              targets = [ "127.0.0.1:${toString prometheus.exporters.node.port}" ];
              labels.instance = config.networking.hostName;
            }
          ];
        }
        {
          job_name = "caddy";
          static_configs = [ { targets = [ "127.0.0.1:2019" ]; } ];
        }
        {
          job_name = "homelab";
          metrics_path = "/probe";
          params.module = [ "http" ];
          scrape_interval = "30s";
          static_configs = lib.mapAttrsToList (name: target: {
            targets = [ "http://${target}" ];
            labels.instance = name;
          }) probes;
          relabel_configs = [
            {
              source_labels = [ "__address__" ];
              target_label = "__param_target";
            }
            {
              target_label = "__address__";
              replacement = "127.0.0.1:${toString prometheus.exporters.blackbox.port}";
            }
          ];
        }
        {
          job_name = "prometheus";
          static_configs = [ { targets = [ prometheusTarget ]; } ];
        }
      ];
    };

    services.grafana = {
      enable = true;
      settings = {
        server = {
          inherit domain;
          root_url = "https://${domain}/";
          http_addr = "127.0.0.1";
          http_port = 3030;
        };
        security = {
          admin_password = "$__file{${grafana.dataDir}/admin-password}";
          secret_key = "$__file{${grafana.dataDir}/secret-key}";
          cookie_secure = true;
        };
        users.allow_sign_up = false;
        dashboards.default_home_dashboard_path = "${dashboards}/host.json";
      };
      provision = {
        enable = true;
        datasources.settings.datasources = [
          {
            name = "Loki";
            uid = "loki";
            type = "loki";
            access = "proxy";
            url = "http://127.0.0.1:3100";
          }
          {
            name = "Prometheus";
            uid = "prometheus";
            type = "prometheus";
            access = "proxy";
            url = "http://${prometheusTarget}";
            isDefault = true;
            jsonData.timeInterval = prometheus.globalConfig.scrape_interval;
          }
        ];
        dashboards.settings.providers = [
          {
            name = "Homelab";
            options.path = dashboards;
          }
        ];
      };
    };

    # Generate once as the Grafana user, keeping both secrets out of the store.
    systemd.services.grafana.preStart = ''
      umask 077
      for file in admin-password secret-key; do
        if [ ! -e "$file" ]; then
          ${pkgs.openssl}/bin/openssl rand -hex 32 > "$file.tmp"
          mv "$file.tmp" "$file"
        fi
      done
    '';
  };
}
