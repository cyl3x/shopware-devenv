{ config, ... }@args: let
  lib = import ../lib.nix args;
  cfg = config.shopware.modules.mailpit;
  inherit (config.processes.mailpit) ports;
in with lib; {
  options.shopware.modules.mailpit = {
    enable = mkOption {
      description = "Enable mailpit and necessary configuration.";
      type = types.bool;
      default = true;
    };
    domain = mkOption {
      description = "Domain on which mailpit is available.";
      readOnly = true;
      type = types.str;
      default = "mailpit.${config.shopware.domain}";
    };
  };

  config = mkMergeIf cfg.enable [
    (mkSite {
      inherit (cfg) domain;
      process = "mailpit";
      port = "ui";
    })

    {
      env.MAILER_DSN = mkDefault "smtp://127.0.0.1:${toString ports.smtp.value}";

      services.mailpit.enable = mkDefault true;
      services.mailpit.smtpListenAddress = mkDefault "127.0.0.1:${toString (portOf "mailpit-smtp")}";
      services.mailpit.uiListenAddress = mkDefault "127.0.0.1:${toString (portOf "mailpit")}";
    }
  ];
}
