# Home: every file under home/ becomes a symlink into ~/.dotfiles (edits apply without a rebuild),
# then scripts/setup.sh does the steps Nix cannot (seeded configs, MCP registration, skills hub).
{ ... }:
let
  user = "rgllm";
  dotfiles = "/Users/${user}/.dotfiles";
in
{
  home-manager.useGlobalPkgs = true;
  home-manager.backupFileExtension = "hm-backup";

  home-manager.users.${user} = { config, lib, pkgs, ... }:
    let
      root = toString ../home;
      relative = path: lib.removePrefix "${root}/" (toString path);
      files = map relative (lib.filter (f: baseNameOf f != ".DS_Store") (lib.filesystem.listFilesRecursive ../home));
    in
    {
      home.stateVersion = "25.05";

      home.file = lib.genAttrs files (rel: {
        source = config.lib.file.mkOutOfStoreSymlink "${dotfiles}/home/${rel}";
      }) // {
        # zsh plugin Homebrew does not package; ~/.zshrc sources it from here
        ".local/share/zsh/fzf-tab".source = "${pkgs.zsh-fzf-tab}/share/fzf-tab";
      };

      home.activation.setup = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        run /bin/bash ${dotfiles}/scripts/setup.sh || echo "scripts/setup.sh failed; re-run it by hand"
      '';
    };
}
