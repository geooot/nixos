{
  config,
  lib,
  ...
}:

let
  cfg = config.geoootWebhook;
in
{
  options.geoootWebhook = {
    enable = lib.mkEnableOption "geooot.com Obsidian content build & S3 sync webhook behind Caddy";

    port = lib.mkOption {
      type = lib.types.port;
      default = 9000;
      description = "Loopback port for the geooot-webhook HTTP server.";
    };

    caddyVhost = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = "website-webhook.${config.homelab.publicDomain}";
      description = "Caddy virtual host that reverse-proxies to geooot-webhook (with security.acme DNS-01 cert).";
    };

    contentBucket = lib.mkOption {
      type = lib.types.str;
      description = "Target S3 bucket name for rendered Obsidian HTML and assets.";
    };

    distributionId = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Optional CloudFront distribution ID to invalidate when S3 files change.";
    };

    awsRegion = lib.mkOption {
      type = lib.types.str;
      default = "us-east-1";
      description = "AWS region for S3 and CloudFront CLI calls.";
    };

    environmentFile = lib.mkOption {
      type = lib.types.path;
      default = "/var/lib/geooot-webhook-secrets/env";
      description = ''
        EnvironmentFile containing WEBHOOK_SECRET, AWS_ACCESS_KEY_ID, and
        AWS_SECRET_ACCESS_KEY.
      '';
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      services.geooot-webhook = {
        enable = true;
        listenAddress = "127.0.0.1";
        port = cfg.port;
        contentBucket = cfg.contentBucket;
        distributionId = cfg.distributionId;
        awsRegion = cfg.awsRegion;
        environmentFile = cfg.environmentFile;
      };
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
