{ config, ... }@args: let
  lib = import ../lib.nix args;
  cfg = config.shopware.modules.store-watcher;
  inherit (config.processes.storefront-watcher) ports;
in with lib; {
  options.shopware.modules.store-watcher = {
    enable = mkOption {
      description = "Enable configuration for the store-watcher.";
      type = types.bool;
      default = true;
    };
    domain = mkOption {
      description = "Domain on which the store-watcher is available.";
      readOnly = true;
      type = types.str;
      default = "store.${config.shopware.domain}";
    };
  };

  config = mkMergeIf cfg.enable [
    (mkSite {
      inherit (cfg) domain;
      process = "storefront-watcher";
      port = "http";
      http = false;
    })

    {
      env.PROXY_URL = mkDefault "http://127.0.0.1:${toString ports.http.value}";
      env.STOREFRONT_PROXY_PORT = mkDefault (toString ports.http.value);
      env.STOREFRONT_ASSETS_PORT = mkDefault (toString ports.assets.value);
      env.STOREFRONT_SKIP_SSL_CERT = mkDefault true;
    }

    {
      processes.storefront-watcher = {
        exec = "cd ${config.env.DEVENV_ROOT} && composer run watch:storefront";
        start.enable = false;
        ports.http.allocate = portOf "store-watcher";
        ports.assets.allocate = portOf "store-watcher-assets";
      };
    }
  ];
}
