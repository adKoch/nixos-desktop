{ inputs, pkgs, ... }: {
  # itil: the local ITSM tool the ctxm itil templates use for work records. Installed once per user, like ctxm,
  # never from a project's dev shell: Claude Code's shells and hooks do not enter `nix develop`.
  # Pinned by the `itil-mngr` input's tag in flake.nix and by flake.lock.
  home.packages = [
    inputs.itil-mngr.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
