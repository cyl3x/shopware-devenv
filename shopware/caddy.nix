{ config, pkgs, ... }@args: let
  lib = import ./lib.nix args;
  cfg = config.shopware;
in with lib; {
  options.shopware.extras.frankenphp = {
    enable = mkOption {
      description = "Enable FrankenPHP. HIGHLY EXPERIMENTAL!";
      type = types.bool;
      default = false;
    };
  };

  options.shopware.extras.public = {
    enable = mkOption {
      description = ''
        Enable a second http entry on `127.0.0.1`, meant to be exposed to the public, e.g. `cloudflared tunnel --url http://127.0.0.1:<port>`.
        Symfony dev tooling, fragments, the installer, the administration and the Admin API are blocked, the Symfony profiler does not collect.

        Requires a non-default `APP_SECRET`, the public hostname has to be added as a sales channel domain (`https://`).
        The endpoint is exported as `APP_URL_PUBLIC`.
      '';
      type = types.bool;
      default = false;
    };
    port = mkOption {
      description = "Port of the public entry, only bound to `127.0.0.1`.";
      type = types.port;
      default = portOf "public";
    };
    blocked-paths = mkOption {
      description = ''
        Caddy path matchers answered with a 404 on the public entry.
        Substring matchers also cover sales channel domain prefixes like `/en/_fragment`, `*.php/*` covers `/index.php/_profiler`.
      '';
      type = types.listOf types.str;
      default = [ "*/_profiler*" "*/_wdt*" "*/_error*" "*/_fragment*" "*/installer*" "*.php/*" "*/admin" "*/admin/*" "*/api" "*/api/*" ];
    };
  };

  options.shopware.listen = mkOption {
    description = ''
      Address the Caddy site binds to, rendered as `bind <address>`, e.g. `127.0.0.1` to keep the site off the network.
      `null` listens on all interfaces.
    '';
    type = types.nullOr types.str;
    default = null;
  };

  options.shopware.trusted-proxies = mkOption {
    description = ''
      Comma separated addresses of a reverse proxy in front, whose `X-Forwarded-*` headers Symfony trusts.
      Without it, Symfony builds http urls behind a proxy terminating tls.
      Sets `framework.trusted_proxies` and `TRUSTED_PROXIES`.
    '';
    type = types.nullOr types.str;
    default = if elem cfg.ssl.mode [ "proxy" "devenv" ] then "127.0.0.1" else null;
    defaultText = "<127.0.0.1 with ssl.mode proxy or devenv, null otherwise>";
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = !cfg.extras.public.enable || config.env.APP_SECRET != defaultAppSecret;
        message = ''
          `shopware.extras.public.enable` requires a unique `APP_SECRET`, the default one is publicly known.
          It signs fragment urls and Admin API tokens, set e.g. `env.APP_SECRET = "<openssl rand -hex 64>";` in `devenv.local.nix`.
        '';
      }
    ];

    env.APP_URL_PUBLIC = optionalEnv cfg.extras.public.enable "http://127.0.0.1:${toString cfg.extras.public.port}";
    env.TRUSTED_PROXIES = optionalEnv (cfg.trusted-proxies != null) cfg.trusted-proxies;

    services.caddy.enable = true;
    services.caddy.package = mkIf cfg.extras.frankenphp.enable (pkgs.frankenphp.override {
      php = config.languages.php.package;
    });
    services.caddy.virtualHosts = lib.mkOverride 60 {};
    processes.caddy = mkIf (cfg.ssl.mode == "devenv") ({
      ports.http.allocate = cfg.port;
    } // optionalAttrs hasDevenvProxy {
      proxy.hostname = cfg.domain;
      proxy.https.enable = true;
    });
    services.caddy.config = let
      content = phpConfig: ''
        @default {
          not path /theme/* /media/* /thumbnail/* /bundles/* /css/* /fonts/* /js/* /sitemap/*
        }

        file_server
        root * public
      '' + (if cfg.extras.frankenphp.enable then ''
        php_server @default {
          trusted_proxies private_ranges
          file_server off
          ${phpConfig}
        }
      '' else ''
        php_fastcgi @default unix/${config.languages.php.fpm.pools.web.socket} {
          trusted_proxies private_ranges
          ${phpConfig}
        }
      '');

      port = httpPort;

      bind = lib.optionalString (cfg.listen != null) "bind ${cfg.listen}";
    in ''
      {
        auto_https disable_redirects
        skip_install_trust
        ${lib.optionalString cfg.extras.frankenphp.enable "frankenphp"}
      }

      :${toString port} {
        ${bind}
        ${content ""}
      }
    '' + (lib.optionalString (cfg.ssl.mode == "standalone") ''
      https://${cfg.domain}:${toString cfg.port} {
        ${bind}
        ${content ""}
      }
    '') + (lib.optionalString cfg.extras.public.enable ''
      :${toString cfg.extras.public.port} {
        bind 127.0.0.1

        ${lib.optionalString (cfg.extras.public.blocked-paths != []) ''
          @blocked path ${concatStringsSep " " cfg.extras.public.blocked-paths}
          respond @blocked 404
        ''}

        header {
          X-Robots-Tag "noindex, nofollow"
          -X-Debug-Token
          -X-Debug-Token-Link
          -X-Powered-By
        }

        # tunnels terminate tls, symfony only trusts forwarded headers with `ssl.mode = "proxy"`
        ${content ''
          env HTTPS "on"
          env PROFILER_COLLECT "0"
        ''}
      }
    '');

    files."config/packages/_devenv.yaml".yaml = mkMerge [
      (mkIf (cfg.trusted-proxies != null) {
        framework.trusted_proxies = mkDefault cfg.trusted-proxies;
      })
      (mkIf cfg.extras.public.enable {
        "when@dev" = {
          parameters."env(PROFILER_COLLECT)" = "1";
          framework.profiler.collect = "%env(bool:PROFILER_COLLECT)%";
        };
      })
    ];

    scripts."caddy-setcap".exec = ''sudo setcap CAP_NET_BIND_SERVICE=+eip "${config.services.caddy.package}/bin/caddy"'';
  };
}
