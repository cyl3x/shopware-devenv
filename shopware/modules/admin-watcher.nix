{ config, ... }@args: let
  lib = import ../lib.nix args;
  cfg = config.shopware.modules.admin-watcher;
  port = config.processes.admin-watcher.ports.http.value;
  webpack = lib.versionOlder config.shopware.version "6.7";
in with lib; {
  options.shopware.modules.admin-watcher = {
    enable = mkOption {
      description = "Enable configuration for the admin-watcher.";
      type = types.bool;
      default = true;
    };
    domain = mkOption {
      description = "Domain on which the admin-watcher is available.";
      readOnly = true;
      type = types.str;
      default = "admin.${config.shopware.domain}";
    };
  };

  config = mkMergeIf cfg.enable [
    (mkSite {
      inherit (cfg) domain;
      process = "admin-watcher";
      port = "http";
      http = false;
    })

    {
      # webpack (before 6.7) reads HOST and PORT, vite reads ADMIN_PORT
      env.HOST = optionalEnv webpack cfg.domain;
      env.PORT = optionalEnv webpack (toString port);
      env.ADMIN_PORT = mkDefault (toString port);
    }

    {
      processes.admin-watcher = {
        exec = "cd ${config.env.DEVENV_ROOT} && composer run watch:admin";
        start.enable = false;
        ports.http.allocate = portOf "admin-watcher";
      };
    }
  ];
}
