{
  description = "My NixOS configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager.url = "github:nix-community/home-manager/release-26.05";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    firefox-addons = {
      url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    hermes-agent = {
      url = "github:NousResearch/hermes-agent";
    };

    antigravity-nix = {
      url = "github:jacopone/antigravity-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # itil (programs/itil.nix): pinned to a release tag; bump the tag to upgrade.
    itil-mngr = {
      url = "github:adKoch/itil-mngr/v0.3.1";
    };
  };

  outputs = {
    self,
    nixpkgs,
    nixpkgs-unstable,
    home-manager,
    firefox-addons,
    sops-nix,
    hermes-agent,
    antigravity-nix,
    itil-mngr,
  } @ inputs: {
    inherit (self) outputs;
    nixosConfigurations.desktop = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./configuration.nix
        sops-nix.nixosModules.sops
        home-manager.nixosModules.home-manager
        {
          nixpkgs.config.allowUnfree = true;
          nixpkgs.config.allowUnfreePredicate = pkg:
            builtins.elem (nixpkgs.lib.getName pkg) [
              "betterttv"
              "lmstudio"
              "opencode"
            ];
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.users.adam = import ./home.nix;
          home-manager.extraSpecialArgs = {
            inherit inputs;
            pkgs-unstable = import nixpkgs-unstable {
              system = "x86_64-linux";
              config.allowUnfree = true;
            };
            firefox-addons-allowUnfree = (import nixpkgs {
              system = "x86_64-linux";
              config.allowUnfree = true;
              overlays = [ firefox-addons.overlays.default ];
            }).firefox-addons;
          };
          home-manager.backupFileExtension = "backup";
        }
      ];
      specialArgs = {
        inherit inputs;
        pkgs-unstable = import nixpkgs-unstable {
          system = "x86_64-linux";
          config.allowUnfree = true;
          overlays = [
            (final: prev: {
              mistral-vibe = prev.mistral-vibe.overridePythonAttrs (old: {
                doCheck = false;
                # rustPlatform.cargoSetupHook now exports AWS_LC_SYS_USE_SYSTEM=1
                # (nixpkgs 44cddf92), but vibe-rs doesn't list aws-lc, so
                # aws-lc-sys panics instead of building its vendored copy.
                # Drop once nixpkgs adds it upstream, as it has for codex.
                passthru = old.passthru // {
                  vibe-rs = old.passthru.vibe-rs.overrideAttrs (o: {
                    buildInputs = (o.buildInputs or [ ]) ++ [ final.aws-lc ];
                  });
                };
              });
            })
          ];
        };
      };
    };
  };
}
