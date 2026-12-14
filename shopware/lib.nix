{ config, lib, options, ... }:
lib // rec {
  # Wins over devenv's own `mkDefault`s, loses to plain definitions
  mkDefault = lib.mkOverride 900;

  # Gates every definition on `shopware.enable`, the proxy role imports the same modules
  mkIf = c: lib.mkIf (c && config.shopware.enable);

  mkMergeIf = con: list: mkIf con (lib.mkMerge list);

  optionalEnv = condition: value: mkDefault (if condition then value else null);

  # publicly known, must not be used for anything reachable from the outside
  defaultAppSecret = "def00000bb5acb32b54ff8ee130270586eec0e878f7337dc7a837acc31d3ff00f93a56b595448b4b29664847dd51991b3314ff65aeeeb761a133b0ec0e070433bff08e48";

  # Offsets from `shopware.port`, shopware-proxy.nix derives the same ports from them
  portOffsets = {
    admin-watcher = 1;
    store-watcher = 2;
    adminer = 3;
    store-watcher-assets = 4;
    redis = 5;
    mysql = 6;
    mailpit = 7;
    mailpit-smtp = 8;
    var-dump-server = 9;
    rabbitmq = 10;
    rabbitmq-management = 11;
    opensearch = 12;
    opensearch-transport = 13;
    public = 14;
    xdebug = 15;
    blackfire = 16;
    http-fallback = 80;
  };

  portOf = name: config.shopware.port + portOffsets.${name};

  # The shop's domains compare without the scheme's default port
  mkUrl = scheme: host: port:
    "${scheme}://${host}${lib.optionalString (port != { http = 80; https = 443; }.${scheme}) ":${toString port}"}";

  # Port Caddy serves the shop on over http
  httpPort = let mode = config.shopware.ssl.mode; in
    if mode == "standalone" then portOf "http-fallback"
    else if mode == "devenv" then config.processes.caddy.ports.http.value
    else config.shopware.port;

  # devenv before 2.3 has no proxy options, defining them fails even under a false `mkIf`
  hasDevenvProxy = options.process ? proxy;

  # A service on its own domain: a route of devenv's proxy, else a Caddy site
  mkSite = { domain, process, port, http ? true }: let
    mode = config.shopware.ssl.mode;
    upstream = "http://127.0.0.1:${toString config.processes.${process}.ports.${port}.value}";
    bind = lib.optionalString (config.shopware.listen != null) "bind ${config.shopware.listen}";
  in lib.mkMerge [
    (lib.mkIf (mode == "devenv") (lib.optionalAttrs hasDevenvProxy {
      processes.${process} = {
        ports.${port}.proxy.hostname = domain;
        proxy.https.enable = true;
      };
    }))
    (lib.mkIf (mode != "devenv") {
      services.caddy.config = (lib.optionalString (http && mode != "proxy") ''
        http://${domain}:${toString httpPort} {
          ${bind}
          reverse_proxy ${upstream}
        }
      '') + (lib.optionalString (mode == "standalone") ''
        https://${domain}:${toString config.shopware.port} {
          ${bind}
          reverse_proxy ${upstream}
        }
      '');
    })
  ];

  # Runs `exec` before any process is started.
  # The native process manager does not support `process.manager.before`, a task is used instead.
  # `after` orders the task after other `shopware:<name>` tasks, `order` (mkBefore/mkAfter) does the same for `process.manager.before`.
  mkBeforeProcesses = { name, exec, after ? [], order ? (x: x) }: let
    isNative = config.process.manager.implementation == "native";
  in lib.mkMerge [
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
}
