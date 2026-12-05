# System: macOS defaults, Touch ID sudo, Homebrew, launchd jobs.
let
  user = "rgllm";
  home = "/Users/${user}";
  dotfiles = "${home}/.dotfiles";
  logs = "${home}/Library/Logs";
in
{
  nixpkgs.hostPlatform = "aarch64-darwin";
  nix.enable = false; # Determinate Nix runs the daemon
  system.stateVersion = 6;
  system.primaryUser = user;
  users.users.${user}.home = home;

  # Shell setup lives in ~/.zshrc; keep /etc/zshrc from running a second compinit or prompt.
  programs.zsh = {
    enable = true;
    enableCompletion = false;
    enableBashCompletion = false;
    promptInit = "";
  };

  security.pam.services.sudo_local.touchIdAuth = true;

  # The Brewfile stays the package list (also used by scripts/drift.sh).
  # Nothing is removed automatically: personal apps live in ~/.Brewfile.local.
  homebrew = {
    enable = true;
    onActivation.cleanup = "none";
    extraConfig = builtins.readFile ../Brewfile;
  };

  system.defaults = {
    NSGlobalDomain = {
      AppleInterfaceStyle = "Dark";
      KeyRepeat = 2;
      InitialKeyRepeat = 15;
      "com.apple.mouse.tapBehavior" = 1;
      # Smart substitutions corrupt pasted code (and smart dashes produce em dashes)
      NSAutomaticCapitalizationEnabled = false;
      NSAutomaticPeriodSubstitutionEnabled = false;
      NSAutomaticQuoteSubstitutionEnabled = false;
      NSAutomaticDashSubstitutionEnabled = false;
      NSAutomaticSpellingCorrectionEnabled = false;
    };
    trackpad.Clicking = true;
    dock = {
      tilesize = 47;
      show-recents = false;
      wvous-br-corner = 14; # Quick Note
    };
    finder = {
      AppleShowAllFiles = true;
      NewWindowTarget = "Desktop";
    };
    WindowManager = {
      EnableStandardClickToShowDesktop = false;
      EnableTiledWindowMargins = false;
    };
  };

  launchd.user.agents = {
    # Keeps ~/.agents (private rgllm/agents) in sync and linked into every agent
    skills-sync.serviceConfig = {
      ProgramArguments = [ "/bin/bash" "${dotfiles}/skills-sync/skills-sync.sh" ];
      StartInterval = 900;
      RunAtLoad = true;
      ProcessType = "Background";
      LowPriorityIO = true;
      StandardOutPath = "${logs}/skills-sync.log";
      StandardErrorPath = "${logs}/skills-sync.log";
    };
    # Weekly upgrades and drift report, with a notification only when something needs attention
    maintenance.serviceConfig = {
      ProgramArguments = [ "/bin/bash" "${dotfiles}/scripts/maintenance.sh" ];
      StartCalendarInterval = [ { Weekday = 1; Hour = 10; Minute = 0; } ];
      ProcessType = "Background";
      StandardOutPath = "${logs}/dotfiles-maintenance.log";
      StandardErrorPath = "${logs}/dotfiles-maintenance.log";
    };
  };
}
