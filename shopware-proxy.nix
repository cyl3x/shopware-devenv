{ config, lib, ... }@args: with lib; let
  inherit (import ./shopware/lib.nix args) portOffsets;
  cfg = config.shopware-proxy;

  genProxy = domain: port: ''
    https://${domain}:${toString cfg.port} {
      reverse_proxy http://127.0.0.1:${toString port}
    }
  '';

  genPlatform = domain: port: let
    module = name: subdomain: offset:
      optionalString cfg.modules.${name} (genProxy "${subdomain}.${domain}" (port + portOffsets.${offset}));
  in concatStrings [
    (genProxy domain port)
    (module "admin-watcher" "admin" "admin-watcher")
    (module "store-watcher" "store" "store-watcher")
    (module "adminer" "adminer" "adminer")
    (module "mailpit" "mailpit" "mailpit")
    (module "rabbitmq" "rabbitmq" "rabbitmq-management")
  ];
in {
  options.shopware-proxy = {
    enable = mkOption {
      description = "Enable the proxy used for shopware and app servers.";
      type = types.bool;
      default = false;
    };
    port = mkOption {
      description = "Port on which the proxy listens.";
      type = types.port;
      default = 2000;
    };
    platforms = mkOption {
      description = "Map of platform projects to proxy.";
      example = ''
        {
          "trunk.localhost" = 3000; # base port of platform, defined by `shopware.port`
          "66.localhost" = 4000;
        }
      '';
      type = types.attrsOf types.port;
      default = {};
    };
    apps = mkOption {
      description = "Map of app servers to proxy.";
      type = types.attrsOf types.port;
      default = {};
    };
    modules = {
      admin-watcher = mkOption {
        description = "Enable reverse proxy for the admin-watcher.";
        type = types.bool;
        default = true;
      };
      store-watcher = mkOption {
        description = "Enable reverse proxy for the store-watcher.";
        type = types.bool;
        default = true;
      };
      adminer = mkOption {
        description = "Enable reverse proxy for adminer.";
        type = types.bool;
        default = true;
      };
      mailpit = mkOption {
        description = "Enable reverse proxy for mailpit.";
        type = types.bool;
        default = true;
      };
      rabbitmq = mkOption {
        description = "Enable reverse proxy for rabbitmq management.";
        type = types.bool;
        default = false;
      };
    };
    update-modules-path = mkOption {
      description = "Path to recursively update modules in.";
      type = types.str;
      default = ".";
    };
  };

  config = mkIf cfg.enable {
    services.caddy.enable = true;
    services.caddy.config = ''
      {
        auto_https disable_redirects
        skip_install_trust
      }

      ${concatStrings (mapAttrsToList genPlatform cfg.platforms)}

      ${concatStrings (mapAttrsToList genProxy cfg.apps)}
    '';

    scripts."caddy-setcap".exec = ''sudo setcap CAP_NET_BIND_SERVICE=+eip "${config.services.caddy.package}/bin/caddy"'';

    scripts."update-module".exec = (builtins.readFile ./update_modules.bash) + ''
      update_module '${config.env.DEVENV_ROOT}/devenv.nix'
    '';

    scripts."update-modules".exec = config.scripts."update-module".exec + ''
      cd '${config.env.DEVENV_ROOT}'
      for file in ${cfg.update-modules-path}/*/devenv.nix ${cfg.update-modules-path}/*/devenv.local.nix; do
        [ -f "$file" ] && update_module "$file"
      done
    '';
  };
}
