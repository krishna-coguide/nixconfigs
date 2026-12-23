{
  config,
  lib,
  pkgs,
  ...
}:

let
  c = import ./colors.nix;
  inherit (pkgs) tauon;
  elementNightly = import ./element-nightly.nix { inherit pkgs; };
  hermesDesktop = import ./hermes-desktop.nix { inherit pkgs; };
  tastytrade = import ./tastytrade.nix { inherit pkgs; };
  # GTK-VNC scales locally. Don't negotiate a new server resolution on tile changes.
  vncFit = pkgs.writeShellScriptBin "vnc-fit" ''
    export GDK_BACKEND=wayland
    # Use GTK 3's EGL compositor on the default GPU, only for this viewer.
    export GDK_GL=always
    exec ${pkgs.virt-viewer}/bin/remote-viewer --auto-resize=never "$@"
  '';
  browserAddon = pkgs.fetchurl {
    name = "keepassxc-browser-1.10.5.xpi";
    url = "https://addons.mozilla.org/firefox/downloads/file/5433959/keepassxc_browser-1.10.5.xpi";
    hash = "sha256-n9eMmnHZmP5ml220uqUaZdMXouuHB1+5BAzr03VXEME=";
  };
  keepassDefaults = (pkgs.formats.ini { }).generate "keepassxc-defaults.ini" {
    General = {
      ConfigVersion = 2;
      UpdateCheckMessageShown = true;
    };
    GUI = {
      ApplicationTheme = "dark";
      ShowTrayIcon = true;
      MinimizeToTray = true;
      MinimizeOnStartup = true;
    };
    Browser = {
      Enabled = true;
      UpdateBinaryPath = false;
    };
    Security.LockDatabaseScreenLock = true;
    FdoSecrets.Enabled = true;
  };
in
{
  nixpkgs.config.allowUnfreePredicate =
    pkg:
    builtins.elem (lib.getName pkg) (
      [
        "steam"
        "steam-unwrapped"
        "steam-run"
        "steam-original"
        "slack"
        "tastytrade"
        "google-chrome"
      ]
      ++ lib.optionals (builtins.elem "nvidia" config.services.xserver.videoDrivers) [
        "nvidia-x11"
        "nvidia-kernel-modules"
        "nvidia-settings"
        "nvidia-persistenced"
      ]
    )
    || (
      builtins.elem "nvidia" config.services.xserver.videoDrivers
      && pkgs._cuda.lib.allowUnfreeCudaPredicate pkg
    );
  programs.thunar = {
    enable = true;
    plugins = [
      pkgs.thunar-archive-plugin
      pkgs.thunar-volman
    ];
  };
  programs.steam = {
    enable = true;
    remotePlay.openFirewall = false;
    dedicatedServer.openFirewall = false;
    localNetworkGameTransfers.openFirewall = false;
  };
  programs.firefox = {
    enable = true;
    # Use the security-supported ESR line from the system pin.
    package = pkgs.firefox-esr;
    nativeMessagingHosts.packages = [ pkgs.keepassxc ];
    policies = {
      DisableTelemetry = true;
      DontCheckDefaultBrowser = true;
      NoDefaultBookmarks = true;
      Preferences = {
        "browser.compactmode.show" = {
          Value = true;
          Status = "default";
        };
        "browser.uidensity" = {
          Value = 1;
          Status = "default";
        };
        "browser.newtabpage.activity-stream.showSponsored" = {
          Value = false;
          Status = "locked";
        };
        "browser.newtabpage.activity-stream.showSponsoredTopSites" = {
          Value = false;
          Status = "locked";
        };
      };
      OfferToSaveLogins = false;
      ExtensionSettings."keepassxc-browser@keepassxc.org" = {
        installation_mode = "normal_installed";
        install_url = "file://${browserAddon}";
      };
    };
  };
  # Uses the existing PipeWire/screencast portal; no GNOME desktop is needed.
  environment.systemPackages = [ pkgs.gnome-network-displays ];
  services.dbus.packages = [ pkgs.keepassxc ];

  home-manager.users.dev = {
    home.packages = with pkgs; [
      # Keep Tor Browser's separate profile and upstream privacy defaults.
      # This is not Firefox pointed at the system Tor SOCKS port.
      tor-browser
      thunderbird
      tigervnc # Keep the original CLI for TigerVNC options and .tigervnc files.
      vncFit
      file-roller
      imv
      tauon
      hermesDesktop
      # Electron does not reliably detect a keyring under Hyprland. Use the
      # KeePassXC Secret Service explicitly; never fall back to basic_text.
      elementNightly
      slack
      tastytrade
      # Same keyring rule for Chrome: KeePassXC Secret Service, not basic.
      (google-chrome.override { commandLineArgs = "--password-store=gnome-libsecret"; })
      # Screen capture goes through the existing PipeWire/screencast portal.
      obs-studio
    ];
    xdg.desktopEntries.vncviewer = {
      name = "VNC Viewer (Wayland)";
      genericName = "Remote desktop viewer";
      comment = "Connect using vnc://host:port with local scaling";
      exec = "${vncFit}/bin/vnc-fit";
      icon = "tigervnc";
      categories = [ "Network" "RemoteAccess" ];
    };
    # Fix the pinned package's stale launcher command, preserving its metadata.
    xdg.dataFile."applications/tauonmb.desktop".source = pkgs.runCommand "tauonmb.desktop" { } ''
      substitute ${tauon}/share/applications/tauonmb.desktop "$out" \
        --replace-quiet 'Exec=tauonmb ' 'Exec=${lib.getExe tauon} '
    '';
    programs.mpv = {
      enable = true;
      config = {
        hwdec = "auto-safe";
        keep-open = true;
      };
    };
    programs.keepassxc = {
      enable = true;
      autostart = true;
    };
    # C copies only when absent. Preferences stay writable; vaults, browser
    # association and the Secret Service exposed group remain user-controlled.
    systemd.user.tmpfiles.rules = [
      "d %h/.config/keepassxc 0700 - - -"
      "C %h/.config/keepassxc/keepassxc.ini 0600 - - - ${keepassDefaults}"
    ];
    programs.zathura = {
      enable = true;
      options = {
        font = "${builtins.head config.fonts.fontconfig.defaultFonts.monospace} 12";
        adjust-open = "best-fit";
        zoom-step = 10;
        recolor = false; # Preserve actual document colors; Ctrl-R toggles recolor.
        default-bg = c.background;
        default-fg = c.text;
        statusbar-bg = c.surface;
        statusbar-fg = c.text;
        inputbar-bg = c.surface;
        inputbar-fg = c.text;
        completion-bg = c.background;
        completion-fg = c.text;
        completion-highlight-bg = c.selection;
        completion-highlight-fg = c.text;
        notification-bg = c.surface;
        notification-fg = c.text;
        notification-error-bg = c.red;
        notification-error-fg = c.background;
        recolor-darkcolor = c.text;
        recolor-lightcolor = c.background;
      };
    };
    xdg.mimeApps = {
      enable = true;
      defaultApplications = {
        "application/pdf" = [ "org.pwmt.zathura.desktop" ];
        "inode/directory" = [ "thunar.desktop" ];
        "application/zip" = [ "org.gnome.FileRoller.desktop" ];
        "image/png" = [ "imv.desktop" ];
        "image/jpeg" = [ "imv.desktop" ];
        "image/webp" = [ "imv.desktop" ];
        "video/mp4" = [ "mpv.desktop" ];
        "video/x-matroska" = [ "mpv.desktop" ];
        "audio/mpeg" = [ "mpv.desktop" ];
        "text/html" = [ "firefox-esr.desktop" ];
        "x-scheme-handler/http" = [ "firefox-esr.desktop" ];
        "x-scheme-handler/https" = [ "firefox-esr.desktop" ];
        "x-scheme-handler/mailto" = [ "thunderbird.desktop" ];
        "x-scheme-handler/matrix" = [ "element-desktop-nightly.desktop" ];
        "x-scheme-handler/element" = [ "element-desktop-nightly.desktop" ];
        "x-scheme-handler/io.element.desktop" = [ "element-desktop-nightly.desktop" ];
        "x-scheme-handler/tastytrade-desktop" = [ "tastytrade.desktop" ];
      };
    };
  };
}
