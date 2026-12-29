# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{
  config,
  pkgs,
  inputs,
  ...
}:

{
  imports = [
  ];

  # Pull from / push to the Attic cache hosted on dosa.
  attic.serverEndpoint = "http://dosa:8080";

  # Caddy reverse proxy with Cloudflare DNS-01 ACME certs for *.idli.geooot.com.
  caddy.enable = true;

  # Run the T3 Code headless server (t3 serve) behind a Caddy vhost.
  t3code.serve = {
    enable = true;
    host = "127.0.0.1";
    caddyVhost = "t3code.${config.caddy.domain}";
  };

  # Run Home Assistant behind a Caddy vhost (includes Control4 and MQTT support).
  homeAssistant = {
    enable = true;
    caddyVhost = "home.${config.caddy.domain}";
  };

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  boot.kernelParams = [
    "video=1920x1080"
  ];

  networking.hostName = "idli"; # Define your hostname.
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Enable networking
  networking.networkmanager.enable = true;

  # Set your time zone.
  time.timeZone = "America/Los_Angeles";

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_US.UTF-8";
    LC_IDENTIFICATION = "en_US.UTF-8";
    LC_MEASUREMENT = "en_US.UTF-8";
    LC_MONETARY = "en_US.UTF-8";
    LC_NAME = "en_US.UTF-8";
    LC_NUMERIC = "en_US.UTF-8";
    LC_PAPER = "en_US.UTF-8";
    LC_TELEPHONE = "en_US.UTF-8";
    LC_TIME = "en_US.UTF-8";
  };

  # Enable the X11 windowing system.
  # You can disable this if you're only using the Wayland session.
  services.xserver.enable = false;

  services.displayManager.gdm = {
    enable = true;
  };

  services.displayManager.autoLogin = {
    enable = true;
    user = "george";
  };

  hardware.xone.enable = true;
  hardware.xpadneo.enable = true;

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  # Enable CUPS to print documents.
  services.printing.enable = true;

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # If you want to use JACK applications, uncomment this
    #jack.enable = true;

    # use the example session manager (no others are packaged yet so this is enabled by default,
    # no need to redefine it in your config for now)
    #media-session.enable = true;
  };

  # services.auto-cpufreq = {
  #   enable = true;
  #   settings = {
  #     charger = {
  #       governor = "performance";
  #       turbo = "auto";
  #     };
  #
  #     battery = {
  #       governor = "powersave";
  #       turbo = "auto";
  #     };
  #   };
  # };

  # Enable touchpad support (enabled default in most desktopManager).
  # services.xserver.libinput.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.george = {
    isNormalUser = true;
    description = "George Thayamkery";
    initialPassword = "changeme";
    extraGroups = [
      "networkmanager"
      "wheel"
    ];
    packages = with pkgs; [
    ];

    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGu3yqZ4/3sr61iTJVsGJL0sh7WjNyBTuxwIu4GlT/7b george@dosa"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEKrKxEmplirvKi6W/L99++QDnGGF51KjoZnRKeiOyXj george@nixos"
    ];

  };

  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGu3yqZ4/3sr61iTJVsGJL0sh7WjNyBTuxwIu4GlT/7b george@dosa"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEKrKxEmplirvKi6W/L99++QDnGGF51KjoZnRKeiOyXj george@nixos"
  ];

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
    wget
    git
    inputs.gt-nvim.packages.${pkgs.stdenv.hostPlatform.system}.default
    mosh
    fzf
    ripgrep
    btop
    pavucontrol
    zoxide
    maliit-keyboard
    clonehero
    libcec
    v4l-utils
    codex
  ];

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    trusted-users = [
      "root"
      "@wheel"
    ];
  };

  # Enable the OpenSSH daemon.
  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = true;
    };
  };

  # Proxy idli-specific hostnames to the corresponding services on dosa.
  services.caddy.virtualHosts =
    let
      proxyToDosa = service: {
        useACMEHost = "${service}.${config.caddy.domain}";
        extraConfig = ''
          reverse_proxy https://dosa:443 {
            header_up Host ${service}.dosa.geooot.com
            transport http {
              tls_server_name ${service}.dosa.geooot.com
            }
          }
        '';
      };
    in
    {
      "jellyfin.${config.caddy.domain}" = proxyToDosa "jellyfin";
      "sonarr.${config.caddy.domain}" = proxyToDosa "sonarr";
    };

  programs.zsh.enable = true;
  users.defaultUserShell = pkgs.zsh;

  services.gvfs.enable = true; # Mount, trash, and other functionalities
  services.tumbler.enable = true; # Thumbnail support for images

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:

  # Enable the OpenSSH daemon.
  # services.openssh.enable = true;

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "25.05"; # Did you read the comment?

}
