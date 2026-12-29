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

  # Sync ~/github.com/geooot, ~/Photos and ~/Documents with other machines.
  syncthing = {
    enable = true;
    devices = {
      # Find the device ID in dosa's Syncthing GUI (http://localhost:8384,
      # Actions -> Show ID), then uncomment:
      dosa = "HPQVJYB-4NWHEBC-6LWZC6X-VLPYLEH-7XKXPQK-BA3RVDH-BAERG4F-6KMVUQH";
    };
  };

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "vada"; # Define your hostname.
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Enable networking
  networking.networkmanager.enable = true;

  # Increase network buffer sizes for better download performance
  boot.kernel.sysctl = {
    "net.core.rmem_max" = 134217728; # 128 MB max receive buffer
    "net.core.wmem_max" = 134217728; # 128 MB max send buffer
    "net.ipv4.tcp_rmem" = "4096 87380 67108864"; # TCP receive buffer: min 4KB, default 85KB, max 64MB
    "net.ipv4.tcp_wmem" = "4096 65536 67108864"; # TCP send buffer: min 4KB, default 64KB, max 64MB
    "net.core.netdev_max_backlog" = 5000; # Max packets in queue
    "net.ipv4.tcp_congestion_control" = "bbr"; # Use BBR congestion control
  };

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

  # Enable the ly window manager.
  services.displayManager.ly = {
    enable = true;
    settings = {
      animate = true;
      animation = "colormix";
      hide_borders = true;
      clock = "%c";
      bigclock = true;
      bigclock_12hr = true;
    };
  };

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

  powerManagement.powertop.enable = true;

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
    extraGroups = [
      "networkmanager"
      "wheel"
    ];
    packages = with pkgs; [
      kdePackages.kate
      obsidian
      google-chrome
      opencode
      spotifast
      mpv
      vesktop
      blender
      clonehero
      mediainfo
      duckdb
      lazygit
      t3code
      codex
      #  thunderbird
    ];
  };

  services.fwupd.enable = true;

  hardware.bluetooth.enable = true;

  # DisplayLink support for USB docking stations/monitors (Wayland)
  boot.extraModulePackages = [ config.boot.kernelPackages.evdi ];
  boot.kernelModules = [ "evdi" ];
  systemd.services.displaylink = {
    description = "DisplayLink Manager";
    after = [ "display-manager.service" ];
    wantedBy = [ "graphical.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.displaylink}/bin/DisplayLinkManager";
      Restart = "on-failure";
    };
  };

  # Install firefox.
  programs.firefox.enable = true;

  programs.chromium.enable = true;

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
    wget
    git
    inputs.gt-nvim.packages.${pkgs.stdenv.hostPlatform.system}.default
    fzf
    ripgrep
    btop
    pavucontrol
    zoxide
    maliit-keyboard
  ];

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  nix.settings.download-buffer-size = "500000000";

  # Enable the OpenSSH daemon.
  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = true;
    };
  };

  programs.zsh.enable = true;
  users.defaultUserShell = pkgs.zsh;

  programs.nix-ld.enable = true;

  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true; # Open ports in the firewall for Steam Remote Play
    gamescopeSession.enable = true;
    dedicatedServer.openFirewall = true; # Open ports in the firewall for Source Dedicated Server
  };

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
  networking.firewall.allowedTCPPortRanges = [
    {
      from = 3000;
      to = 5000;
    }
  ];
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
