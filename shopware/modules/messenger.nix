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
      description = "The time limit in seconds the worker can handle new messages. The messenger will restart after this time.";
      type = types.int;
      default = 300;
    };
    args = mkOption {
      description = "Additional arguments to pass to the messenger consumer.";
      type = types.listOf types.str;
      # `--all` needs symfony/messenger 7.1
      default = if config.shopware.version == "6.4" then [ "-vv" "default" ]
        else if config.shopware.version == "6.5" then [ "-vv" "async" "low_priority" ]
        else [ "-vv --all" ];
      defaultText = "<-vv default for 6.4, -vv async low_priority for 6.5, -vv --all otherwise>";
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
        depends_on.mysql.condition = "process_started";
      };
    };

    files."config/packages/_devenv.yaml".yaml = {
      shopware.admin_worker.enable_admin_worker = false;
    };
  };
}
