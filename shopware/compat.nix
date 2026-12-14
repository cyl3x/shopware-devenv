{ lib, ... }: with lib; let
  sw = path: [ "shopware" ] ++ path;
in {
  imports = [
    (mkMergedOptionModule [ (sw [ "ssl" "standalone" "enable" ]) (sw [ "ssl" "proxy" "enable" ]) ] (sw [ "ssl" "mode" ]) (config:
      if getAttrFromPath (sw [ "ssl" "standalone" "enable" ]) config == true then "standalone"
      else if getAttrFromPath (sw [ "ssl" "proxy" "enable" ]) config == true then "proxy"
      else null))

    (mkRenamedOptionModule (sw [ "ssl" "caBundle" ]) (sw [ "ssl" "ca-bundle" ]))
    (mkRenamedOptionModule (sw [ "extras" "public" "blockedPaths" ]) (sw [ "extras" "public" "blocked-paths" ]))
    (mkRenamedOptionModule (sw [ "extras" "vscode-workspace" "excludedPlugins" ]) (sw [ "extras" "vscode-workspace" "excluded-plugins" ]))

    (mkRemovedOptionModule (sw [ "ssl" "enableCerts" ]) "A bundle is generated as long as `shopware.ssl.ca-bundle` keeps its default.")
    (mkRemovedOptionModule (sw [ "ssl" "standalone" "fallbackPort" ]) "The http fallback is `shopware.port + 80`.")
    (mkRemovedOptionModule (sw [ "extras" "start-proxy" "enable" ]) "The proxy is started whenever `shopware.ssl.proxy.devenv` is set.")
    (mkRemovedOptionModule (sw [ "scripts" "console" ]) "The `console` script is always available.")
    (mkRemovedOptionModule (sw [ "modules" "xdebug" "logging" ]) "Use `shopware.modules.xdebug.log-level`.")
    (mkRemovedOptionModule (sw [ "modules" "cypress" "enable" ]) "Shopware 6.7 removed the Cypress tests.")
  ];
}
