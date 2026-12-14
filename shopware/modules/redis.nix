{ config, ... }@args: let
  lib = import ../lib.nix args;
  cfg = config.shopware.modules.redis;
  port = config.processes.redis.ports.main.value;
in with lib; {
  options.shopware.modules.redis = {
    enable = mkOption {
      description = "Enable redis and necessary configuration.";
      type = types.bool;
      default = true;
    };
  };

  config = mkIf cfg.enable {
    services.redis.enable = mkDefault true;
    services.redis.port = mkDefault (portOf "redis");
    services.redis.extraConfig = "locale-collate C";

    languages.php.ini = ''
      session.save_handler = redis
      session.save_path = "tcp://127.0.0.1:${toString port}/0"
    '';
  };
}
