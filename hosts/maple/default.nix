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

  # Only port 80 is opened; Jellyfin's own port 8096 stays closed to the
  # network, so everything goes through Caddy.
  networking.firewall.allowedTCPPorts = [ 80 ];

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
