# hosts/maple: Acer Swift 3 (SF314-59), Intel Iris Xe. Personal laptop.
{ pkgs, lib, ... }:

let
  # hplip (HP's printer driver and tools) with a typo fixed in its list of
  # models. The HP LaserJet P1102w reports its name as
  # "HP LaserJet Professional P1102w", which hplip looks up as
  # `hp_laserjet_professional_p1102w`. hplip's models.dat spells that entry
  # `hp_laserjet_professional_p_1102w`, so hp-setup, hp-wificonfig and
  # hp-probe never find the printer. This adds a correctly spelled copy of
  # the entry (the original stays, because the driver file is named after
  # it). See docs/notes.md.
  #
  # Downside: changing the package means Nix compiles hplip on this laptop
  # instead of downloading it pre-built (a few minutes on each hplip update).
  # The build stops with a message once hplip fixes the typo itself; then
  # delete this and go back to plain `pkgs.hplip`.
  hplipP1102wFix = pkgs.hplip.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      models=data/models/models.dat
      if grep -q '^\[hp_laserjet_professional_p1102w\]$' $models; then
        echo "hplip now spells the P1102w entry correctly: remove hplipP1102wFix from hosts/maple/default.nix" >&2
        exit 1
      fi
      # Copy the [hp_laserjet_professional_p_1102w] section (up to the next
      # blank line) to the end of the file under the correct name.
      awk '
        /^\[hp_laserjet_professional_p_1102w\]$/ { grab = 1; buf = "[hp_laserjet_professional_p1102w]\n"; print; next }
        grab { buf = buf $0 "\n"; if ($0 == "") grab = 0 }
        { print }
        END { printf "\n%s", buf }
      ' $models > models.tmp
      mv models.tmp $models
      grep -q '^\[hp_laserjet_professional_p1102w\]$' $models
    '';
  });
in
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

  # ---------- Printing (HP LaserJet P1102w over Wi-Fi) ----------
  # CUPS is the Linux print system: apps send jobs to it, and it turns them
  # into what the printer understands using a driver. HP's free driver
  # (hplip) supports the P1102w over the network without HP's closed
  # "plugin". We use our patched copy (hplipP1102wFix, at the top of this
  # file) so HP's tools can find the printer.
  services.printing = {
    enable = true;
    drivers = [ hplipP1102wFix ];
  };

  # The printer itself, declared here so no `hp-setup` is needed. NixOS adds
  # (or updates) this print queue in CUPS on every rebuild.
  # The printer must keep its address: it's reserved in the FRITZ!Box.
  hardware.printers = {
    ensurePrinters = [
      {
        name = "LaserJet";                            # queue name, e.g. `lp -d LaserJet file.pdf`
        description = "HP LaserJet Professional P1102w";
        deviceUri = "socket://192.168.178.28:9100";   # plain network printing, port 9100
        model = "HP/hp-laserjet_professional_p_1102w.ppd.gz";   # hplip's driver (`lpinfo -m | grep 1102`)
        ppdOptions.PageSize = "A4";
      }
    ];
    ensureDefaultPrinter = "LaserJet";   # pre-selected in print dialogs
  };
  # `drivers` only hands hplip to CUPS. Installing it here too puts HP's tools
  # on your PATH: `hp-setup` (add a printer), `hp-check`, `hp-info`.
  environment.systemPackages = [ hplipP1102wFix ];

  # Avahi finds printers on the local network by name, so you don't need to
  # know the printer's IP address. `nssmdns4` lets programs look up
  # `*.local` names; `openFirewall` opens UDP port 5353 for these lookups.
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };

  # The NixOS release this machine was first installed with. Set it once at
  # install time, then never change it.
  system.stateVersion = "26.11";
}
