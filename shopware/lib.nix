{ config, lib, ... }:
rec {
  inherit (lib) mkAfter mkBefore mkMerge mkOption types strings optionalString lists attrsets escapeShellArg escapeShellArgs literalExpression getName;

  mkDefault = lib.mkOverride 900;

  optionalEnv = condition: value: mkDefault (if condition then value else null);

  # publicly known, must not be used for anything reachable from the outside
  defaultAppSecret = "def00000bb5acb32b54ff8ee130270586eec0e878f7337dc7a837acc31d3ff00f93a56b595448b4b29664847dd51991b3314ff65aeeeb761a133b0ec0e070433bff08e48";

  mkCaddyProxy = {
    domain,
    port,
    http ? (!config.shopware.ssl.proxy.enable),
    https ? config.shopware.ssl.standalone.enable,
    host ? "127.0.0.1",
  }: let
    swPort = if config.shopware.ssl.standalone.enable
      then config.shopware.ssl.standalone.fallbackPort
      else config.shopware.port;
    bind = lib.optionalString (config.shopware.listen != null) "bind ${config.shopware.listen}";
  in {
    services.caddy.config = (lib.optionalString http ''
      http://${domain}:${toString swPort} {
        ${bind}
        reverse_proxy http://${host}:${toString port}
      }
    '') + (lib.optionalString https ''
      https://${domain}:${toString config.shopware.port} {
        ${bind}
        reverse_proxy http://${host}:${toString port}
      }
    '');
  };
  
  # Runs `exec` before any process is started.
  # The native process manager does not support `process.manager.before`, a task is used instead.
  # `after` orders the task after other `shopware:<name>` tasks, `order` (mkBefore/mkAfter) does the same for `process.manager.before`.
  mkBeforeProcesses = { name, exec, after ? [], order ? (x: x) }: let
    isNative = config.process.manager.implementation == "native";
  in mkMerge [
    (lib.mkIf isNative {
      tasks."shopware:${name}" = {
        inherit exec;
        after = map (task: "shopware:${task}") after;
        before = lib.mapAttrsToList (process: _: "devenv:processes:${process}") config.processes;
      };
    })
    (lib.mkIf (!isNative) {
      process.manager.before = order exec;
    })
  ];

  mkIf = c: lib.mkIf (c && config.shopware.enable);

  mkMergeIf = con: list: mkIf con (mkMerge list);

  compareSWVersion = version: builtins.compareVersions version config.shopware.version;
}