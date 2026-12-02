# home/hosts/maple.nix: David's home on maple (personal)
{ pkgs, ... }:

{
  imports = [ ../common.nix ];

  programs.git = {
    settings.user.email = "davidmjacob86@gmail.com";
    signing.key = "7AF135FF74247E22";   # maple's own GPG key
  };

  home = {
    # Personal-only apps (not on the work laptop).
    packages = with pkgs; [
      anki   # flashcards with spaced repetition
    ];

    # The Home Manager release this machine was first set up with. Never change it.
    stateVersion = "26.11";
  };
}
