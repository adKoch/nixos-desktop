{
  inputs,
  outputs,
  lib,
  config,
  pkgs,
  pkgs-unstable,
  firefox-addons-allowUnfree,
  ...
}: {
  imports = [
    ./programs/editor.nix
    ./programs/claude-code.nix
    ./programs/claude-desktop.nix
    ./programs/chatgpt-desktop.nix
    # ./programs/zcode.nix  # disabled for now; uncomment to reinstall
    ./programs/codex.nix
    ./programs/lmstudio.nix
    ./programs/mistral-vibe.nix
    ./programs/goose.nix
    ./programs/hermes.nix
    ./programs/herdr.nix
    ./programs/opencode.nix
    ./programs/tinfoil.nix
    ./programs/terminal.nix
    ./programs/itil.nix
  ];

  # Enable bash in home-manager to auto-source session variables
  programs.bash.enable = true;

  home.sessionPath = [
    "$HOME/.local/bin"
  ];

  home.shellAliases = {
    nd = "nix develop";
    sops-encrypt = "sops -e -i";
  };

  programs.firefox = {
    enable = true;

    # 26.05 moved the default to $XDG_CONFIG_HOME/mozilla/firefox. The real
    # 1.7G profile still lives in ~/.mozilla/firefox, and Firefox itself reads
    # from there -- letting the default move would strand every managed
    # extension and setting in a directory the browser never looks at.
    configPath = ".mozilla/firefox";
    profiles.default = {
      extensions = {
        packages = with firefox-addons-allowUnfree; [
          bitwarden
          ublock-origin
          return-youtube-dislikes
          youtube-shorts-block
          betterttv
          instapaper-official
        ];
      };

      settings = {
        "browser.startup.homepage" = "https://adkoch.github.io/browser-startup-page/?config=office";
        # RFP randomizes canvas extraction, which corrupts copied canvas images.
        "privacy.resistFingerprinting" = false;
        "extensions.autoDisableScopes" = 0;
        "extensions.enabledScopes" = 15;
      };
    };
  };

  home.packages = (with pkgs; [
    # Text Editor
    xed-editor

    # Browser
    google-chrome

    # Communication & Media
    discord
    spotify
    spicetify-cli
    proton-vpn
    protonmail-desktop

    # Development
    git
    github-cli
    code-cursor
    # Antigravity 2.0 orchestration app + agy CLI. Both come from the same
    # pinned flake as nixpkgs has no app, and its CLI lags (1.1.24 vs 1.2.2);
    # sourcing both here also avoids two agy binaries competing on PATH.
    inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity-cli
    alejandra
    forgejo
    podman-compose
    gcc
    gnumake

    # Gaming — Path of Building (PoB 1/2 build planner).
    # Wrapped to force the NVIDIA GPU adapter: wgpu otherwise selects a mesa
    # software Vulkan device and renders a black screen (single-GPU NVIDIA box).
    # Uses the unstable 0.2.18 runtime so the bundled PoB data can self-update.
    (symlinkJoin {
      name = "rusty-path-of-building-wrapped";
      paths = [ pkgs-unstable.rusty-path-of-building ];
      nativeBuildInputs = [ makeWrapper ];
      postBuild = ''
        wrapProgram $out/bin/rusty-path-of-building \
          --set-default WGPU_ADAPTER_NAME NVIDIA
      '';
    })

    # 3D Printing
    bambu-studio

    # Office Suite
    libreoffice
    gimp

    # Work
    hubstaff

    # Utilities
    blueman
    appimage-run
    sox

    (pkgs.writeShellScriptBin "start-audiobookshelf" ''
      CONFIG_DIR="$HOME/.config/audiobookshelf"
      mkdir -p "$CONFIG_DIR/config" "$CONFIG_DIR/metadata"
      echo "Starting Audiobookshelf on http://localhost:8000..."
      echo "Config: $CONFIG_DIR/config"
      echo "Metadata: $CONFIG_DIR/metadata"
      PORT=8000 \
      CONFIG_PATH="$CONFIG_DIR/config" \
      METADATA_PATH="$CONFIG_DIR/metadata" \
      ${pkgs.audiobookshelf}/bin/audiobookshelf
    '')
  ]) ++ (with pkgs-unstable; [
    claude-code
    codex
    uv
    nixd
    nil
  ]);

  # Discord writes this autostart file itself, pointing Exec at the unwrapped
  # inner binary. That bypasses the Nix wrapper, so libpulseaudio is missing
  # from LD_LIBRARY_PATH, Chromium falls back to its ALSA backend, and mic
  # capture fails with "microphone access denied". Own the file instead.
  xdg.configFile."autostart/discord.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Discord
    Exec=${config.home.profileDirectory}/bin/discord
    Icon=discord
    Comment=Text and voice chat for gamers.
    Terminal=false
    X-GNOME-Autostart-enabled=true
  '';

  programs.git = {
    enable = true;
  };

  services.gpg-agent.enableSshSupport = false;

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings."*" = {
      addKeysToAgent = "yes";
    };
  };

  # Disable XFCE panel
  xfconf.settings = {
    xfce4-panel = {
      panels = [ ];
    };
  };

  home.activation.setupSopsAgeKey = lib.hm.dag.entryAfter ["writeBoundary"] ''
    if [ ! -f "$HOME/.config/sops/age/keys.txt" ]; then
      if [ -f "$HOME/.ssh/id_ed25519" ]; then
        $DRY_RUN_CMD mkdir -p $VERBOSE_ARG "$HOME/.config/sops/age"
        # We use a subshell to capture output and avoid redirection issues with $DRY_RUN_CMD if we were using it for everything
        # but here we just run the command directly if not dry run.
        if [ -z "$DRY_RUN_CMD" ]; then
          ${pkgs.ssh-to-age}/bin/ssh-to-age -private-key -i "$HOME/.ssh/id_ed25519" > "$HOME/.config/sops/age/keys.txt"
          chmod 600 "$HOME/.config/sops/age/keys.txt"
        else
          echo "$DRY_RUN_CMD ssh-to-age -private-key -i $HOME/.ssh/id_ed25519 > $HOME/.config/sops/age/keys.txt"
        fi
      fi
    fi
  '';
}
