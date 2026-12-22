{
  lib,
  pkgs,
  ...
}:

{
  services.sunshine = {
    enable = true;
    # Replace stale copies of the same certificate when Moonlight pairs again.
    package = pkgs.sunshine.overrideAttrs (old: {
      patches =
        (old.patches or [ ])
        ++ lib.optional (old.version == "2026.914.233613") (
          pkgs.fetchurl {
            url = "https://github.com/SunshineStream/Sunshine/commit/0daeb0e35bd320ccea758fca35342661a79d56b1.patch";
            hash = "sha256-fvKRGZ9KNBdRSzqd5ojJ/C/EbipiaaJOS7iYCVUHb8U=";
          }
        );
    });
    autoStart = true;
    capSysAdmin = true;
    openFirewall = true;
  };
}
