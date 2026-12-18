[![build status](https://gitlab.scale.sc/sc-puppet/puppet-sc_apache/badges/master/build.svg)](https://gitlab.scale.sc/sc-puppet/puppet-sc_apache/commits/master)

# sc_apache

#### Table of Contents

1. [Overview](#overview)
2. [Module Description - What the module does and why it is useful](#module-description)
3. [Setup - The basics of getting started with sc_apache](#setup)
    * [What sc_apache affects](#what-sc_apache-affects)
    * [Beginning with sc_apache](#beginning-with-sc_apache)
4. [Usage - Configuration options and additional functionality](#usage)

## Overview

ScaleCommerce Wrapper Module for puppetlabs-apache. Manages Supervisord, vhosts, OPCache, ZendGuard Loader, IonCube.

## Module Description

This module uses hiera to configure Apache ressources.

## Setup

### What sc_apache affects

* apache
* apache modules
* supervisord
* ZendGuard Loader
* PHP OPCache
* IonCube Loader
* Local vhosts for monitoring


### Beginning with sc_apache

You will need a working hiera-Setup (https://docs.puppetlabs.com/hiera/3.1/complete_example.html).

Check out our solultion for Puppet-Hiera-Roles (https://github.com/ScaleCommerce/puppet-hiera-roles).

## Usage: Apache vhosts

Put this into your node.yaml or role.yaml. See [Documentation of puppetlabs-apache](https://github.com/puppetlabs/puppetlabs-apache) for details on vhost syntax.
```
---
classes:
  - sc_apache

sc_apache::vhosts:
  # Default vhost matches all servernames which are not configured in any vhost
  default:
    docroot: /var/www/catchall/web
    default_vhost: true
  # other vhosts
  www.example.com:
    server_aliases: ['example.com']
    docroot: /var/www/www.example.com/web
    override: ['All']
  # add php.ini settings per vhost
  www.domain.de:
    server_aliases: ['deomain.de']
    docroot: /var/www/www.domain.de/web
    override: ['All']
    php_values:
      tideways.api_key: 'xxx'
      tideways.framework: 'shopware'
```

## Usage: Apache Modules
```
sc_apache::modules:
  - rewrite
  - auth_basic
  - deflate
  - expires
  - headers
  - remoteip
  - status
  - authz_user
  - authz_groupfile
  - alias
  - authn_core
  - authn_file
  - reqtimeout
  - negotiation
  - autoindex
  - access_compat
  - env
```

## Usage: PHP

```
classes:
  - sc_apache
  - sc_apache::php
  - sc_apache::tideways
  - sc_apache::zendopcache # this class installs zendopcache in php 5.4
  - sc_apache::ioncube
  - sc_apache::zendguard

sc_apache::php::major_version: '5.6'
sc_apache::php::ini_settings:
  apache2:
    session.gc_maxlifetime: 604800
    error_reporting: "E_ALL & ~E_DEPRECATED & ~E_STRICT & ~E_NOTICE"
    max_execution_time: 60
  cli:
    max_execution_time: 1200

sc_apache::php::modules:
  - mysql
  - gd
  - mcrypt
  - curl
  - intl
  - xsl
```

## Usage: Static paths

Paths that must only serve static files, typically upload and media folders: denies PHP execution in
them for all vhosts, so an uploaded webshell is not run. Writes `conf.d/05-sc-static-paths.conf`;
a customer `.htaccess` cannot open it again.

```
classes:
  - sc_apache::static
```

Default paths: media, thumbnail, thumbnails, upload, uploads, fileadmin, typo3temp, mediafiles,
out/pictures, files, bilder, images. They are plain relative paths, matched case-insensitively at any
depth, on two sides:

| side | blocks |
|------|--------|
| URL  | `.php`, `.phtml`, `.phar`, `.pht`, `.phps` requests whose URL contains the path |
| file | the same extensions for files that lie in the path on disk, whatever URL led there. Also switches mod_php off there, which covers other extensions that a `.htaccess` maps to PHP |

```
# add paths
sc_apache::static::extra_paths:
  - userfiles

# take paths out again, wins over extra: a static path as a whole,
# or a path below one for a customer script that has to live there.
# PHP runs there again, so keep it narrow
sc_apache::static::exclude_paths:
  - images
  - media/catalog/flipbook

# keep mod_php on in the paths on the file side
sc_apache::static::php_engine_off: false

# switch it off, removes the config file
sc_apache::static::ensure: absent
```

The file side matches the whole path on disk, also above the docroot. A docroot from `sc_apache::vhosts`
that contains one of the paths (`/var/www/media`) is handled: there the match starts below the docroot.
Docroots and `Alias` targets defined elsewhere are not seen, use `exclude_paths` for those.

## Usage: Lock Apache

Kill switch, for example for a compromised node: stops Apache and makes sure nothing starts it again.

```
sc_apache::locked: true
```

Stopping the service is not enough, because supervisor, monit, logrotate (`apache2ctl graceful`) or a
person can start it again. So this also writes `conf.d/00-sc-locked.conf` with an `Error` directive:
every start then fails while the config is loaded, with that message in the log. Setting it back to
`false` removes the file and starts Apache again.

To lock a node at once, without waiting for Puppet:

```
echo 'Error "Apache is locked on this node, do not start it"' > /etc/apache2/conf.d/00-sc-locked.conf
supervisorctl stop apache2
```

Stop Apache through the process supervisor as shown (`zpctl stop apache2` on zpinit nodes), which sends a
signal. `apache2ctl stop` fails while the lock file exists, because it loads the config first.

Then set `sc_apache::locked: true`, otherwise the next Puppet run removes the file and starts Apache.

## Testing

When making changes you can test this module locally with [gitlab-runner on Mac OSX](https://docs.gitlab.com/runner/install/osx.html)

`gitlab-runner exec docker --env "GIT_STRATEGY=none" --docker-volumes `pwd`:/builds/project-0 xenial:7.2:puppet5`
