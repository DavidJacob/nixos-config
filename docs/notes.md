# Notes

Open items, and the reasons behind choices that aren't obvious from the code.
Rules for working in the repo are in `AGENTS.md`; this file is the history.

## Open items

### Hyprland

- **hypridle is started twice.** It runs as a systemd user service _and_ from
  the autostart in `hypr/hyprland.lua` (`hl.exec_cmd("hypridle")`). Confirmed
  with `pgrep -a hypridle` (two processes) and hypridle's own log ("Another
  service is already providing the org.freedesktop.ScreenSaver interface").
  Fix: delete that autostart line; the service restarts hypridle if it dies.
- **Crashes with no trace.** On maple, Hyprland has died while idle (once at
  13:20 on 2026-11-18), leaving no crash report, no core dump and no kernel
  errors; it restarted in safe mode. Its own output isn't recorded when the
  login screen (greetd) starts it. Next step if it recurs: send Hyprland's
  output to the journal so the next crash leaves a reason.
- **No lint exception for generated files.** statix warns about repeated keys
  in `hosts/*/hardware-configuration.nix`. Optional fix: a `condition` for
  statix in `nvim/lua/plugins/lint.lua` that skips `hardware-configuration.nix`.

### MacBook (not installed yet)

- Set `my.disk.swapSize` to its RAM (8G or 16G) before installing.
- Speakers and headphone jack: the Cirrus Logic CS8409 needs the out-of-tree
  `snd_hda_macbookpro` driver, not packaged in nixpkgs.
- Touch Bar: untested.
- Check the screen output name and scale in `hypr/hosts/macbook.lua` after
  install.
- Create its own GPG key and put the ID in `home/hosts/macbook.nix`. Until
  then git picks a key by email.

### System updates

- A `sysupdate` script was designed but postponed: pull, `nix flake update`,
  build into a temp dir, show `nvd diff`, ask before switching, commit and push
  only `flake.lock`, warn about kernel changes. For now: the `update` alias.
  The preview part exists as `update-preview [machine]`
  (`scripts/update-preview.sh`, installed by `home/common.nix`): it writes the
  updated lock to a temp folder with `nix flake update --output-lock-file` and
  builds with `--reference-lock-file`, so the repo's `flake.lock` is never
  changed. Both flags were tested on Lix 2.95.4 (work). It compares with
  `/run/current-system` on the same machine; for another machine it builds that
  machine with the current lock as the baseline.

### Work

- Optional: Famedly's Cachix binary cache (commented out in
  `hosts/work/default.nix`; needs a token in `/etc/nix/netrc`).

### Jellyfin (maple)

- Check once that unplugging the drive doesn't drop titles from the library
  (scheduled library scans are meant to be off; see "Why" below).
- Sleep isn't handled: maple still suspends after 30 minutes idle or when the
  lid closes, which stops playback. For now: caffeine on, lid open. Revisit if
  maple becomes a dedicated media server.
- When maple moves to a cable, the FRITZ!Box needs a new address reservation
  for the wired entry. The config needs no change.

### Printing (maple)

- **USB only.** Queue `LaserJet-USB` (also the default printer), declared
  in `hosts/maple/default.nix` with `hardware.printers`: CUPS's `usb://`
  backend (found by serial number) + the open-source **foo2zjs** driver
  (`HP-LaserJet_Pro_P1102w.ppd.gz`, ZJS "z2", A4). No firmware upload is
  needed for this model (foo2zjs's hotplug rules don't list USB ID
  `03f0:032a`). Jobs wait in the queue while the cable is unplugged.
- **Wi-Fi given up (2026-12-22).** The printer connected once, printed,
  dropped by itself within ~30 min, and then couldn't reconnect even with
  the settings re-sent (status `disabled`, 1 packet sent, 0 received). The
  FRITZ!Box logged nothing. Its scans also missed networks at random (so the
  earlier "can't see channel 1" theory was probably wrong). Untested guess:
  WPA2+WPA3 mixed mode vs. its 2012 firmware.
  - Cleanup (2026-12-22): David factory reset the printer. Read back over
    USB afterwards: the `boogin` profile is gone, replaced by the default
    open ad-hoc setup network `HPC694E3` (no encryption). Then its Wi-Fi
    radio was switched off over USB (LEDM `PUT /IoMgmt/Adapters/wifi0`,
    hplip's `adapterPowerXml_payload2`, `Power=off`, answered 200).
  - **Don't send the printer management requests while its radio is off.**
    The first power-off attempt (before the reset) was followed by reads
    and a `DELETE`; the printer then dropped off USB and reconnected, and
    hplip hung waiting for it. The final power-off was sent on its own,
    and the printer stayed connected. To change Wi-Fi settings again,
    factory reset it first (that turns the radio back on).
  - **Restore network defaults (turns Wi-Fi back on):** switch the printer
    off; hold **Cancel (X)** and **Wireless** (antenna) together; switch it
    on and keep holding for about 10–15 s, until all lights blink together
    (or the printer goes quiet); release. Source: HP P1100 series service
    manual ("restore network defaults"), also given on HP's support forum.
    Only network settings are reset, not page counts. Afterwards the
    printer offers its open setup network `HPC694E3` and the blue light
    flashes; that's what we saw after David's reset on 2026-12-22. Then
    put it on Wi-Fi as described above (USB + `LedmWifi.associate` with
    `WPA_PSK`), or switch the radio off again with only the power-off
    request.
  - Avahi and cups-browsed were removed with it (they were only there to
    find the printer on the network).
- Why not hplip: its hpcups driver fails for this printer with
  `hplip.plugin-error` ("m_Job initialization failed with error = 48"), so
  it needs HP's closed plugin, even though hplip's `models.dat` says
  `plugin=0`. hplip's tools (`hp-setup`, `hp-wificonfig`, `hp-probe`) also
  can't find the printer: it reports "HP LaserJet Professional P1102w", but
  `models.dat` (3.26.6) spells the entry `hp_laserjet_professional_p_1102w`.
  Worth reporting upstream (HPLIP on Launchpad).
- If the printer ever needs talking to over USB again (Wi-Fi settings,
  status): hplip's Python modules can do it through the "Marvell_EWS"
  channel, but every request waits hplip's full 60 s timeout, the printer
  only accepts `WPA_PSK` (not `WPA2`) as encryption type, and hplip's error
  check never fires (`code == HTTP_OK or HTTP_NOCONTENT` is always true).
  The patched hplip used for that is in git history (commit "Configure HP
  printer"). The USB device belongs to `root:lp`, so this needs
  `sudo setfacl -m u:david:rw /dev/bus/usb/<bus>/<dev>` first.

### Claude Code

- Frequent forced re-logins were seen. Likely causes: several Claude processes
  (terminal sessions plus CodeCompanion's `claude_code` adapter) renewing the
  login at the same time, or an old version. The nixpkgs build lags behind
  upstream; `update` brings newer versions.

## Why things are the way they are

- **Repo in `~/nixos-config`, not `/etc/nixos`:** David owns it, no root
  needed to edit, and no /etc tab completion noise. `nixos-rebuild --sudo`
  builds as the user and only switches as root, which avoids git's "not owned
  by current user".
- **disko everywhere:** maple was first installed by hand (partition labels
  `cryptroot`/`swap`) and reinstalled with disko on 2026-11-19, so all three
  machines now share one layout and `stateVersion` 26.11.
- **Writable links for `hypr/` and `nvim/`:** `mkOutOfStoreSymlink` makes
  `~/.config/hypr` and `~/.config/nvim` point into the repo, so edits apply
  without a rebuild and lazy.nvim can update `lazy-lock.json`. The chain is
  `~/.config/hypr → store → /home/david/nixos-config/hypr`.
- **Hyprland per-host file via `/etc/hostname`:** keeps one shared
  `hyprland.lua` and the whole `hypr/` folder as a single link. Tested to work
  in Lua 5.4 and LuaJIT; falls back to safe defaults.
- **Element is wrapped, not overridden:** `override` rebuilt Electron from
  source (1.4 GB). `symlinkJoin` + `wrapProgram` adds
  `--password-store=gnome-libsecret` to the pre-built package. Element is
  work-only.
- **k9s read-only by default (work):** configured with `programs.k9s` in
  `home/hosts/work.nix` (which also installs it, so it's not in
  `home.packages`). `readOnly = true` blocks changes to clusters; start
  `k9s --write` for a session that needs them. `~/.config/k9s/config.yaml` is
  a read-only Home Manager file, so settings changed inside k9s don't stick.
- **Anki via `programs.anki`, not `home.packages` (personal):** the Home
  Manager module builds Anki with add-ons baked in (`addons`, currently
  AnkiConnect, which serves an HTTP API on `127.0.0.1:8765`). Add-ons added
  this way can't be updated or removed from Anki's add-on menu; edit the list
  in `home/hosts/{maple,macbook}.nix` instead.
- **devenv cache declared, not trusted-users (work):** devenv's docs suggest
  adding yourself to `nix.settings.trusted-users` so devenv can add the caches
  a project lists (`cachix.pull` in `devenv.yaml`). A trusted user can make the
  root-run Nix daemon do almost anything, which doesn't suit a Fleet-managed
  laptop. Instead `hosts/work/default.nix` adds the public
  `devenv.cachix.org` cache with `extra-substituters` /
  `extra-trusted-public-keys`. Other caches a project lists are skipped with a
  warning (those parts get built locally); add them here too if needed. No
  Cachix account needed: that's only for pushing to your own cache. devenv 2.x
  embeds its own Nix (Cachix's fork) and talks to the Lix daemon; suspect that
  first if store/daemon errors show up.
- **`use devenv` stub in direnv (work):** some project `.envrc` files only say
  `use devenv` without `eval "$(devenv direnvrc)"` first, giving
  "use_devenv: command not found". `programs.direnv.stdlib` in
  `home/hosts/work.nix` defines a `use_devenv` that loads devenv's real
  functions on first use. They aren't loaded globally (e.g. as a file in
  `~/.config/direnv/lib/`) because `_nix_direnv_preflight`, `_nix_import_env`
  and `_nix_export_or_unset` have the same names as nix-direnv's and would
  break `use flake` or `use devenv`. Each `.envrc` runs in its own bash, so the
  replacement only affects projects that call `use devenv`.
- **Docker on work (rootful, docker group):** famedly-platform needs Docker:
  its local cluster is kind + Tilt, with Envoy on ports 80/443. Podman
  (kind support experimental) and rootless Docker (ports below 1024, Cilium)
  were skipped. Being in the `docker` group is effectively root, accepted
  because kind/Tilt need sudo-free docker (the opposite call to devenv's
  `trusted-users`, which had a clean alternative). Registry logins: the
  platform refuses plaintext credentials, so `credsStore` is `secretservice`
  (GNOME Keyring, via `docker-credential-helpers`). `~/.docker/config.json`
  is created by a Home Manager activation step only if missing, because
  `docker login` must be able to write it. `autoPrune` runs weekly with
  `until=168h` and `label!=io.x-k8s.kind.cluster`, so stopped kind clusters
  aren't deleted.
- **Ctrl+F repo picker (work):** a zsh widget in `home/hosts/work.nix`
  (`programs.zsh.initContent`, merged with `home/zsh.nix`). It types
  `cd ~/famedly/<repo> && nvim` and runs it instead of starting nvim directly,
  so the command is in history and direnv's `cd` hook loads devenv
  environments before nvim starts. Ctrl+F was zsh's "cursor right" (same as
  →), so nothing is lost; → still accepts autosuggestions.
- **`famedly-pull` uses `--ff-only` (work):** git is set to `pull.rebase =
  true`, which is fine for one repo but not in a loop over many: a rebase
  conflict would leave a repo half-rebased. `--ff-only` only moves a branch
  forward and fails cleanly if it has diverged. Repos with any local change,
  untracked files included, are skipped so nothing in progress gets mixed in.
  The remotes are HTTPS (gh login), so no YubiKey touches;
  `GIT_TERMINAL_PROMPT=0` makes an expired login fail instead of waiting for
  a password. The script lives in this repo because `~/famedly` isn't backed
  up by git itself.
- **zellij with default settings:** enabled with `programs.zellij` in
  `home/zsh.nix` on every machine. It isn't started automatically
  (`enableZshIntegration` is off) so plain terminals stay plain. With no
  `settings` set, Home Manager doesn't write `~/.config/zellij/config.kdl`.
  Once `settings` are added, that file becomes read-only, so change settings
  through Nix.
- **orbit workaround removed (work, 2026-12):** nixos-unstable added its own
  `services.orbit`, which clashed with the one from fleet-nixos (pulled in by
  famedly-nixos): "services.orbit.enable is already declared", so
  `hosts/work/default.nix` switched off the nixpkgs one with `disabledModules`.
  famedly-nixos (Dec 2026) dropped fleet-nixos and now uses nixpkgs' module, so
  that line had to go ("The option `services.orbit` does not exist"). For the
  switch-over it was made conditional on famedly-nixos having a `fleet-nixos`
  input, so the config worked with both lock files; removed after the update.
  Side effects of the newer famedly-nixos: fleet-orbit 1.56.2 -> 1.55.0
  (nixpkgs' version) and no fleet-desktop tray app.
- **Fleet secret via systemd-creds:** orbit reads it when it starts, so the
  machine installs and boots without it; the secret never touches the repo.
- **Work email outside the repo:** the repo is public; the address lives in
  `~/.config/git/work-identity`, included by git.
- **YubiKey through pcscd:** GnuPG's own USB driver takes the key exclusively,
  so ykman (which uses pcscd) and gpg fight over it. `disable-ccid` +
  `pcsc-shared` in `scdaemon.conf` make gpg go through pcscd.
- **nixos-hardware choices:** no profiles exist for the Acer SF314-59 or the
  ThinkPad T14 Gen 7; the MacBook uses the 14-1 profile (closest model). The
  generic `common-pc-ssd` profile was dropped because NixOS enables fstrim by
  default.
- **Firmware:** `hardware.enableRedistributableFirmware` comes from the
  generated hardware file (`not-detected.nix`), on every machine.
- **CalDigit audio has low priority:** WirePlumber rule in
  `modules/common.nix`, so the laptop's speakers and mic stay the default when
  docked.
- **Thunar is set up system-wide:** `programs.thunar`, `services.gvfs`,
  `services.tumbler` and `programs.xfconf` are NixOS options (in
  `modules/common.nix`). Home Manager doesn't have them, because the helpers
  (trash, phones, thumbnails, saved settings) run as D-Bus services that the
  system has to set up.
- **Jellyfin behind Caddy (maple):** Caddy listens on port 80 for any name or
  IP (`http://`) and forwards to Jellyfin on 8096, so `http://maple.fritz.box`
  works without a port. Port 80 is open in the firewall, 8096 isn't (445 is
  open for the Samba share, see below). A catch-all was
  chosen over a list of names so the address keeps working when maple moves
  from Wi-Fi to a cable (new IP). Plain HTTP is fine on the home network; Let's
  Encrypt can't issue certificates for local names. The name comes from the
  FRITZ!Box (`<device>.fritz.box`), which can't host custom DNS entries like
  `home.arpa`; Avahi was skipped because the FRITZ!Box name is enough and Avahi
  would announce maple on every network the laptop joins.
- **LocalSend port open on all machines:** `programs.localsend.openFirewall`
  in `modules/common.nix` opens 53317 (TCP + UDP) on every network, including
  the work laptop on public or office Wi-Fi. Accepted because LocalSend only
  receives while the app is running and asks before accepting a file (unless
  that's switched off in its settings). If that's too open, set
  `openFirewall = false`: this machine then can't be found or receive files,
  and finding other devices may only work by typing in their IP.
- **Media drive at `/srv/media` (maple):** udiskie mounts drives under
  `/run/media/david`, which only David can open, so the `jellyfin` user
  couldn't read it. The `fileSystems` entry mounts it by UUID with `nofail` and
  automount, so maple boots without it. The drive stays writable for David;
  Jellyfin only has read permission. Jellyfin's libraries, accounts,
  transcoding and scheduled tasks live in `/var/lib/jellyfin`, not in Nix. The
  scheduled library scan is meant to be turned off there, because the drive
  isn't always plugged in.
- **Samba share `media` (maple):** DVDs/Blu-rays are ripped on David's Mac
  (macOS 13); the share lets the Mac save straight into
  `/srv/media/Movies` and `TV/` instead of LocalSend + moving files.
  - Mac connects to `smb://192.168.178.22/media` (maple's reserved IPv4),
    not `maple.fritz.box`: that name also resolves to IPv6 addresses
    (including the provider's changing prefix), which `hosts allow`
    (`192.168.178.` + localhost) would reject. Limiting by address keeps the
    share closed when the laptop is on other Wi-Fi networks, even though
    port 445 is open everywhere.
  - Only port 445 is opened; `nmbd` (NetBIOS, ports 137/138) is off, since
    macOS doesn't need it. No Avahi, for the same reason as above, so the
    share doesn't appear in Finder's sidebar by itself; connect once with
    Cmd+K and add it to Login Items.
  - Login: user `david` with a separate Samba password
    (`sudo smbpasswd -a david`, stored in `/var/lib/samba`, not in Nix).
    `force user = david`, masks 0644/0755, so Jellyfin can read new files.
  - `fruit` + `streams_xattr`: Samba's macOS-compatibility modules; Finder
    metadata goes into extended attributes instead of `._*` files.
    `.DS_Store` files are vetoed.
  - Rip to the Mac's disk first, then copy: a rip written straight to the
    share is lost if Wi-Fi drops or maple sleeps mid-rip.
  - New files show up in Jellyfin via the per-library "real-time
    monitoring" option (or a manual library scan), set in Jellyfin's
    dashboard.
- **Wallpapers at `~/.local/share/wallpapers`:** Noctalia saves the chosen
  wallpaper as a full path in `~/.local/state/noctalia/settings.toml`. That
  used to be a `/nix/store/…noctalia-5.4.1…` path. After the update to 5.6.0,
  garbage collection deleted it and the wallpaper went blank (December 2026).
  `home/noctalia.nix` now links the NixOS wallpapers plus Noctalia's own
  default into this stable folder and sets `wallpaper.default.path` there, so
  saved paths survive updates. A machine that had already saved an old store
  path keeps using it (saved state overrides the config), so run once:
  `noctalia msg wallpaper-set ~/.local/share/wallpapers/noctalia-wallpaper.png`
  (or pick one in the wallpaper picker), then `noctalia msg greeter-sync` for
  the login screen. Done on maple and work.
- **Lid and sleep:** lid closed suspends; after 1 hour asleep it hibernates
  (swap on LVM inside LUKS, resume configured by disko). Idle: lock at 15 min,
  screens off at 15.5, suspend at 30 (`hypr/hypridle.conf`).
- **Media widget on the left of the bar:** the laptop screen is only 1536 px
  wide at scale 1.25. When the right-hand widgets are wider than the space
  next to the clock, Noctalia pushes them left under it and the first one gets
  cut off. With media on the right this kept happening as tray icons were
  added (e.g. Fleet), even with a narrower `media-short` widget, so media now
  sits after the workspaces on the left (`start` in `home/noctalia.nix`) at
  its default size (220 px). The laptop still uses the shorter `clock-short`.
  A spacer doesn't help: it makes the crowded side even wider.
- **CodeCompanion `fold_reasoning = false`:** when the agent's thinking ends,
  CodeCompanion folds from the start of the whole reply, so explanations
  written before a command got folded too (`zo` to read them). Thinking is
  now left unfolded (`nvim/lua/plugins/codecompanion.lua`).
- **`<leader>ar` CodeCompanion resume:** opens a new chat and runs `/resume`
  once the chat fires `CodeCompanionACPConnected` (`/resume` needs the
  connection and only works before the first message). You still pick the
  session and press Enter: loading one directly would mean copying
  CodeCompanion's private loading code, which can change with any update.
  It uses `codecompanion.interactions.chat.slash_commands.run` and
  `config.interactions.chat.slash_commands.resume`; if the key stops working
  after `:Lazy update`, check those names first
  (`nvim/lua/config/keymaps.lua`).
- **Mason plus Nix in Neovim:** Mason's builds of lua_ls and marksman need
  libraries NixOS doesn't have, so those come from Nix (`mason = false`);
  everything else stays with Mason, made to work by nix-ld and the toolchains
  in `programs.neovim.extraPackages`.
