{ config, ... }@args: let
  lib = import ../lib.nix args;
  cfg = config.shopware.modules.messenger;
in with lib; {
  options.shopware.modules.messenger = {
    enable = mkOption {
      description = "Enable running a message consumer.";
      type = types.bool;
      default = false;
    };
    time-limit = mkOption {
      description = "Seconds after which the worker exits to pick up code changes, devenv restarts it.";
      type = types.ints.positive;
      default = 300;
    };
    args = mkOption {
      description = "Arguments passed to `messenger:consume`.";
      type = types.listOf types.str;
      # `--all` needs symfony/messenger 7.1, 6.6.0 ships 7.0
      default = if versionOlder config.shopware.version "6.7" then [ "-vv" "async" "low_priority" ] else [ "-vv" "--all" ];
      defaultText = "<-vv async low_priority before 6.7, -vv --all otherwise>";
    };
  };

  config = mkIf cfg.enable {
    processes.messenger = {
      exec = "${config.env.DEVENV_ROOT}/bin/console messenger:consume --time-limit=${toString cfg.time-limit} ${lib.strings.concatStringsSep " " cfg.args}";
      after = lists.optional config.shopware.modules.mysql.enable "devenv:processes:mysql";
      # devenv 2.4 treats `max = null` as 5 restarts per lifetime; a window lets the budget refill
      restart = {
        on = "always";
        max = 5;
        window = 60;
      };
      # Without a probe, devenv leaves a process in "starting" after an automatic restart
      ready.exec = "true";
      process-compose = {
        availability = {
          restart = "always";
          max_restarts = 0;
        };
        depends_on = optionalAttrs config.shopware.modules.mysql.enable { mysql.condition = "process_started"; };
      };
    };

    files."config/packages/_devenv.yaml".yaml = {
      shopware.admin_worker.enable_admin_worker = false;
    };
  };
}
