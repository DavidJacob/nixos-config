# hosts/maple: Acer Swift 3 (SF314-59), Intel Iris Xe. Personal laptop.
{ pkgs, lib, ... }:

{
  imports = [
    ../../modules/disk-layout.nix
  ]
  # Created during installation (see INSTALL.md)
  ++ lib.optional (builtins.pathExists ./hardware-configuration.nix) ./hardware-configuration.nix;

  # ---------- Disk ----------
  # At least the RAM size, for hibernation (check with free -h)
  my.disk.swapSize = "16G";

  # ---------- Intel Iris Xe graphics ----------
  hardware.graphics.extraPackages = with pkgs; [
    intel-media-driver   # hardware video decoding
    vpl-gpu-rt           # Intel QuickSync, used by Jellyfin to convert video on the GPU
  ];

  # ---------- Mullvad VPN ----------
  services.mullvad-vpn = {
    enable = true;       # the daemon with the `mullvad` command
    gui.enable = true;   # app tray icon
  };

  # LocalSend: send files to nearby phones and computers on the same Wi-Fi
  # (like AirDrop). Also opens port 53317 in the firewall so others can find
  # this machine and send to it.
  programs.localsend.enable = true;

  # ---------- Jellyfin media server ----------
  # Streams the movies and TV on the external drive to other devices at home.
  # Open http://maple.fritz.box (or maple's IP) from another computer.
  # Libraries, accounts and scheduled tasks are set in Jellyfin's own web
  # page and stored in /var/lib/jellyfin, not here. See docs/notes.md.

  # Runs as its own `jellyfin` user and starts at boot.
  services.jellyfin.enable = true;

  # Lets Jellyfin use the Intel GPU (/dev/dri) to convert video quickly.
  users.users.jellyfin.extraGroups = [ "render" "video" ];

  # The external USB drive (ext4, label "media"), always at /srv/media.
  # Found by its UUID, so any USB port works. Without this entry it would be
  # mounted under /run/media/david, which only David's user can open.
  fileSystems."/srv/media" = {
    device = "/dev/disk/by-uuid/9b96a036-2640-4766-b89b-6fdb6d1554b9";
    fsType = "ext4";
    options = [
      "nofail"                        # boot normally when the drive isn't plugged in
      "x-systemd.automount"           # mount it as soon as something opens /srv/media
      "x-systemd.device-timeout=5s"   # don't wait long at boot for a missing drive
      "nosuid" "nodev" "noexec"       # it only holds video: no programs or device files
    ];
  };

  # Caddy passes requests on port 80 to Jellyfin (port 8096), so no port
  # number is needed in the address. "http://" means: answer any name or IP
  # on port 80, with no HTTPS certificate.
  services.caddy = {
    enable = true;
    virtualHosts."http://".extraConfig = ''
      reverse_proxy 127.0.0.1:8096
    '';
  };

  # Ports opened to the network:
  #   80:  Caddy, i.e. Jellyfin (its own port 8096 stays closed, so
  #        everything goes through Caddy)
  #   445: Samba, the network share below
  networking.firewall.allowedTCPPorts = [ 80 445 ];

  # ---------- Network share for the media drive (Samba) ----------
  # Shares /srv/media as `media`, so the Mac that rips DVDs/Blu-rays can save
  # into Movies/ and TV/ directly (Finder: smb://192.168.178.22/media).
  # Samba is the standard Windows/macOS file-sharing protocol (SMB).
  # Login is David's user with a separate Samba password, set once on maple
  # with `sudo smbpasswd -a david` (stored in /var/lib/samba, not in Nix).
  services.samba = {
    enable = true;
    # nmbd answers old Windows "network neighbourhood" name lookups; macOS
    # doesn't need it, so it's off and its ports (137/138) stay closed.
    nmbd.enable = false;
    settings = {
      global = {
        "server string" = "maple";
        # Only answer computers on the home network (FRITZ!Box range) and
        # maple itself, even when maple is on another Wi-Fi.
        "hosts allow" = "192.168.178. 127.0.0.1";
        "hosts deny" = "0.0.0.0/0";
        "map to guest" = "never";     # no anonymous access, login required
        # Makes macOS work well with Samba: Finder metadata is stored in
        # extended attributes instead of extra "._name" files.
        "vfs objects" = "catia fruit streams_xattr";
        "fruit:metadata" = "stream";
        "fruit:model" = "MacSamba";
        "fruit:posix_rename" = "yes";
        "fruit:wipe_intentionally_left_blank_rfork" = "yes";
        "fruit:delete_empty_adfiles" = "yes";
      };
      media = {
        path = "/srv/media";
        "valid users" = "david";      # only David may log in
        "read only" = "no";
        browseable = "yes";
        # New files belong to David and are readable by Jellyfin (which runs
        # as its own user and only needs to read).
        "force user" = "david";
        "create mask" = "0644";
        "directory mask" = "0755";
        # Finder drops a hidden .DS_Store into every folder it opens; keep
        # those off the drive so the media folders stay clean.
        "veto files" = "/.DS_Store/";
        "delete veto files" = "yes";
      };
    };
  };

  # ---------- Printing (HP LaserJet P1102w over USB) ----------
  # CUPS is the Linux print system: apps send jobs to it, and it translates
  # them for the printer with a driver. foo2zjs is an open-source driver that
  # speaks this printer's language (ZJS). HP's own driver (hplip) is
  # deliberately not used: for this printer it needs HP's closed plugin.
  # The printer's Wi-Fi was unreliable, so maple prints over USB only (see
  # docs/notes.md).
  services.printing = {
    enable = true;
    drivers = [ pkgs.foo2zjs ];
  };

  # The USB queue, declared so it's always there. CUPS only talks to the
  # printer when a job is sent, so it's fine that the cable isn't always
  # plugged in: jobs wait in the queue until it is.
  hardware.printers = {
    ensurePrinters = [
      {
        name = "LaserJet-USB";   # e.g. `lp -d LaserJet-USB file.pdf`
        description = "HP LaserJet P1102w (USB)";
        # CUPS's own USB backend finds the printer by its serial number.
        deviceUri = "usb://HP/LaserJet%20Professional%20P1102w?serial=000000000Q924ZMKPR1a";
        model = "HP-LaserJet_Pro_P1102w.ppd.gz";   # from foo2zjs
        ppdOptions.PageSize = "A4";                 # the driver defaults to Letter
      }
    ];
    ensureDefaultPrinter = "LaserJet-USB";   # pre-selected in print dialogs
  };

  # The NixOS release this machine was first installed with. Set it once at
  # install time, then never change it.
  system.stateVersion = "26.11";
}
