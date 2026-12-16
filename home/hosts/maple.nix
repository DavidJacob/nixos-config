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

  home = {
    # Personal-only apps (not on the work laptop).
    packages = with pkgs; [
      anki       # flashcards with spaced repetition
      xournalpp  # handwritten notes and PDF annotation (pen/stylus friendly)
    ];

    # The Home Manager release this machine was first set up with. Never change it.
    stateVersion = "26.11";
  };
}
