# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{
  inputs,
  outputs,
  config,
  system,
  lib,
  pkgs,
  ...
}:

{
  imports = [
  ];

  # Host the Attic binary cache server for all machines.
  attic.server.enable = true;

  services.tailscale = {
    useRoutingFeatures = "server";
    extraSetFlags = [ "--advertise-exit-node" ];
  };

  # Run the T3 Code headless server (t3 serve) behind a Caddy vhost.
  t3code.serve = {
    enable = true;
    host = "127.0.0.1";
    caddyVhost = "t3code.${config.homelab.domain}";
  };

  # Keep T3 and its child processes from exhausting desktop RAM and swap.
  systemd.services.t3-serve.serviceConfig = {
    MemoryHigh = "5G";
    MemoryMax = "6G";
    MemorySwapMax = "1G";
  };

  # Self-hosted GitHub webhook for building cranium notes and syncing to S3.
  geoootWebhook = {
    enable = true;
    caddyVhost = "website-webhook.${config.homelab.publicDomain}";
    contentBucket = "geooot-com-production-contentbucket-bbxkrzef";
    distributionId = "EWN8WVE6W1DC7";
    awsRegion = "us-west-2";
  };

  homelab.ddns.domains = [
    "calibre.geooot.com"
    "habit.geooot.com"
    "website-webhook.geooot.com"
  ];

  # Sync ~/github.com/geooot, ~/Photos and ~/Documents with other machines.
  syncthing = {
    enable = true;
    devices = {
      # Find the device ID in vada's Syncthing GUI (http://localhost:8384,
      # Actions -> Show ID), then uncomment:
      # vada = "XXXXXXX-XXXXXXX-XXXXXXX-XXXXXXX-XXXXXXX-XXXXXXX-XXXXXXX-XXXXXXX";
    };
  };

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  boot.kernelParams = [ "nvidia_drm.fbdev=1" ];

  # 16GB swapfile in addition to the 4GB disko swap partition
  swapDevices = [
    {
      device = "/var/lib/swapfile";
      size = 16 * 1024;
    }
  ];

  # Persistent mounts for 12TB LVM volumes
  fileSystems."/dosa/media" = {
    device = "/dev/disk/by-uuid/ec6eb804-b021-402d-9a09-5934ec66fbea";
    fsType = "ext4";
  };

  # fileSystems."/mnt/backups" = {
  #   device = "/dev/disk/by-uuid/c96682d8-ff4e-4283-944e-7c156ba6ba3d";
  #   fsType = "ext4";
  # };

  fileSystems."/mnt/personal" = {
    device = "/dev/disk/by-uuid/a49327d1-1ed6-4a54-b0bb-d4ffe6071e8c";
    fsType = "ext4";
  };

  # fileSystems."/mnt/misc" = {
  #   device = "/dev/disk/by-uuid/e74bb537-dcb9-4346-84e2-aa7c2a5c36a6";
  #   fsType = "ext4";
  # };
  #
  # fileSystems."/mnt/spices" = {
  #   device = "/dev/disk/by-uuid/dae8b17f-0f9a-4d1c-a2f6-b4cd48ea84b2";
  #   fsType = "ext4";
  # };
  #
  # fileSystems."/mnt/repos" = {
  #   device = "/dev/disk/by-uuid/c64c50ac-dd10-4610-82a0-b022537e0e0c";
  #   fsType = "ext4";
  # };

  homelab.vpn = {
    enable = true;
    bindDeluge = true;
    publicKey = "SpMH/p90bg9ZAG6V2DWJQ9csWPVnKcDVppIp9Xul5G8=";
    endpoint = "us-sea.prod.surfshark.com:51820";
    address = "10.14.0.2/16";
    dns = [
      "162.252.172.57"
      "149.154.159.92"
    ];
  };

  nixpkgs.config.allowUnfree = true;

  fonts.packages = [
    inputs.fontpkgs.packages.x86_64-linux.berkeley-mono
  ];

  networking.hostName = "dosa"; # Define your hostname.
  # Pick only one of the below networking options.
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.
  # networking.networkmanager.enable = true;  # Easiest to use and most distros use this by default.

  # Set your time zone.
  time.timeZone = "America/Los_Angeles";

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Select internationalisation properties.
  # i18n.defaultLocale = "en_US.UTF-8";
  # console = {
  #   font = "Lat2-Terminus16";
  #   keyMap = "us";
  #   useXkbConfig = true; # use xkb.options in tty.
  # };

  # Configure keymap in X11
  # services.xserver.xkb.layout = "us";
  # services.xserver.xkb.options = "vgn:e,caps:escape";

  # Enable CUPS to print documents.
  # services.printing.enable = true;

  # Enable sound.
  # hardware.pulseaudio.enable = true;
  # OR
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    jack.enable = true;
  };

  # Enable touchpad support (enabled default in most desktopManager).
  # services.libinput.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.george = {
    isNormalUser = true;
    initialPassword = "abc";
    extraGroups = [ "wheel" ]; # Enable ‘sudo’ for the user.
    packages = with pkgs; [
      nodejs
      clonehero
      zoxide
      waybar
      alacritty
      firefox
      rofi
      dunst
      awww
      libnotify
      spotifast
      cargo
      vesktop
      blender
      btop
      steam
      tmux
      mpv
      imv
      miniserve
      yt-dlp
      pnpm
      obsidian
      google-chrome
      kdePackages.falkon
      kdePackages.kdenlive
      zed-editor
      opencode
      waypipe
      duckdb
      lazygit
      prismlauncher
      codex
    ];
  };

  # Wierd crap needed to allow writing to keychron keyboard
  services.udev.extraRules = ''
    KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{idVendor}=="3434", ATTRS{idProduct}=="0a13", MODE="0660", GROUP="input", TAG+="uaccess", TAG+="udev-acl"
  '';

  # Enable flakes
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    inputs.gt-nvim.packages.${pkgs.stdenv.hostPlatform.system}.default
    wget
    nodejs_22
    kdePackages.dolphin
    qt6.qtwayland
    qt6Packages.qtstyleplugin-kvantum
    kdePackages.breeze
    fzf
    ripgrep
    htop
    wayvnc
    pavucontrol
    inputs.rose-pine-hyprcursor.packages.${pkgs.stdenv.hostPlatform.system}.default
    pkgs.linuxKernel.packages.linux_zen.xone
  ];

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:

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
  # services.greetd = {
  #   enable = false;
  #   settings = rec {
  #     initial_session = {
  #       command = "${pkgs.hyprland}/bin/Hyprland";
  #       user = "george";
  #     };
  #     default_session = initial_session;
  #   };
  # };

  # Enable the X11 windowing system.
  # You can disable this if you're only using the Wayland session.
  services.xserver.enable = false;

  # Enable the ly window manager.
  services.displayManager.ly = {
    enable = true;
    settings = {
      animate = false;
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

  # # Load nvidia driver for Xorg and Wayland
  services.xserver.videoDrivers = [ "nvidia" ];

  hardware = {
    graphics.enable = true;
    nvidia = {
      package = config.boot.kernelPackages.nvidiaPackages.stable;

      # Modesetting is required.
      modesetting.enable = true;

      # Nvidia power management. Experimental, and can cause sleep/suspend to fail.
      # Enable this if you have graphical corruption issues or application crashes after waking
      # up from sleep. This fixes it by saving the entire VRAM memory to /tmp/ instead
      # of just the bare essentials.
      powerManagement.enable = false;

      # Fine-grained power management. Turns off GPU when not in use.
      # Experimental and only works on modern Nvidia GPUs (Turing or newer).
      powerManagement.finegrained = false;

      # Use the NVidia open source kernel module (not to be confused with the
      # independent third-party "nouveau" open source driver).
      # Support is limited to the Turing and later architectures. Full list of
      # supported GPUs is at:
      # https://github.com/NVIDIA/open-gpu-kernel-modules#compatible-gpus
      # Only available from driver 515.43.04+
      # Unlike the proprietary module, it's built by Hydra and cached on
      # cache.nixos.org, so kernel bumps don't force a local rebuild.
      open = true;

      # Enable the Nvidia settings menu,
      # accessible via `nvidia-settings`.
      nvidiaSettings = true;
    };
  };

  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
  };

  # Open ports in the firewall.
  networking.firewall.allowedTCPPorts = [
    57621
    5900
    47984
    47989
    47990
    48010
  ];
  networking.firewall.allowedUDPPorts = [
    5353
    5900
    {
      from = 47998;
      to = 48000;
    }
    {
      from = 8000;
      to = 8010;
    }
  ];
  # Or disable the firewall altogether.
  networking.firewall.enable = false;

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "24.05"; # Did you read the comment?

}
