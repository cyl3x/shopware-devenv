{ config, pkgs, ... }@args: let
  lib = import ./lib.nix args;
  cfg = config.shopware.ssl;

  caddyRootCA = state: "${state}/caddy/data/caddy/pki/authorities/local/root.crt";
  rootCA = if cfg.mode == "standalone" then caddyRootCA config.devenv.state
    else if cfg.mode == "proxy" && cfg.proxy.devenv != null then caddyRootCA "${cfg.proxy.devenv}/.devenv/state"
    else null;
  generatedBundle = "${config.devenv.state}/ca-certificates.crt";
  autostart = cfg.mode == "proxy" && cfg.proxy.devenv != null;
in with lib; {
  options.shopware.ssl = {
    mode = mkOption {
      description = ''
        How Shopware is served via https, `null` for plain http.
        - `standalone`: Caddy serves https on `shopware.port` with self-signed certificates, http on `shopware.port + 80`.
        - `proxy`: a second devenv instance serves https on `ssl.proxy.port`, see `shopware-proxy.enable`.
      '';
      type = types.nullOr (types.enum [ "standalone" "proxy" ]);
      default = null;
    };

    proxy = {
      port = mkOption {
        description = "Port on which the proxy listens.";
        type = types.port;
        default = 2000;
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
