{
  config,
  lib,
  ...
}:

let
  cfg = config.homelab;

  # Each vhost gets its own cert from security.acme (DNS-01 via Cloudflare,
  # see below). useACMEHost makes the NixOS Caddy module emit
  # `tls /var/lib/acme/<name>/cert.pem .../key.pem`, order Caddy after the
  # acme-<name> services, and reload Caddy on renewal.
  mkVhost = name: target: {
    useACMEHost = name;
    extraConfig = ''
      reverse_proxy ${target}
    '';
  };

  # calibre-web reads the request scheme from X-Scheme (not X-Forwarded-Proto).
  # Without it, Kobo download URLs are generated as http:// and the ereader
  # fails the download silently on the http->https redirect.
  mkCalibreWebVhost = name: target: {
    useACMEHost = name;
    extraConfig = ''
      reverse_proxy ${target} {
        header_up X-Scheme {scheme}
      }
    '';
  };

in
{
  imports = [
    ../caddy/configuration.nix
  ];

  config = {
    caddy = {
      enable = true;
      domain = cfg.domain;
      acmeEmail = cfg.acmeEmail;
      cloudflareTokenFile = cfg.cloudflareTokenFile;
    };

    services.caddy.virtualHosts = lib.mkMerge [
      (lib.mkIf cfg.services.monitoring.enable {
        "grafana.${cfg.domain}" =
          mkVhost "grafana.${cfg.domain}" "127.0.0.1:${toString config.services.grafana.settings.server.http_port}";
      })
      (lib.mkIf cfg.services.jellyfin.enable {
        "jellyfin.${cfg.domain}" = mkVhost "jellyfin.${cfg.domain}" "127.0.0.1:8096";
      })
      (lib.mkIf cfg.services.sonarr.enable {
        "sonarr.${cfg.domain}" = mkVhost "sonarr.${cfg.domain}" "127.0.0.1:8989";
      })
      (lib.mkIf cfg.services.radarr.enable {
        "radarr.${cfg.domain}" = mkVhost "radarr.${cfg.domain}" "127.0.0.1:7876";
      })
      (lib.mkIf cfg.services.deluge.enable {
        "deluge.${cfg.domain}" = mkVhost "deluge.${cfg.domain}" (
          if cfg.vpn.bindDeluge then "10.99.0.2:8112" else "127.0.0.1:8112"
        );
      })
      (lib.mkIf cfg.services.prowlarr.enable {
        "prowlarr.${cfg.domain}" = mkVhost "prowlarr.${cfg.domain}" "127.0.0.1:9696";
      })
      (lib.mkIf cfg.services.readarr.enable {
        "readarr.${cfg.domain}" = mkVhost "readarr.${cfg.domain}" "127.0.0.1:8787";
      })
      (lib.mkIf cfg.services.flaresolverr.enable {
        "flaresolverr.${cfg.domain}" = mkVhost "flaresolverr.${cfg.domain}" "127.0.0.1:8191";
      })
      (lib.mkIf cfg.services.calibre.enable {
        "admin.calibre.${cfg.domain}" = {
          useACMEHost = "admin.calibre.${cfg.domain}";
          extraConfig = ''
            basic_auth /* {
              george ${cfg.calibreAdminHash}
            }
            reverse_proxy 127.0.0.1:8090
          '';
        };
        "calibre.${cfg.domain}" = mkCalibreWebVhost "calibre.${cfg.domain}" "127.0.0.1:8083";
        "calibre.${cfg.publicDomain}" = mkCalibreWebVhost "calibre.${cfg.publicDomain}" "127.0.0.1:8083";
      })
    ];
  };
}
