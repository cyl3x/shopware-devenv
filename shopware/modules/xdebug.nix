{ config, ... }@args: let
  lib = import ../lib.nix args;
  cfg = config.shopware.modules.xdebug;
in with lib; {
  options.shopware.modules.xdebug = {
    enable = mkOption {
      description = "Enable Xdebug for PHP.";
      type = types.bool;
      default = true;
    };
    log-level = mkOption {
      description = "Xdebug log level, `null` disables logging.";
      type = types.nullOr (types.ints.between 0 10);
      default = null;
    };
    port = mkOption {
      description = "Port for Xdebug to listen on.";
      type = types.port;
      default = portOf "xdebug";
    };
  };

  config = mkIf cfg.enable {
    languages.php.extensions = [ "xdebug" ];
    languages.php.ini = ''
      xdebug.mode = debug
      xdebug.discover_client_host = 1
      xdebug.client_host = 127.0.0.1
      xdebug.client_port = ${toString cfg.port}
    '' + optionalString (cfg.log-level != null) ''
      xdebug.log = ${config.env.DEVENV_ROOT}/var/log/xdebug.log
      xdebug.log_level = ${toString cfg.log-level}
      xdebug.output_dir = ${config.env.DEVENV_ROOT}/var/log/xdebug
    '';
  };
}
