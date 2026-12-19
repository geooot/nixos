{
  config,
  lib,
  ...
}:

let
  cfg = config.caddy;

  # Replacement for the caddy-cloudflare-ip plugin's dynamic range source:
  # Cloudflare's published edge ranges (https://www.cloudflare.com/ips).
  # Changes are rare; review when Cloudflare announces new ranges.
  cloudflareIpRanges = [
    "173.245.48.0/20"
    "103.21.244.0/22"
    "103.22.200.0/22"
    "103.31.4.0/22"
    "141.101.64.0/18"
    "108.162.192.0/18"
    "190.93.240.0/20"
    "188.114.96.0/20"
    "197.234.240.0/22"
    "198.41.128.0/17"
    "162.158.0.0/15"
    "104.16.0.0/13"
    "104.24.0.0/14"
    "172.64.0.0/13"
    "131.0.72.0/22"
    "2400:cb00::/32"
    "2606:4700::/32"
    "2803:f800::/32"
    "2405:b500::/32"
    "2405:8100::/32"
    "2a06:98c0::/29"
    "2c0f:f248::/32"
  ];
in
{
  options.caddy = {
    enable = lib.mkEnableOption "Caddy reverse proxy with Cloudflare DNS-01 ACME certificates";

    domain = lib.mkOption {
      type = lib.types.str;
      default = "${config.networking.hostName}.geooot.com";
      description = "Base domain for this host's Caddy virtual hosts.";
    };

    acmeEmail = lib.mkOption {
      type = lib.types.str;
      default = "me@geooot.com";
      description = "Email for LetsEncrypt ACME account.";
    };

    cloudflareTokenFile = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/caddy-secrets/cloudflare-token-raw";
      description = ''
        Path to a file containing only the raw Cloudflare API token.
        Used by security.acme (lego's cloudflare DNS provider) for DNS-01
        challenges via credentialFiles as CLOUDFLARE_DNS_API_TOKEN_FILE.
        The token needs Zone:Zone:Read and Zone:DNS:Edit on the base
        domain.
      '';
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Open TCP ports 80 and 443 in the firewall for Caddy.";
    };
  };

  config = lib.mkIf cfg.enable {
    # Certificates are issued by lego (DNS-01) instead of Caddy's built-in
    # ACME, so the stock pkgs.caddy suffices and no plugin vendor hash has
    # to be maintained. Certs for individual vhosts are created implicitly
    # by the Caddy module from useACMEHost; they inherit these defaults.
    security.acme = {
      acceptTerms = true;
      defaults = {
        email = cfg.acmeEmail;
        dnsProvider = "cloudflare";
        # Bypass the system resolver (Tailscale MagicDNS at 100.100.100.100),
        # which caches the missing _acme-challenge TXT answer and makes
        # lego's propagation check time out.
        dnsResolver = "1.1.1.1:53";
        credentialFiles = {
          "CLOUDFLARE_DNS_API_TOKEN_FILE" = cfg.cloudflareTokenFile;
        };
      };
    };

    services.caddy = {
      enable = true;

      globalConfig = ''
        servers {
          trusted_proxies static ${lib.concatStringsSep " " cloudflareIpRanges}
          trusted_proxies_strict
          client_ip_headers CF-Connecting-IP CF-Connecting-IPv6 X-Forwarded-For
        }
      '';
    };

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [
      80
      443
    ];
  };
}
