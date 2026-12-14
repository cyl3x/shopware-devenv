# Devenv modules

Set of modules to quickly configure a Shopware development environment:
- Launch multiple instances simultaneously without port conflicts
- Use self-signed certificates for https, including trusting them in your environment
- Use an SSL proxy to share trusted certificates with platform projects and application servers simultaneously
- QoL enhancements and pre-configured tools

Since commit `ad236a96ca85d12497b2ca9223d744e28f963492` this configuration is meant as replacement for `devenv.nix`

## How to use
Put/Replace this as your `devenv.nix`:
```nix
{ ... }: let
  modules = builtins.fetchGit {
    url = "https://github.com/cyl3x/shopware-devenv";
    ref = "devenv";
    rev = "<current-commit-sha>";
  };
in {
  imports = [modules.outPath];

  shopware.enable = true;
  shopware.port = 3000;
  shopware.ssl.mode = "standalone";

  # if not set, the domain is derived from the directory name (`platform_` is stripped)
  # shopware.domain = "dev.localhost";
}

```

## How to use (proxy mode)
`devenv.local.nix` inside a platform project:
```nix
{ ... }: let
  modules = builtins.fetchGit {
    url = "https://github.com/cyl3x/shopware-devenv";
    ref = "devenv";
    rev = "<current-commit-sha>";
  };
in {
  imports = [modules.outPath];

  shopware.enable = true;
  shopware.port = 3000;
  # Read more about it below under "Options"
  shopware.ssl.mode = "proxy";
  # Directory of the proxy's devenv project, defaults to the parent directory
  # shopware.ssl.proxy.devenv = "../devenv";
}

```

`devenv.nix` somewhere, e.g. in a parent directory next to all platform projects and app servers:
```nix
{ ... }: let
  modules = builtins.fetchGit {
    url = "https://github.com/cyl3x/shopware-devenv";
    ref = "devenv";
    rev = "<current-commit-sha>";
  };
in {
  imports = [modules.outPath];

  shopware-proxy = {
    enable = true;
    port = 2000; # port to start poxy on
    platforms = {
      # base port and domain as set in platform directory
      "trunk.localhost" = 3000;
      # some other platform projects
      "65.localhost" = 3100;
      "66.localhost" = 3200;
      "saas.localhost" = 3300;
    };
    apps = {
      "swagbraintree.localhost" = 8080;
    };
  };
}
```

## How to use (devenv's proxy)
devenv 2.3+ runs one proxy for all projects and serves `shopware.domain` and the subdomains of the modules (`admin.`, `store.`, `adminer.`, `mailpit.`, `rabbitmq.`) over https:
```nix
  shopware.ssl.mode = "devenv";
  # all instances share mkcert's own CA (`mkcert -CAROOT`), `null` gives each project its own
  # shopware.ssl.ca-root = null;
```

devenv asks for sudo to listen on ports 80 and 443. For other ports, export `DEVENV_PROXY_LISTEN=127.0.0.1:<http>` and `DEVENV_PROXY_HTTPS_LISTEN=127.0.0.1:<https>` wherever `devenv` runs: `devenv up` fails while the running proxy listens on other ports, and `APP_URL` takes its port from `DEVENV_PROXY_HTTPS_LISTEN`.

## Ports

Each service starts at `shopware.port` plus its offset in [`shopware/lib.nix`](./shopware/lib.nix) (`portOffsets`).
devenv moves a port up if it is taken, `devenv processes list` shows the allocated ones.

## Utility scripts & helpers

- `console` can be used to execute console command in any directory
- `caddy-setcap` can be used to bind privileged ports (like 443). Can only be used on non-nixos systems
- `vscode-ws` can be used to generate a VS Code workspace file. Set `shopware.extras.vscode-workspace.enable = true;`.
- `update-module` can be used to update to the newest SHA. Pass a SHA as argument to update to a specific SHA.
- `update-modules` can be used to update all `devenv.local.nix` to the newest SHA. (Proxy config only) (searches with max-depth = 1)

- Env `APP_URL_HTTP` references the http url, if `APP_URL` is https
- Env `APP_URL_PUBLIC` references to a entrypoint stripped to be publicly exposed. Set `shopware.extras.public.enable = true;`.
- Env `DATABASE_URL_TEST` references the test database, useful for executing console commands on it

## Publicly exposing the dev instance

Sometimes it's necessary to expose a instance publicly through ngrok or cloudflared.
To do this safely, `shopware.extras.public.enable = true;` can be set, exposing a caddy entrypoint which is stripped:
1. Admin isn't reachable as default credentials are known
2. Profiler is disabled to avoid exposing system information

The env `APP_URL_PUBLIC` is set to easily refer to the limited entrypoint.

# Options

List of all available configurations with this module set.
