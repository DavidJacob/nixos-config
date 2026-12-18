# home/hosts/maple.nix: David's home on maple (personal)
{ pkgs, ... }:

{
  imports = [ ../common.nix ];

  programs.git = {
    settings.user.email = "davidmjacob86@gmail.com";
    signing.key = "7AF135FF74247E22";   # maple's own GPG key
  };

  # mpv: a lightweight, keyboard-driven video player (personal laptops only).
  # Home Manager installs it and writes ~/.config/mpv/mpv.conf from `config`.
  programs.mpv = {
    enable = true;
    config = {
      hwdec = "auto-safe";            # decode video on the GPU when it's known to work (saves battery)
      vo = "gpu-next";                # mpv's newer, better-quality video output
      save-position-on-quit = true;   # reopen a file where you left off
    };
  };

  # Anki: flashcards with spaced repetition (personal laptops only).
  # Home Manager's module (instead of a plain package) lets Nix install add-ons:
  # it builds Anki with the listed add-ons already inside. These can't be
  # updated or removed from Anki's add-on menu; change this list instead.
  programs.anki = {
    enable = true;
    addons = [
      pkgs.ankiAddons.anki-connect   # local HTTP API (127.0.0.1:8765) so other apps can add/read cards
    ];
    # AnkiWeb login. This module makes prefs21.db read-only, so a login made in Anki
    # is forgotten on restart; Anki reads these two files when the profile opens instead.
    # They're plain strings (not Nix paths) so the secrets never enter the Nix store.
    # Create both with `install -m 600`: one line each, AnkiWeb email and sync key.
    profiles."User 1".sync = {
      usernameFile = "/home/david/.local/share/Anki2/sync-username";
      keyFile = "/home/david/.local/share/Anki2/sync-key";
    };
  };

  home = {
    # Personal-only apps (not on the work laptop).
    packages = with pkgs; [
      xournalpp  # handwritten notes and PDF annotation (pen/stylus friendly)
      skills     # vercel-labs CLI to find and install agent skills (`skills add …`)
    ];

    # The Home Manager release this machine was first set up with. Never change it.
    stateVersion = "26.11";
  };
}
