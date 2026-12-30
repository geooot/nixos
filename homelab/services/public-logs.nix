{
  config,
  lib,
  ...
}:

let
  cfg = config.homelab;
  logDir = "/var/log/caddy/public";
  hosts =
    lib.optionalAttrs cfg.services.calibre.enable {
      "calibre.${cfg.publicDomain}" = [
        "login"
        "logout"
        "book"
        "books"
        "download"
        "read"
        "cover"
        "search"
        "opds"
        "kobo"
        "author"
        "series"
        "shelf"
      ];
    }
    // lib.optionalAttrs (config.services.habit.enable or false) {
      "habit.${cfg.publicDomain}" = [
        "api/storage"
        "api"
        "mcp"
        "signal/agent"
        "signal"
        "pairing"
        "ws"
      ];
    }
    //
      lib.optionalAttrs
        ((config.geoootWebhook.enable or false) && config.geoootWebhook.caddyVhost != null)
        {
          ${config.geoootWebhook.caddyVhost} = [
            "health"
            "webhook"
          ];
        };

  # Map paths to fixed labels before logging. Never copy a URL segment into a label.
  publicLog = host: routes: {
    extraConfig = lib.mkBefore ''
      map {http.request.orig_uri.path} {public_route} {
        / /
        /sw.js /sw.js
        /favicon.ico /favicon.ico
        ${lib.concatMapStringsSep "\n" (route: "~^/${route}(/|$) /${route}/*") routes}
        ~^/(assets|static|fonts|images|css|js)/ static
        ~(?i)^/([.]env|[.]git|wp-admin|wp-login[.]php|xmlrpc[.]php|phpmyadmin)(/|$) scanner
        default other
      }
      map {method} {public_method} {
        GET GET
        HEAD HEAD
        POST POST
        PUT PUT
        DELETE DELETE
        PATCH PATCH
        OPTIONS OPTIONS
        default OTHER
      }
      log_append method {public_method}
      log_append route {public_route}
    '';
    logFormat = ''
      output file ${logDir}/${host}.log {
        mode 0640
        roll_size 5MiB
        roll_keep 2
        roll_keep_for 48h
      }
      format filter {
        wrap json
        fields {
          request delete
          resp_headers delete
          user_id delete
        }
      }
    '';
  };
in
{
  config = lib.mkIf cfg.services.monitoring.enable {
    services.caddy.virtualHosts = lib.mapAttrs publicLog hosts;
    users.groups.caddy-logs = { };
    systemd.tmpfiles.rules = [ "d ${logDir} 2750 caddy caddy-logs -" ];

    services.loki = {
      enable = true;
      configuration = {
        auth_enabled = false;
        analytics.reporting_enabled = false;
        server = {
          http_listen_address = "127.0.0.1";
          http_listen_port = 3100;
          grpc_listen_address = "127.0.0.1";
        };
        common = {
          path_prefix = "/var/lib/loki";
          instance_addr = "127.0.0.1";
          replication_factor = 1;
          ring.kvstore.store = "inmemory";
          storage.filesystem = {
            chunks_directory = "/var/lib/loki/chunks";
            rules_directory = "/var/lib/loki/rules";
          };
        };
        schema_config.configs = [
          {
            from = "2024-01-01";
            store = "tsdb";
            object_store = "filesystem";
            schema = "v13";
            index = {
              prefix = "index_";
              period = "24h";
            };
          }
        ];
        limits_config.retention_period = "30d";
        compactor = {
          working_directory = "/var/lib/loki/compactor";
          retention_enabled = true;
          delete_request_store = "filesystem";
        };
      };
    };

    services.alloy = {
      enable = true;
      extraFlags = [
        "--server.http.listen-addr=127.0.0.1:12345"
        "--disable-reporting"
      ];
    };
    systemd.services.alloy = {
      after = [
        "loki.service"
        "caddy.service"
      ];
      serviceConfig.SupplementaryGroups = lib.mkForce [ "caddy-logs" ];
    };
    environment.etc."alloy/public.alloy".text = ''
      loki.source.file "public" {
        targets = [
          ${lib.concatMapStringsSep "\n" (host: ''
            { __path__ = "${logDir}/${host}.log", host = "${host}", job = "caddy_public" },
          '') (builtins.attrNames hosts)}
        ]
        forward_to = [loki.process.public.receiver]
      }

      loki.process "public" {
        stage.json {
          expressions = { ts = "", method = "", route = "", status = "", duration = "", size = "" }
          drop_malformed = true
        }
        stage.timestamp {
          source = "ts"
          format = "Unix"
        }
        stage.labels {
          values = { route = "", status = "" }
        }
        stage.label_drop {
          values = ["filename"]
        }
        stage.metrics {
          metric.counter {
            name = "requests_total"
            prefix = "caddy_public_"
            description = "Public requests by normalized route and HTTP status"
            match_all = true
            action = "inc"
            max_idle_duration = "24h"
          }
        }
        // Retain only the fields used for request history and LogQL.
        stage.template {
          source = "summary"
          template = `{"method":"{{ .method }}","route":"{{ .route }}","status":{{ .status }},"duration":{{ .duration }},"size":{{ .size }}}`
        }
        stage.output {
          source = "summary"
        }
        forward_to = [loki.write.local.receiver]
      }

      loki.write "local" {
        endpoint {
          url = "http://127.0.0.1:3100/loki/api/v1/push"
        }
      }
    '';

    services.prometheus.scrapeConfigs = [
      {
        job_name = "alloy";
        static_configs = [ { targets = [ "127.0.0.1:12345" ]; } ];
        metric_relabel_configs = [
          {
            source_labels = [ "__name__" ];
            regex = "caddy_public_requests_total|alloy_component_controller_running_components|loki_write_dropped_entries_total";
            action = "keep";
          }
        ];
      }
      {
        job_name = "loki";
        static_configs = [ { targets = [ "127.0.0.1:3100" ]; } ];
      }
    ];
  };
}
