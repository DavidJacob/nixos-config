# hosts/work: ThinkPad T14 Gen 7 (AMD Ryzen PRO 250, 32 GB). Famedly work laptop.
{ inputs, lib, pkgs, ... }:

{
  imports = [
    ../../modules/disk-layout.nix

    # Famedly's required settings: ClamAV, Fleet device management (orbit),
    # signed git commits, and Lix as the Nix implementation.
    inputs.famedly-nixos.nixosModules.default

    # nixos-hardware has no T14 Gen 7 profile yet, so use the general ThinkPad
    # and laptop ones. Check for a specific profile later:
    #   https://github.com/NixOS/nixos-hardware/tree/master/lenovo/thinkpad/t14
    inputs.nixos-hardware.nixosModules.lenovo-thinkpad   # TrackPoint, laptop defaults

    # AMD Ryzen PRO 250 with Radeon 780M graphics
    inputs.nixos-hardware.nixosModules.common-cpu-amd         # Microcode
    inputs.nixos-hardware.nixosModules.common-cpu-amd-pstate  # modern CPU power management
    inputs.nixos-hardware.nixosModules.common-gpu-amd         # Radeon drivers, early display at boot
  ]
  # Created during installation (see INSTALL.md). Until then the config still
  # evaluates, so it can be checked from another machine.
  ++ lib.optional (builtins.pathExists ./hardware-configuration.nix) ./hardware-configuration.nix;

  # ---------- Disk ----------
  # Equal to system RAM
  my.disk.swapSize = "32G";

  # ---------- Famedly ----------
  # Fleet enrollment: orbit reads its secret from an encrypted systemd
  # credential when it starts, so the system installs and boots without it.
  # Add it after install (the key is on Famedly's Notion hardware page):
  #   echo '<enroll-key>' | sudo systemd-creds encrypt - /etc/credstore.encrypted/fleet-enroll-key
  #   sudo systemctl restart orbit
  # Nothing secret goes into this repo.

  # Optional: Famedly's binary cache. Needs a Cachix token in /etc/nix/netrc
  # (see github.com/famedly/famedly-nixos#cachix) before switching it on.
  # famedly-cachix.enable = true;
  # nix.extraOptions = ''
  #   netrc-file = /etc/nix/netrc
  # '';

  # ---------- devenv binary cache ----------
  # devenv (installed in home/hosts/work.nix) gets most of its pre-built
  # packages from its own public Cachix cache. Only root or `trusted-users` may
  # add caches, so declare this one here instead of making David a trusted user
  # (that would be root-equivalent). `extra-` keeps cache.nixos.org as well.
  # Public cache: no account or token needed. Key from
  # https://cachix.org/api/v1/cache/devenv (also on https://devenv.cachix.org).
  nix.settings = {
    extra-substituters = [ "https://devenv.cachix.org" ];
    extra-trusted-public-keys = [ "devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw=" ];
  };

  # ---------- Docker ----------
  # Needed by famedly-platform, whose local cluster is kind (Kubernetes inside
  # Docker containers) driven by Tilt. Podman and rootless Docker were skipped:
  # kind's support there is experimental, and the platform binds ports 80/443.
  virtualisation.docker = {
    enable = true;
    # Weekly `docker system prune`: removes stopped containers, unused networks
    # and dangling images. Limited to things older than a week, and never kind's
    # cluster containers: a stopped kind cluster would otherwise be deleted.
    # Volumes are never touched.
    autoPrune = {
      enable = true;
      flags = [
        "--filter" "until=168h"
        "--filter" "label!=io.x-k8s.kind.cluster"
      ];
    };
  };
  # The docker group lets you use docker (and kind/Tilt) without sudo. Note:
  # that's effectively root access, since a container can mount `/`. Accepted
  # because the platform tooling needs it. Takes effect after logging in again.
  # (Added to the groups set in modules/common.nix; NixOS merges the lists.)
  users.users.david.extraGroups = [ "docker" ];

  # ---------- YubiKey ----------
  services.pcscd.enable = true;                            # smartcard service GnuPG uses
  environment.systemPackages = [ pkgs.yubikey-manager ];   # ykman: YubiKey settings

  # The NixOS release this machine was first installed with. Set it once at
  # install time (nixos-generate-config prints it), then never change it.
  system.stateVersion = "26.11";
}
