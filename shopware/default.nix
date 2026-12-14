{ config, pkgs, ... }@args: let
  lib = import ./lib.nix args;

  cfg = config.shopware;
in with lib; {
  # ordering is important, as last config comes first
  # caddyfile needs to be ordered
  imports = [
    ./ssl.nix
    ./scripts.nix

    ./modules/admin-watcher.nix
    ./modules/adminer.nix
    ./modules/blackfire.nix
    ./modules/cypress.nix
    ./modules/elasticsearch.nix
    ./modules/javascript.nix
    ./modules/mailpit.nix
    ./modules/messenger.nix
    ./modules/mysql.nix
    ./modules/php.nix
    ./modules/playwright.nix
    ./modules/rabbitmq.nix
    ./modules/redis.nix
    ./modules/store-watcher.nix
    ./modules/var-dump-server.nix
    ./modules/xdebug.nix

    ./extras/monolog.nix
    ./extras/start-proxy.nix
    ./extras/vscode-workspace.nix

    ./caddy.nix
  ];

  options.shopware = {
    enable = mkOption {
      description = "Enable and configure all Shopware related services.";
      type = types.bool;
      default = false;
    };
    domain = mkOption {
      description = ''
      The domain on which Shopware will be available.
      A subdomain of `localhost` will be derived based on the directory name.
      '';
      type = types.str;
      default = let
        basename = strings.removePrefix "platform_" (builtins.baseNameOf config.env.DEVENV_ROOT);
        subdomain = if basename == "platform" then "trunk" else basename;
      in subdomain + ".localhost";
      defaultText = "<part-of-dirname>.localhost";
    };
    port = mkOption {
      description = "The base port on which Shopware will be available. All sub services will be derived from this port.";
      type = types.port;
      default = 3000;
    };

    protocol = mkOption {
      description = "Determines the protocol used to access Shopware.";
      readOnly = true;
      type = types.enum ["http" "https"];
      default = if cfg.ssl.proxy.enable || cfg.ssl.standalone.enable then "https" else "http";
    };

    version = mkOption {
      description = "Shopware version, will be autodetected.";
      type = types.enum ["6.4" "6.5" "6.6" "6.7" "6.8"];
      default = builtins.substring 0 3 (builtins.fromJSON (builtins.readFile "${config.env.DEVENV_ROOT}/composer.json")).extra.branch-alias.dev-trunk;
      defaultText = "<jq '.extra.branch-alias.dev-trunk' composer.json>";
    };

    config-schema = mkOption {
      description = "Shopware package config schema";
      readOnly = true;
      type = types.anything;
      default = let path = "${config.env.DEVENV_ROOT}/config-schema.json"; in
        if builtins.pathExists path then builtins.fromJSON (builtins.readFile path) else {};
      defaultText = "<parsed config-schema.json>";
    };

    git-exclude = mkOption {
      description = ''
        Paths relative to the devenv root, which are added to the local git exclude file (`.git/info/exclude`) on shell entry.
        The entries are kept in a block between `# BEGIN shopware-devenv` and `# END shopware-devenv`, which is rewritten on every shell entry.
        Prevents committing files generated or modified for this setup by accident.
        Only untracked files are affected, git still picks up changes to already tracked files.
      '';
      type = types.listOf types.str;
      default = [ "devenv.nix" "devenv.lock" ]
        ++ lists.optional cfg.extras.vscode-workspace.enable "${builtins.baseNameOf config.env.DEVENV_ROOT}.code-workspace";
      defaultText = literalExpression ''[ "devenv.nix" "devenv.lock" ] ++ optional extras.vscode-workspace.enable "<dirname>.code-workspace"'';
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = !(cfg.ssl.standalone.enable && cfg.ssl.proxy.enable);
        message = ''
          `shopware.ssl.standalone.enable` and `shopware.ssl.proxy.enable` are both set.
          Only one of the two may be set. Disable one of the two options.
        '';
      }
    ];

    packages = with pkgs; [ gnupatch gnused symfony-cli jq ];

    process.manager.implementation = lib.mkDefault "native";
    devenv.warnOnNewVersion = false;
    dotenv.disableHint = true;

    # bin/console falls back to prod, public/index.php to dev
    env.APP_ENV = mkDefault "dev";
    env.APP_URL = mkDefault "${cfg.protocol}://${cfg.domain}:${toString (if cfg.ssl.proxy.enable then cfg.ssl.proxy.port else cfg.port)}";
    env.APP_URL_HTTP = let
      enable = cfg.ssl.standalone.enable || cfg.ssl.proxy.enable;
      port = if cfg.ssl.standalone.enable then cfg.ssl.standalone.fallbackPort else cfg.port;
    in optionalEnv enable "http://${cfg.domain}:${toString port}";

    env.APP_SECRET = lib.mkDefault defaultAppSecret;
    
    env.STOREFRONT_PATH = mkDefault "${config.env.DEVENV_ROOT}/src/Storefront/Resources/app/storefront";
    env.ADMIN_PATH = mkDefault "${config.env.DEVENV_ROOT}/src/Administration/Resources/app/administration";

    env.SERVICE_REGISTRY_URL = lib.mkDefault "https://registry.staging-services.shopware.io";

    scripts."update-module".exec = (builtins.readFile ../update_modules.bash) + ''
      [ -f '${config.env.DEVENV_ROOT}/devenv.local.nix' ] && update_module '${config.env.DEVENV_ROOT}/devenv.local.nix'
      [ -f '${config.env.DEVENV_ROOT}/devenv.nix' ] && update_module '${config.env.DEVENV_ROOT}/devenv.nix'
    '';

    # Maintains a marked block in the git exclude file, which is rewritten on every shell entry.
    # Runs in a subshell, so variables do not leak into the users shell.
    enterShell = let
      git = "${pkgs.git}/bin/git";
      awk = "${pkgs.gawk}/bin/awk";
      # an unclosed block is not removed, the lines after the start marker are kept
      removeBlock = ''
        $0 == b { skip = 1; buf = ""; next }
        skip && $0 == e { skip = 0; next }
        skip { buf = buf $0 "\n"; next }
        { print }
        END { if (skip) printf "%s", buf }
      '';
    in ''
      (
        cd '${config.env.DEVENV_ROOT}' || exit 0
        exclude=$(${git} rev-parse --path-format=absolute --git-path info/exclude 2>/dev/null) || exit 0
        prefix=$(${git} rev-parse --show-prefix)
        begin='# BEGIN shopware-devenv (managed via shopware.git-exclude, changes will be overwritten)'
        end='# END shopware-devenv'

        current=""
        if [ -f "$exclude" ]; then
          current=$(cat "$exclude")
        fi
        updated=$(printf '%s\n' "$current" | ${awk} -v b="$begin" -v e="$end" ${escapeShellArg removeBlock})

        nl=$'\n'
        block=""
        for entry in ${escapeShellArgs cfg.git-exclude}; do
          block="$block/$prefix$entry$nl"
        done
        if [ -n "$block" ]; then
          updated="''${updated:+$updated$nl$nl}$begin$nl$block$end"
        fi

        if [ "$updated" != "$current" ]; then
          mkdir -p "$(dirname "$exclude")"
          printf '%s\n' "$updated" > "$exclude"
        fi
      )
    '';
  };
}
