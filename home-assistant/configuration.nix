{
  config,
  lib,
  ...
}:

let
  cfg = config.homeAssistant;
in
{
  options.homeAssistant = {
    enable = lib.mkEnableOption "Home Assistant home automation server";

    port = lib.mkOption {
      type = lib.types.port;
      default = 8123;
      description = "Port for the Home Assistant HTTP server.";
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Open the firewall for the Home Assistant HTTP port directly.";
    };

    caddyVhost = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "home.idli.geooot.com";
      description = ''
        Caddy virtual host that reverse-proxies to Home Assistant (with a
        security.acme DNS-01 cert). Requires the Caddy module.
      '';
    };

    extraComponents = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional Home Assistant components whose Python dependencies should be included.";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      services.home-assistant = {
        enable = true;

        extraComponents = [
          # Core onboarding & recommended components
          "default_config"
          "analytics"
          "google_translate"
          "met"
          "radio_browser"
          "shopping_list"
          "isal"
          # Control4 integration (pycontrol4)
          "control4"
          # MQTT integration (useful for SofaBaton X2 hub)
          "mqtt"
        ]
        ++ cfg.extraComponents;

        config = {
          default_config = { };

          # Keep UI-managed automations, scripts, and scenes writable outside
          # the Nix-managed configuration.yaml.
          automation = "!include automations.yaml";
          script = "!include scripts.yaml";
          scene = "!include scenes.yaml";

          homeassistant = lib.optionalAttrs (cfg.caddyVhost != null) {
            external_url = "https://${cfg.caddyVhost}";
          };

          http = {
            server_port = cfg.port;
          }
          // lib.optionalAttrs (cfg.caddyVhost != null) {
            use_x_forwarded_for = true;
            trusted_proxies = [
              "127.0.0.1"
              "::1"
            ];
          }
          // lib.optionalAttrs (cfg.caddyVhost != null && !cfg.openFirewall) {
            server_host = "127.0.0.1";
          };
        };
      };

      systemd.tmpfiles.rules = [
        "f ${config.services.home-assistant.configDir}/automations.yaml 0644 hass hass -"
        "f ${config.services.home-assistant.configDir}/scripts.yaml 0644 hass hass -"
        "f ${config.services.home-assistant.configDir}/scenes.yaml 0644 hass hass -"
      ];

      networking.firewall.allowedTCPPorts = lib.optional cfg.openFirewall cfg.port;
    })

    (lib.mkIf (cfg.enable && cfg.caddyVhost != null) {
      services.caddy.virtualHosts.${cfg.caddyVhost} = {
        useACMEHost = cfg.caddyVhost;
        extraConfig = ''
          reverse_proxy 127.0.0.1:${toString cfg.port}
        '';
      };
    })
  ];
}
