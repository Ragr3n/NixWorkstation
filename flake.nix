{
  description = "Encrypted, Secure Boot NixOS laptop (T480) and the NixOS VM it hosts";

  inputs = {
    # The "stable" channel in host.nix
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # The "unstable" channel in host.nix
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager-unstable = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    disko = {
      url = "github:nix-community/disko/latest";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Not following our nixpkgs, as its README asks.
    proxmox-nixos.url = "github:SaumonNet/proxmox-nixos";
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs:
    let
      inherit (inputs.nixpkgs) lib;
      pkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;

      channels = {
        stable = { inherit (inputs) nixpkgs home-manager; };
        unstable = {
          nixpkgs = inputs.nixpkgs-unstable;
          home-manager = inputs.home-manager-unstable;
        };
      };

      # Every folder in hosts/ is a host; its host.nix picks the channel.
      mkHost = name: _:
        let
          host = import ./hosts/${name}/host.nix;
          inherit (channels.${host.channel}
            or (throw "hosts/${name}/host.nix: channel must be \"stable\" or \"unstable\""))
            nixpkgs home-manager;
        in
        nixpkgs.lib.nixosSystem {
          specialArgs = { inherit inputs; };
          modules = [
            inputs.disko.nixosModules.disko
            inputs.lanzaboote.nixosModules.lanzaboote
            inputs.sops-nix.nixosModules.sops
            home-manager.nixosModules.home-manager
            ./modules
            ./hosts/${name}
            {
              networking.hostName = name;
              home-manager = {
                useGlobalPkgs = true;
                useUserPackages = true;
                extraSpecialArgs = { inherit inputs; };
                backupFileExtension = "bak";
              };
            }
          ];
        };
    in
    {
      nixosConfigurations = lib.mapAttrs mkHost
        (lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./hosts));

      # The same secret checks as the pre-commit hook
      checks.x86_64-linux.secrets = pkgs.runCommand "check-secrets" { } ''
        ${lib.getExe (pkgs.callPackage ./scripts/check-secrets.nix { })} ${inputs.self}
        touch $out
      '';

      # n-<name> runs these from any folder (modules/base).
      apps.x86_64-linux =
        let
          app = description: script: {
            type = "app";
            program = lib.getExe script;
            meta = { inherit description; };
          };
        in
        {
          new-module = app "Make a new module with its workstation.<name>.enable option"
            (pkgs.writers.writePython3Bin "new-module" {
              flakeIgnore = [ "E501" ]; # long lines
            } (builtins.readFile ./scripts/new-module.py));

          secrets = app "Edit a host's secrets, keeping the post-quantum keys in step"
            (pkgs.writeShellApplication {
              name = "secrets";
              runtimeInputs = [ pkgs.git pkgs.jq pkgs.sops ];
              text = builtins.readFile ./scripts/secrets.sh;
            });

          bootstrap-vm = app "Make a VM on libvirt or Proxmox and install it"
            (pkgs.writeShellApplication {
              name = "bootstrap-vm";
              runtimeInputs = [
                pkgs.git
                (pkgs.writeShellApplication {
                  name = "proxmox-vm";
                  runtimeInputs = [ pkgs.git pkgs.jq pkgs.sops
                    (inputs.proxmox-nixos.packages.x86_64-linux.nixmoxer.overridePythonAttrs (old: {
                      patches = (old.patches or [ ]) ++ [ ./scripts/nixmoxer-wait-for-upload.patch ];
                    })) ];
                  text = builtins.readFile ./scripts/proxmox-vm.sh;
                })
                (pkgs.writeShellApplication {
                  name = "libvirt-vm";
                  runtimeInputs = [ pkgs.git pkgs.jq pkgs.libvirt pkgs.virt-manager pkgs.virt-viewer ];
                  text = builtins.readFile ./scripts/libvirt-vm.sh;
                })
              ];
              text = builtins.readFile ./scripts/bootstrap-vm.sh;
            });

          deploy = app "Build a host here and switch it to the build over SSH"
            (pkgs.writeShellApplication {
              name = "deploy";
              runtimeInputs = [ pkgs.git pkgs.nixos-rebuild ];
              text = ''
                if [ $# -lt 1 ] || [ $# -gt 2 ]; then
                  echo "usage: n-deploy <host> [<ssh address>]  (default address: <host>)" >&2
                  exit 2
                fi
                cd "$(git rev-parse --show-toplevel)"
                exec nixos-rebuild switch --flake ".#$1" --target-host "''${2:-$1}" --sudo
              '';
            });
        };
    };
}
