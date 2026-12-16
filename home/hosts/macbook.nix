# home/hosts/macbook.nix: David's home on the MacBook (personal)
{ pkgs, ... }:

{
  imports = [ ../common.nix ];

  programs.git = {
    settings.user.email = "davidmjacob86@gmail.com";
    # TODO: after install, create this machine's own GPG key (same steps as on
    # maple), add it to GitHub, and put its ID here:
    #   gpg --list-secret-keys --keyid-format=long
    # signing.key = "XXXXXXXXXXXXXXXX";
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
