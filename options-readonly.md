## shopware\.config-schema

Shopware package config schema



*Type:*
anything *(read only)*



*Default:*

```nix
"<parsed config-schema.json>"
```

*Declared by:*
 - [\./shopware/default\.nix](./shopware/default.nix)



## shopware\.modules\.admin-watcher\.domain



Domain on which the admin-watcher is available\.



*Type:*
string *(read only)*



*Default:*

```nix
"admin.shopware-devenv.localhost"
```

*Declared by:*
 - [\./shopware/modules/admin-watcher\.nix](./shopware/modules/admin-watcher.nix)



## shopware\.modules\.adminer\.domain



Domain on which the adminer is available\.



*Type:*
string *(read only)*



*Default:*

```nix
"adminer.shopware-devenv.localhost"
```

*Declared by:*
 - [\./shopware/modules/adminer\.nix](./shopware/modules/adminer.nix)



## shopware\.modules\.javascript\.auto-version



javascript version auto-detected based on the shopware version\.



*Type:*
package *(read only)*



*Default:*

```nix
"<nodejs_22 for 6.5 and 6.6, nodejs_24 for 6.7, nodejs_26 otherwise>"
```

*Declared by:*
 - [\./shopware/modules/javascript\.nix](./shopware/modules/javascript.nix)



## shopware\.modules\.mailpit\.domain



Domain on which mailpit is available\.



*Type:*
string *(read only)*



*Default:*

```nix
"mailpit.shopware-devenv.localhost"
```

*Declared by:*
 - [\./shopware/modules/mailpit\.nix](./shopware/modules/mailpit.nix)



## shopware\.modules\.mysql\.auto-version



MySQL/MariaDB package auto-detected based on the shopware version\.



*Type:*
package *(read only)*



*Default:*

```nix
"<mariadb_1011 for 6.5, mysql84 otherwise>"
```

*Declared by:*
 - [\./shopware/modules/mysql\.nix](./shopware/modules/mysql.nix)



## shopware\.modules\.php\.auto-version



PHP version auto-detected based on the shopware version\.



*Type:*
string *(read only)*



*Default:*

```nix
"<8.2 for 6.5 and 6.6, 8.4 for 6.7, 8.5 otherwise>"
```

*Declared by:*
 - [\./shopware/modules/php\.nix](./shopware/modules/php.nix)



## shopware\.modules\.rabbitmq\.domain



Domain on which rabbitmq management is available\.



*Type:*
string *(read only)*



*Default:*

```nix
"rabbitmq.shopware-devenv.localhost"
```

*Declared by:*
 - [\./shopware/modules/rabbitmq\.nix](./shopware/modules/rabbitmq.nix)



## shopware\.modules\.store-watcher\.domain



Domain on which the store-watcher is available\.



*Type:*
string *(read only)*



*Default:*

```nix
"store.shopware-devenv.localhost"
```

*Declared by:*
 - [\./shopware/modules/store-watcher\.nix](./shopware/modules/store-watcher.nix)



## shopware\.protocol



Determines the protocol used to access Shopware\.



*Type:*
one of “http”, “https” *(read only)*



*Default:*

```nix
"http"
```

*Declared by:*
 - [\./shopware/default\.nix](./shopware/default.nix)


