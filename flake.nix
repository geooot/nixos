{
  description = "Nixos config flake";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    stylix = {
      url = "github:nix-community/stylix/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # impermanence = {
    #   url = "github:nix-community/impermanence";
    # };

    apple-fonts = {
      url = "github:Lyndeno/apple-fonts.nix";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-hardware = {
      url = "github:NixOS/nixos-hardware/master";
    };

    xremap-flake = {
      url = "github:xremap/nix-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rose-pine-hyprcursor = {
      url = "github:ndom91/rose-pine-hyprcursor";
    };

    # hyprland = {
    #   url = "github:hyprwm/Hyprland/v0.54.3";
    #   inputs.nixpkgs.follows = "nixpkgs";
    # };
    #
    gt-nvim = {
      url = "github:geooot/gt-nix-cats-nvim-config";
    };

    # Private flakes
    habit = {
      url = "git+ssh://git@github.com/geooot/habit.git?ref=main";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    fontpkgs = {
      url = "git+file:///home/george/github.com/geooot/fonts";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    geooot-com = {
      url = "git+file:///home/george/github.com/geooot/geooot.com";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.cranium.url = "git+file:///home/george/cranium";
    };

  };

  outputs =
    {
      self,
      stylix,
      nixpkgs,
      disko,
      fontpkgs,
      nixos-hardware,
      xremap-flake,
      gt-nvim,
      geooot-com,
      ...
    }@inputs:
    let
      inherit (self) outputs;
    in
    {
      nixosConfigurations.dosa = nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit inputs outputs;
        };
        modules = [
          stylix.nixosModules.stylix
          disko.nixosModules.default
          (import ./disko/disko.nix { device = "/dev/nvme0n1"; })

          xremap-flake.nixosModules.default
          ./xremap/configuration.nix
          ./tailscale/configuration.nix
          ./hyprland/configuration.nix
          ./sunshine/configuration.nix
          ./niri/configuration.nix
          # ./plasma6/configuration.nix
          ./stylix/configuration.nix
          ./home-manager/configuration.nix
          ./mdns/configuration.nix
          ./attic/configuration.nix
          ./auto-upgrade/configuration.nix
          ./homelab/configuration.nix
          ./obs-flatpak/configuration.nix
          ./t3code/configuration.nix
          geooot-com.nixosModules.webhook
          ./geooot-webhook/configuration.nix
          ./syncthing/configuration.nix
          ./systems/dosa/hardware-configuration.nix
          ./systems/dosa/configuration.nix

          # inputs.impermanence.nixosModules.impermanence
        ];
      };
      nixosConfigurations.appam = nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit inputs outputs;
        };
        modules = [
          stylix.nixosModules.stylix
          # disko.nixosModules.default
          # (import ./disko/disko.nix { device = "/dev/nvme0n1"; })

          ./systems/appam/hardware-configuration.nix
          ./systems/appam/configuration.nix
          ./hyprland/configuration.nix
          ./niri/configuration.nix
          ./plasma6/configuration.nix
          ./stylix/configuration.nix
          ./home-manager/configuration.nix
          ./mdns/configuration.nix

          # inputs.impermanence.nixosModules.impermanence
        ];
      };
      nixosConfigurations.vada = nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit inputs outputs;
        };
        modules = [
          nixos-hardware.nixosModules.framework-12-13th-gen-intel
          stylix.nixosModules.stylix
          # disko.nixosModules.default
          # (import ./disko/disko.nix { device = "/dev/nvme0n1"; })
          # ./hyprland/configuration.nix
          ./sunshine/configuration.nix
          xremap-flake.nixosModules.default
          ./xremap/configuration.nix
          ./systems/vada/hardware-configuration.nix
          ./systems/vada/configuration.nix
          # ./obs/configuration.nix
          ./obs-flatpak/configuration.nix
          ./hyprland/configuration.nix
          ./niri/configuration.nix
          ./tailscale/configuration.nix
          # ./plasma6/configuration.nix
          ./stylix/configuration.nix
          ./home-manager/configuration.nix
          ./mdns/configuration.nix
          ./hibernation/configuration.nix
          ./sprite/configuration.nix
          ./attic/configuration.nix
          ./syncthing/configuration.nix

          # inputs.impermanence.nixosModules.impermanence
        ];
      };
      nixosConfigurations.idli = nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit inputs outputs;
        };
        modules = [
          stylix.nixosModules.stylix
          ./systems/idli/hardware-configuration.nix
          disko.nixosModules.default
          (import ./disko/disko.nix { device = "/dev/sda"; })
          ./plasma6/configuration.nix
          ./opengamepadui/configuration.nix
          ./systems/idli/configuration.nix
          ./tailscale/configuration.nix
          ./stylix/configuration.nix
          ./home-manager/configuration.nix
          ./mdns/configuration.nix
          ./attic/configuration.nix
          ./caddy/configuration.nix
          ./t3code/configuration.nix
          ./home-assistant/configuration.nix

          # inputs.impermanence.nixosModules.impermanence
        ];
      };
      formatter.aarch64-linux = nixpkgs.legacyPackages.aarch64-linux.nixfmt;
      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixfmt;
    };
}
