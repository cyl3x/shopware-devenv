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
## shopware\.enable



Enable and configure all Shopware related services\.



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [\./shopware/default\.nix](./shopware/default.nix)



## shopware\.domain



The domain on which Shopware will be available\.
A subdomain of ` localhost ` will be derived based on the directory name\.



*Type:*
string



*Default:*

```nix
"<part-of-dirname>.localhost"
```

*Declared by:*
 - [\./shopware/default\.nix](./shopware/default.nix)



## shopware\.extras\.frankenphp\.enable



Enable FrankenPHP\. HIGHLY EXPERIMENTAL!



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [\./shopware/caddy\.nix](./shopware/caddy.nix)



## shopware\.extras\.monolog\.enable



Enable muting and redirecting monolog channels\.



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [\./shopware/extras/monolog\.nix](./shopware/extras/monolog.nix)



## shopware\.extras\.monolog\.extra



List of channels to be logged in an extra file\.



*Type:*
list of string



*Default:*

```nix
[
  "paypal"
  "request"
  "mcp"
]
```

*Declared by:*
 - [\./shopware/extras/monolog\.nix](./shopware/extras/monolog.nix)



## shopware\.extras\.monolog\.muted



List of channels to be muted\.



*Type:*
list of string



*Default:*

```nix
[
  "cache"
  "deprecation"
  "event"
  "paypal"
  "request"
  "lock"
  "mcp"
]
```

*Declared by:*
 - [\./shopware/extras/monolog\.nix](./shopware/extras/monolog.nix)



## shopware\.extras\.public\.enable



Enable a second http entry on ` 127.0.0.1 `, meant to be exposed to the public, e\.g\. ` cloudflared tunnel --url http://127.0.0.1:<port> `\.
Symfony dev tooling, fragments, the installer, the administration and the Admin API are blocked, the Symfony profiler does not collect\.

Requires a non-default ` APP_SECRET `, the public hostname has to be added as a sales channel domain (` https:// `)\.
The endpoint is exported as ` APP_URL_PUBLIC `\.



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [\./shopware/caddy\.nix](./shopware/caddy.nix)



## shopware\.extras\.public\.blocked-paths



Caddy path matchers answered with a 404 on the public entry\.
Substring matchers also cover sales channel domain prefixes like ` /en/_fragment `, ` *.php/* ` covers ` /index.php/_profiler `\.



*Type:*
list of string



*Default:*

```nix
[
  "*/_profiler*"
  "*/_wdt*"
  "*/_error*"
  "*/_fragment*"
  "*/installer*"
  "*.php/*"
  "*/admin"
  "*/admin/*"
  "*/api"
  "*/api/*"
]
```

*Declared by:*
 - [\./shopware/caddy\.nix](./shopware/caddy.nix)



## shopware\.extras\.public\.port



Port of the public entry, only bound to ` 127.0.0.1 `\.



*Type:*
16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
3014
```

*Declared by:*
 - [\./shopware/caddy\.nix](./shopware/caddy.nix)



## shopware\.extras\.vscode-workspace\.enable



Enable to generate a vscode workspace file\.
It also includes all plugins, to regenerate the file use ` vscode-ws `



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [\./shopware/extras/vscode-workspace\.nix](./shopware/extras/vscode-workspace.nix)



## shopware\.extras\.vscode-workspace\.excluded-plugins



Plugin folder names excluded from the workspace\.



*Type:*
list of string



*Default:*

```nix
[ ]
```

*Declared by:*
 - [\./shopware/extras/vscode-workspace\.nix](./shopware/extras/vscode-workspace.nix)



## shopware\.extras\.vscode-workspace\.wrapper\.phpunit



Adds a phpunit wrapper for recca0120\.vscode-phpunit so it can find phpunit in plugins



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [\./shopware/extras/vscode-workspace\.nix](./shopware/extras/vscode-workspace.nix)



## shopware\.git-exclude



Paths relative to the devenv root, which are added to the local git exclude file (` .git/info/exclude `) on shell entry\.
The entries are kept in a block between ` # BEGIN shopware-devenv ` and ` # END shopware-devenv `, which is rewritten on every shell entry\.
Prevents committing files generated or modified for this setup by accident\.
Only untracked files are affected, git still picks up changes to already tracked files\.



*Type:*
list of string



*Default:*

```nix
[ "devenv.nix" "devenv.lock" ] ++ optional extras.vscode-workspace.enable "<dirname>.code-workspace"
```

*Declared by:*
 - [\./shopware/default\.nix](./shopware/default.nix)



## shopware\.listen



Address the Caddy site binds to, rendered as ` bind <address> `, e\.g\. ` 127.0.0.1 ` to keep the site off the network\.
` null ` listens on all interfaces\.



*Type:*
null or string



*Default:*

```nix
null
```

*Declared by:*
 - [\./shopware/caddy\.nix](./shopware/caddy.nix)



## shopware\.modules\.admin-watcher\.enable



Enable configuration for the admin-watcher\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [\./shopware/modules/admin-watcher\.nix](./shopware/modules/admin-watcher.nix)



## shopware\.modules\.adminer\.enable



Enable and configure adminer\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [\./shopware/modules/adminer\.nix](./shopware/modules/adminer.nix)



## shopware\.modules\.blackfire\.enable



Enable blackfire agent and configuration\.
Credentials have to be set via ` services.blackfire.{client-id,client-token,server-id,server-token} `\.
These can be found at https://blackfire\.io/my/settings/credentials\.



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [\./shopware/modules/blackfire\.nix](./shopware/modules/blackfire.nix)



## shopware\.modules\.blackfire\.port



Base port for blackfire’s socket to listen on\. devenv allocates the next free port starting from this one\.



*Type:*
16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
3016
```

*Declared by:*
 - [\./shopware/modules/blackfire\.nix](./shopware/modules/blackfire.nix)



## shopware\.modules\.elasticsearch\.enable



Enable elasticsearch and necessary configuration\.



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [\./shopware/modules/elasticsearch\.nix](./shopware/modules/elasticsearch.nix)



## shopware\.modules\.javascript\.enable



Enable javascript and necessary configuration\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [\./shopware/modules/javascript\.nix](./shopware/modules/javascript.nix)



## shopware\.modules\.mailpit\.enable



Enable mailpit and necessary configuration\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [\./shopware/modules/mailpit\.nix](./shopware/modules/mailpit.nix)



## shopware\.modules\.messenger\.enable



Enable running a message consumer\.



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [\./shopware/modules/messenger\.nix](./shopware/modules/messenger.nix)



## shopware\.modules\.messenger\.args



Arguments passed to ` messenger:consume `\.



*Type:*
list of string



*Default:*

```nix
"<-vv async low_priority before 6.7, -vv --all otherwise>"
```

*Declared by:*
 - [\./shopware/modules/messenger\.nix](./shopware/modules/messenger.nix)



## shopware\.modules\.messenger\.time-limit



Seconds after which the worker exits to pick up code changes, devenv restarts it\.



*Type:*
positive integer, meaning >0



*Default:*

```nix
300
```

*Declared by:*
 - [\./shopware/modules/messenger\.nix](./shopware/modules/messenger.nix)



## shopware\.modules\.mysql\.enable



Enable mysql and necessary configuration\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [\./shopware/modules/mysql\.nix](./shopware/modules/mysql.nix)



## shopware\.modules\.mysql\.lean



Trade durability and diagnostics for memory and disk: no binary log, no ` performance_schema `, an 8M redo log and a 64M buffer pool\.



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [\./shopware/modules/mysql\.nix](./shopware/modules/mysql.nix)



## shopware\.modules\.php\.enable



Enable php and necessary configuration\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [\./shopware/modules/php\.nix](./shopware/modules/php.nix)



## shopware\.modules\.playwright\.enable



Enable a ` playwright ` command with browsers from nix, for systems like NixOS where ` npx playwright install ` does not work\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [\./shopware/modules/playwright\.nix](./shopware/modules/playwright.nix)



## shopware\.modules\.rabbitmq\.enable



Enable rabbitmq and necessary configuration\.



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [\./shopware/modules/rabbitmq\.nix](./shopware/modules/rabbitmq.nix)



## shopware\.modules\.redis\.enable



Enable redis and necessary configuration\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [\./shopware/modules/redis\.nix](./shopware/modules/redis.nix)



## shopware\.modules\.store-watcher\.enable



Enable configuration for the store-watcher\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [\./shopware/modules/store-watcher\.nix](./shopware/modules/store-watcher.nix)



## shopware\.modules\.var-dump-server\.enable



Enable configuration for the var-dump-server and a ` dump-server ` shortcut\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [\./shopware/modules/var-dump-server\.nix](./shopware/modules/var-dump-server.nix)



## shopware\.modules\.xdebug\.enable



Enable Xdebug for PHP\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [\./shopware/modules/xdebug\.nix](./shopware/modules/xdebug.nix)



## shopware\.modules\.xdebug\.log-level



Xdebug log level, ` null ` disables logging\.



*Type:*
null or integer between 0 and 10 (both inclusive)



*Default:*

```nix
null
```

*Declared by:*
 - [\./shopware/modules/xdebug\.nix](./shopware/modules/xdebug.nix)



## shopware\.modules\.xdebug\.port



Port for Xdebug to listen on\.



*Type:*
16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
3015
```

*Declared by:*
 - [\./shopware/modules/xdebug\.nix](./shopware/modules/xdebug.nix)



## shopware\.port



The base port on which Shopware will be available\. All sub services will be derived from this port\.



*Type:*
16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
3000
```

*Declared by:*
 - [\./shopware/default\.nix](./shopware/default.nix)



## shopware\.ssl\.ca-bundle



CA bundle including the system roots, trusted by node\.js, php and curl\.
The default is generated from the system roots and the root certificate of ` ssl.mode `\.



*Type:*
null or string



*Default:*

```nix
"<generated with ssl.mode, null otherwise>"
```

*Declared by:*
 - [\./shopware/ssl\.nix](./shopware/ssl.nix)



## shopware\.ssl\.ca-root



mkcert CA folder (` rootCA.pem `, ` rootCA-key.pem `) for ` ssl.mode = "devenv" `, shared by every instance pointing at it\.
The default is mkcert’s own folder, so a CA installed with ` mkcert -install ` is reused and trusted once for all instances\.
` null ` keeps devenv’s folder per project\. devenv runs ` mkcert -install ` only while ` rootCA.pem ` is missing\.



*Type:*
null or string



*Default:*

```nix
"<mkcert's folder: ~/Library/Application Support/mkcert on macOS, $XDG_DATA_HOME/mkcert or ~/.local/share/mkcert otherwise>"
```

*Declared by:*
 - [\./shopware/ssl\.nix](./shopware/ssl.nix)



## shopware\.ssl\.mode



How Shopware is served via https, ` null ` for plain http\.

 - ` standalone `: Caddy serves https on ` shopware.port ` with self-signed certificates, http on ` shopware.port + 80 `\.
 - ` proxy `: a second devenv instance serves https on ` ssl.proxy.port `, see ` shopware-proxy.enable `\.
 - ` devenv `: devenv’s shared proxy (devenv 2\.3+) serves https on ` ssl.proxy.port ` for ` shopware.domain ` and the subdomains of the modules\.



*Type:*
null or one of “standalone”, “proxy”, “devenv”



*Default:*

```nix
null
```

*Declared by:*
 - [\./shopware/ssl\.nix](./shopware/ssl.nix)



## shopware\.ssl\.proxy\.devenv



Directory of the devenv project serving as proxy\. It is started before the processes and its root certificate is trusted\.
` null ` if the proxy is managed elsewhere, its certificate then has to be part of ` ssl.ca-bundle `\.



*Type:*
null or string



*Default:*

```nix
"<devenv-root>/.."
```

*Declared by:*
 - [\./shopware/ssl\.nix](./shopware/ssl.nix)



## shopware\.ssl\.proxy\.port



Port on which the proxy serves https\.



*Type:*
16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
"<port of DEVENV_PROXY_HTTPS_LISTEN (443 when unset) with ssl.mode devenv, 2000 otherwise>"
```

*Declared by:*
 - [\./shopware/ssl\.nix](./shopware/ssl.nix)



## shopware\.trusted-proxies



Comma separated addresses of a reverse proxy in front, whose ` X-Forwarded-* ` headers Symfony trusts\.
Without it, Symfony builds http urls behind a proxy terminating tls\.
Sets ` framework.trusted_proxies ` and ` TRUSTED_PROXIES `\.



*Type:*
null or string



*Default:*

```nix
"<127.0.0.1 with ssl.mode proxy or devenv, null otherwise>"
```

*Declared by:*
 - [\./shopware/caddy\.nix](./shopware/caddy.nix)



## shopware\.version



Shopware minor version, e\.g\. ` 6.7 `, detected from composer\.json\.



*Type:*
string



*Default:*

```nix
"<jq '.extra.branch-alias.dev-trunk' composer.json>"
```

*Declared by:*
 - [\./shopware/default\.nix](./shopware/default.nix)



## shopware-proxy\.enable



Enable the proxy used for shopware and app servers\.



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [\./shopware-proxy\.nix](./shopware-proxy.nix)



## shopware-proxy\.apps

Map of app servers to proxy\.



*Type:*
attribute set of 16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
{ }
```

*Declared by:*
 - [\./shopware-proxy\.nix](./shopware-proxy.nix)



## shopware-proxy\.modules\.admin-watcher



Enable reverse proxy for the admin-watcher\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [\./shopware-proxy\.nix](./shopware-proxy.nix)



## shopware-proxy\.modules\.adminer



Enable reverse proxy for adminer\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [\./shopware-proxy\.nix](./shopware-proxy.nix)



## shopware-proxy\.modules\.mailpit



Enable reverse proxy for mailpit\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [\./shopware-proxy\.nix](./shopware-proxy.nix)



## shopware-proxy\.modules\.rabbitmq



Enable reverse proxy for rabbitmq management\.



*Type:*
boolean



*Default:*

```nix
false
```

*Declared by:*
 - [\./shopware-proxy\.nix](./shopware-proxy.nix)



## shopware-proxy\.modules\.store-watcher



Enable reverse proxy for the store-watcher\.



*Type:*
boolean



*Default:*

```nix
true
```

*Declared by:*
 - [\./shopware-proxy\.nix](./shopware-proxy.nix)



## shopware-proxy\.platforms



Map of platform projects to proxy\.



*Type:*
attribute set of 16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
{ }
```



*Example:*

````nix
''
  {
    "trunk.localhost" = 3000; # base port of platform, defined by `shopware.port`
    "66.localhost" = 4000;
  }
''
````

*Declared by:*
 - [\./shopware-proxy\.nix](./shopware-proxy.nix)



## shopware-proxy\.port



Port on which the proxy listens\.



*Type:*
16 bit unsigned integer; between 0 and 65535 (both inclusive)



*Default:*

```nix
2000
```

*Declared by:*
 - [\./shopware-proxy\.nix](./shopware-proxy.nix)



## shopware-proxy\.update-modules-path



Path to recursively update modules in\.



*Type:*
string



*Default:*

```nix
"."
```

*Declared by:*
 - [\./shopware-proxy\.nix](./shopware-proxy.nix)


