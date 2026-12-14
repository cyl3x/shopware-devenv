{ config, ... }@args: let
  lib = import ../lib.nix args;
  cfg = config.shopware.modules.rabbitmq;
  inherit (config.processes.rabbitmq) ports;
  amqp = "amqp://guest:guest@localhost:${toString ports.main.value}/%2f";
in with lib; {
  options.shopware.modules.rabbitmq = {
    enable = mkOption {
      description = "Enable rabbitmq and necessary configuration.";
      type = types.bool;
      default = false;
    };
    domain = mkOption {
      description = "Domain on which rabbitmq management is available.";
      readOnly = true;
      type = types.str;
      default = "rabbitmq.${config.shopware.domain}";
    };
  };

  config = mkMergeIf cfg.enable [
    (mkSite {
      inherit (cfg) domain;
      process = "rabbitmq";
      port = "management";
    })

    {
      env.MESSENGER_TRANSPORT_DSN = mkDefault "${amqp}/messages";
      env.MESSENGER_TRANSPORT_LOW_PRIORITY_DSN = mkDefault "${amqp}/low_priority";
      env.MESSENGER_TRANSPORT_FAILURE_DSN = mkDefault "${amqp}/failed";

      services.rabbitmq = {
        enable = mkDefault true;
        port = mkDefault (portOf "rabbitmq");
        managementPlugin.enable = mkDefault true;
        managementPlugin.port = mkDefault (portOf "rabbitmq-management");
        nodeName = mkDefault "rabbitmq@${config.shopware.domain}";
      };
    }
  ];
}
