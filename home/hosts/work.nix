# home/hosts/work.nix: David's home on the Famedly work laptop
{ lib, pkgs, ... }:

{
  imports = [ ../common.nix ];

  programs = {
    git = {
      # The work email lives in ~/.config/git/work-identity (not in this repo)
      includes = [ { path = "~/.config/git/work-identity"; } ];
      signing.key = "A7BBC8836C99A3BC";   # Famedly YubiKey
    };

    # k9s: terminal UI for Kubernetes clusters. Enabling it here installs k9s
    # and writes ~/.config/k9s/config.yaml (read-only file, change it here).
    k9s = {
      enable = true;
      settings.k9s = {
        # Block anything that changes a cluster (delete, edit, scale, shell…).
        # For a session where you really need to change things: k9s --write
        readOnly = true;
        # Don't ask GitHub for new versions at every start; Nix picks the version
        skipLatestRevCheck = true;
      };
    };

    # Ctrl+F: fuzzy-pick a git repo in ~/famedly, then cd into it and open nvim.
    # Works like fzf's Ctrl+R / Ctrl+T (set up in home/zsh.nix). The preview
    # shows the repo's latest commits. It runs a normal `cd … && nvim` command
    # line, so it lands in your history and direnv loads the repo's
    # environment (e.g. devenv) before nvim starts. After quitting nvim you're
    # still in the repo folder. Replaces zsh's default Ctrl+F (cursor one
    # character right, same as →); → still accepts autosuggestions.
    zsh.initContent = ''
      famedly-repo-widget() {
        local dir repo
        repo="$(
          for dir in ~/famedly/*(/N); do              # (/N): folders only, none is fine
            [[ -e "$dir/.git" ]] && print -r -- "''${dir:t}"   # :t = folder name only
          done | fzf --height=40% --reverse --prompt='famedly> ' \
            --preview='git -C ~/famedly/{} log --oneline --color=always -15'
        )"
        if [[ -z "$repo" ]]; then   # Esc or Ctrl+C: nothing picked
          zle reset-prompt
          return
        fi
        BUFFER="cd ~/famedly/''${(q)repo} && nvim"   # (q): quote odd characters
        zle accept-line
      }
      zle -N famedly-repo-widget
      bindkey '^F' famedly-repo-widget
    '';

    # Make `use devenv` work in any project's .envrc. devenv's direnv functions
    # come from `devenv direnvrc`; projects made by `devenv init` load them in
    # their own .envrc, but some only say `use devenv`. They aren't loaded for
    # every project, because three helpers have the same names as nix-direnv's
    # (used by `use flake`). This stub loads the real ones only when a project
    # calls `use devenv`: direnv runs each .envrc in its own bash, so other
    # projects are unaffected. The real use_devenv then replaces this stub.
    direnv.stdlib = ''
      use_devenv() {
        eval "$(devenv direnvrc)"
        use_devenv "$@"
      }
    '';
  };

  home = {
    # Let GnuPG reach the YubiKey through pcscd, so gpg and ykman can share it
    file.".gnupg/scdaemon.conf".text = ''
      disable-ccid
      pcsc-shared
    '';

    # Work-only apps and tools
    packages = with pkgs; [
      kubectl         # kubernetes CLI
      kubelogin-oidc  # Allow kubectl to authenticate via OIDC
      opentofu        # infrastructure as code, open-source Terraform fork (command: tofu)
      terragrunt      # wrapper around OpenTofu/Terraform for multi-environment setups
      devenv          # per-project dev environments (devenv.nix); its cache is set in hosts/work/default.nix
      docker-credential-helpers  # docker-credential-secretservice: `docker login` passwords go to GNOME Keyring

      # `famedly-pull [folder]`: pull every repo in ~/famedly (fast-forward
      # only, skips repos with local changes) and summarise what came in. See
      # scripts/famedly-pull.sh. writeShellApplication checks it with
      # shellcheck at build time. git comes from PATH, so it uses your normal
      # git and its gh login for the HTTPS remotes.
      (writeShellApplication {
        name = "famedly-pull";
        text = builtins.readFile ../../scripts/famedly-pull.sh;
      })

      # Element (Matrix). Pre-built Element plus a small wrapper that adds the
      # keyring flag (no source build)
      (pkgs.symlinkJoin {
        name = "element-desktop";
        paths = [ pkgs.element-desktop ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/element-desktop --add-flags "--password-store=gnome-libsecret"
        '';
      })
    ];

    # Docker registry logins: famedly-platform requires a credential store
    # (`credsStore`) so `docker login` keeps passwords in GNOME Keyring instead
    # of in ~/.docker/config.json. `docker login` writes that file itself, so it
    # can't be a read-only Home Manager link. Instead, on rebuild, create it
    # with credsStore only if it doesn't exist yet; an existing file is left
    # alone, with a warning if it has no credsStore.
    activation.dockerCredsStore = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      docker_config="$HOME/.docker/config.json"
      if [[ ! -e "$docker_config" ]]; then
        run mkdir -p -m 700 "$HOME/.docker"
        run install -m 600 ${pkgs.writeText "docker-config.json" (builtins.toJSON { credsStore = "secretservice"; })} "$docker_config"
      elif ! grep -q '"credsStore"' "$docker_config"; then
        warnEcho "$docker_config has no credsStore; add \"credsStore\": \"secretservice\" (famedly-platform needs it)"
      fi
    '';

    # The Home Manager release this machine was first set up with. Never change it.
    stateVersion = "26.11";
  };
}
