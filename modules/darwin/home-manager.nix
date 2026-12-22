{
  host,
  config,
  pkgs,
  ...
}:

let
  user = host.username;
in
{
  imports = [
    ./dock
  ];

  homebrew = {
    enable = true;
    brews = [ ];
    casks = pkgs.callPackage ./casks.nix { };
    onActivation = {
      autoUpdate = false;
      upgrade = true;
      cleanup = "zap";
    };
    global = {
      brewfile = true;
    };

    taps = builtins.attrNames config.nix-homebrew.taps;

    # These app IDs are from using the mas CLI app
    # mas = mac app store
    # https://github.com/mas-cli/mas
    #
    # $ nix shell nixpkgs#mas
    # $ mas search <app name>
    #
    # If you have previously added these apps to your Mac App Store profile (but not installed them on this system),
    # you may receive an error message "Redownload Unavailable with This Apple ID".
    # This message is safe to ignore. (https://github.com/dustinlyons/nixos-config/issues/83)

    masApps = {
      # Utilities
      "1Blocker" = 1365531024;
      "1Password for Safari" = 1569813296;
      "Cardhop" = 1290358394;
      "Flighty" = 1358823008;
      "one sec" = 1532875441;
      "Pile" = 1549454338;
      "StopTheMadness Pro" = 6471380298;
      "Tailscale" = 1475387142;
      "TestFlight" = 899247664;

      # Code
      "Xcode" = 497799835;

      # Writing
      "iA Writer" = 775737590;
      "Ulysses" = 1225570693;

      # Creative
      "Compressor" = 6746516157;
      "Final Cut Pro" = 1631624924;
      "GarageBand" = 682658836;
      "Kindle" = 302584613;
      "Logic Pro" = 1615087040;
      "MainStage" = 6746637089;
      "Motion" = 6746637149;
      "Pixelmator Pro" = 6746662575;

      # Games
      "Balatro+" = 6502451661;
      "CivilizationVII" = 6744373452;

      # Productivity
      "Fantastical" = 975937182;
      "Keynote" = 361285480;
      "Numbers" = 361304891;
      "Pages" = 361309726;
      "Slack" = 803453959;
      # "Structured" = 1499198946;
      # "Things" = 904280696;
    };
  };

  # Fully declarative dock using the latest from Nix Store
  local = {
    dock = {
      enable = true;
      username = user;
      entries = [
        { path = "/System/Applications/Apps.app"; }
        { path = "/Applications/Ghostty.app"; }
        { path = "/Applications/Rex.app"; }
        { path = "/Applications/Ardia.app"; }
        { path = "/System/Volumes/Preboot/Cryptexes/App/System/Applications/Safari.app"; }
        { path = "/System/Applications/Messages.app"; }
        { path = "/System/Applications/Mail.app"; }
        { path = "/Applications/UlyssesMac.app"; }
        { path = "/Applications/Obsidian.app"; }
        { path = "/Applications/Things3.app"; }
        { path = "/Applications/OmniFocus.app"; }
        { path = "/Applications/Structured.app"; }
        { path = "/Applications/Slack.app"; }
        { path = "/Applications/Discord.app"; }
        { path = "/Applications/Codex.app"; }
        { path = "/Applications/Fantastical.app"; }
        { path = "/System/Applications/Music.app"; }
      ];
    };
  };
}
