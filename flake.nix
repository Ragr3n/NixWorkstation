{
  description = "Encrypted, Secure Boot NixOS laptop (T480) and the NixOS VM it hosts";

  inputs = {
    # The "stable" channel in hosts/<name>/host.nix.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # The "unstable" channel in hosts/<name>/host.nix.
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
    # Secrets, decrypted at boot; see modules/nixos/secrets.nix.
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs:
    let
      inherit (inputs.nixpkgs) lib;
      pkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;

      # Each channel's nixpkgs and its matching Home Manager.
      channels = {
        stable = { inherit (inputs) nixpkgs home-manager; };
        unstable = {
          nixpkgs = inputs.nixpkgs-unstable;
          home-manager = inputs.home-manager-unstable;
        };
      };

      # Every directory in hosts/ is a host. Its name is the flake attribute and
      # the hostname, and its host.nix picks the channel.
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
            ./modules/nixos
            ./hosts/${name}
            {
              networking.hostName = name;
              home-manager = {
                useGlobalPkgs = true;
                useUserPackages = true;
                extraSpecialArgs = { inherit inputs; };
                sharedModules = [ ./modules/home-manager ];
                backupFileExtension = "bak";
              };
            }
          ];
        };
    in
    {
      nixosConfigurations = lib.mapAttrs mkHost
        (lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./hosts));

      # `nix flake check`: no secrets, keys or other sensitive data in the clear
      # in what git tracks; the same checks as the pre-commit hook.
      checks.x86_64-linux.secrets = pkgs.runCommand "check-secrets" { } ''
        ${lib.getExe (pkgs.callPackage ./scripts/check-secrets.nix { })} ${inputs.self}
        touch $out
      '';

      # Helper scripts, run with `nix run .#<name>`. See the scripts for details.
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
        };
    };
}
