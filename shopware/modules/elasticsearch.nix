{ config, ... }@args: let
  lib = import ../lib.nix args;
  cfg = config.shopware.modules.elasticsearch;
  url = "http://127.0.0.1:${toString config.processes.opensearch.ports.http.value}";
in with lib; {
  options.shopware.modules.elasticsearch = {
    enable = mkOption {
      description = "Enable elasticsearch and necessary configuration.";
      type = types.bool;
      default = false;
    };
  };

  config = mkIf cfg.enable {
    env.OPENSEARCH_URL = mkDefault url;
    env.ADMIN_OPENSEARCH_URL = mkDefault url;
    env.SHOPWARE_ES_ENABLED = mkDefault "1";
    env.SHOPWARE_ES_INDEXING_ENABLED = mkDefault "1";
    env.SHOPWARE_ADMIN_ES_ENABLED = mkDefault "1";
    env.SHOPWARE_ES_THROW_EXCEPTION = mkDefault "1";

    services.opensearch = {
      enable = mkDefault true;
      settings."http.port" = mkDefault (portOf "opensearch");
      settings."transport.port" = mkDefault (portOf "opensearch-transport");
    };
  };
}
