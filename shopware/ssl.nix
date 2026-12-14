{ config, pkgs, ... }@args: let
  lib = import ./lib.nix args;
  cfg = config.shopware.ssl;

  caddyRootCA = state: "${state}/caddy/data/caddy/pki/authorities/local/root.crt";
  caRoot = if cfg.ca-root != null then cfg.ca-root else "${config.devenv.state}/mkcert";
  rootCA = if cfg.mode == "standalone" then caddyRootCA config.devenv.state
    else if cfg.mode == "proxy" && cfg.proxy.devenv != null then caddyRootCA "${cfg.proxy.devenv}/.devenv/state"
    else if cfg.mode == "devenv" then "${caRoot}/rootCA.pem"
    else null;
  generatedBundle = "${config.devenv.state}/ca-certificates.crt";
  autostart = cfg.mode == "proxy" && cfg.proxy.devenv != null;
  # the variable devenv reads when it starts its proxy; evaluations are cached per value
  devenvProxyPort = let listen = builtins.getEnv "DEVENV_PROXY_HTTPS_LISTEN"; in
    if listen == "" then 443 else lib.toInt (lib.last (lib.splitString ":" listen));
in with lib; {
  options.shopware.ssl = {
    mode = mkOption {
      description = ''
        How Shopware is served via https, `null` for plain http.
        - `standalone`: Caddy serves https on `shopware.port` with self-signed certificates, http on `shopware.port + 80`.
        - `proxy`: a second devenv instance serves https on `ssl.proxy.port`, see `shopware-proxy.enable`.
        - `devenv`: devenv's shared proxy (devenv 2.3+) serves https on `ssl.proxy.port` for `shopware.domain` and the subdomains of the modules.
      '';
      type = types.nullOr (types.enum [ "standalone" "proxy" "devenv" ]);
      default = null;
    };

    proxy = {
      port = mkOption {
        description = "Port on which the proxy serves https.";
        type = types.port;
        default = if cfg.mode == "devenv" then devenvProxyPort else 2000;
        defaultText = "<port of DEVENV_PROXY_HTTPS_LISTEN (443 when unset) with ssl.mode devenv, 2000 otherwise>";
      };
      devenv = mkOption {
        description = ''
          Directory of the devenv project serving as proxy. It is started before the processes and its root certificate is trusted.
          `null` if the proxy is managed elsewhere, its certificate then has to be part of `ssl.ca-bundle`.
        '';
        type = types.nullOr types.str;
        default = "${config.devenv.root}/..";
        defaultText = "<devenv-root>/..";
        # earlier versions pointed at the `.devenv` folder
        apply = path: if path == null then null else strings.removeSuffix "/.devenv" (strings.removeSuffix "/" path);
      };
    };

    ca-root = mkOption {
      description = ''
        mkcert CA folder (`rootCA.pem`, `rootCA-key.pem`) for `ssl.mode = "devenv"`, shared by every instance pointing at it.
        The default is mkcert's own folder, so a CA installed with `mkcert -install` is reused and trusted once for all instances.
        `null` keeps devenv's folder per project. devenv runs `mkcert -install` only while `rootCA.pem` is missing.
      '';
      type = types.nullOr types.str;
      default = let
        home = builtins.getEnv "HOME";
        data = builtins.getEnv "XDG_DATA_HOME";
      in if pkgs.stdenv.hostPlatform.isDarwin then "${home}/Library/Application Support/mkcert"
        else "${if data != "" then data else "${home}/.local/share"}/mkcert";
      defaultText = "<mkcert's folder: ~/Library/Application Support/mkcert on macOS, $XDG_DATA_HOME/mkcert or ~/.local/share/mkcert otherwise>";
    };

    ca-bundle = mkOption {
      description = ''
        CA bundle including the system roots, trusted by node.js, php and curl.
        The default is generated from the system roots and the root certificate of `ssl.mode`.
      '';
      type = types.nullOr types.str;
      default = if rootCA != null then generatedBundle else null;
      defaultText = "<generated with ssl.mode, null otherwise>";
    };
  };

  config = mkMerge [
    (mkIf (cfg.mode == "devenv") ({
      assertions = [
        {
          assertion = config.devenv.cli.version != null && versionAtLeast config.devenv.cli.version "2.3";
          message = "`shopware.ssl.mode = \"devenv\"` needs devenv 2.3 or newer.";
        }
        {
          assertion = config.process.manager.implementation == "native";
          message = "`shopware.ssl.mode = \"devenv\"` needs the native process manager, devenv's proxy routes only its processes.";
        }
        {
          assertion = config.shopware.domain == "localhost" || strings.hasSuffix ".localhost" config.shopware.domain;
          message = "`shopware.ssl.mode = \"devenv\"` needs `shopware.domain` under `.localhost`, devenv's proxy routes nothing else.";
        }
      ];

      # devenv's mkcert integration points both at the project's own CA
      env.CAROOT = mkIf (cfg.ca-root != null) (mkForce cfg.ca-root);
      env.NODE_EXTRA_CA_CERTS = mkIf (cfg.ca-bundle != null) (mkForce cfg.ca-bundle);
    } // optionalAttrs hasDevenvProxy {
      process.proxy.enable = true;
    }))

    # `devenv up -d` exits early if the proxy's processes are already running
    (mkIf autostart (mkBeforeProcesses {
      name = "start-proxy";
      order = mkBefore;
      exec = ''
        (cd ${escapeShellArg cfg.proxy.devenv} && { devenv up -d; devenv processes wait; }) || true
      '';
    }))

    (mkIf (cfg.ca-bundle == generatedBundle) (let
      system = if pkgs.stdenv.hostPlatform.isLinux then "/etc/ssl/certs/ca-certificates.crt" else "/etc/ssl/cert.pem";
      # caddy creates its root certificate on the first start, until then the bundle holds the system roots only
      generate = ''
        (
          system=${escapeShellArg system}
          [ -f "$system" ] || system=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt
          cat "$system" ${escapeShellArg rootCA} > ${escapeShellArg generatedBundle} 2>/dev/null || true
        )
      '';
    in mkMerge [
      (mkBeforeProcesses {
        name = "ca-certificates";
        after = optional autostart "start-proxy";
        order = mkAfter;
        exec = generate;
      })
      # php and node read the bundle in the shell, before any process started
      { enterShell = generate; }
    ]))

    (mkIf (cfg.ca-bundle != null) {
      env.SSL_CERT_FILE = mkDefault cfg.ca-bundle;
      env.NODE_EXTRA_CA_CERTS = mkDefault cfg.ca-bundle;

      languages.php.ini = ''
        openssl.cafile = ${cfg.ca-bundle}
        curl.cainfo = ${cfg.ca-bundle}
      '';
    })
  ];
}
