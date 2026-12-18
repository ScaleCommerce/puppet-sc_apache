# == Class: sc_apache::static
#
# Paths that must only serve static files, typically upload and media folders:
# denies PHP execution in them for all vhosts, so an uploaded webshell is not
# run. Writes conf.d/05-sc-static-paths.conf with two layers:
#
#  URL side  (<LocationMatch>)  - the request URL contains one of the paths
#  File side (<DirectoryMatch>) - the file on disk lies in one of the paths,
#                                 whatever URL led there (Alias, ...)
#
# Both merge after .htaccess, so a customer .htaccess cannot open it again.
#
# The file side matches the whole path on disk, also above the docroot: a vhost
# with docroot /var/www/media would lose all of its PHP. For docroots from
# sc_apache::vhosts this is handled, the match then starts below the docroot.
# Docroots and Alias targets defined elsewhere are not seen; use exclude_paths
# for those.
#
# === Variables
#
# [*ensure*]
#  present, absent - absent removes the config file again
#
# [*extra_paths*]
#  additional static paths
#
# [*exclude_paths*]
#  paths to take out again: one of the static paths as a whole ('images'), or
#  a path below one ('media/catalog/flipbook') for a customer script that has
#  to live there. PHP runs there again, so keep them narrow.
#
# [*php_engine_off*]
#  true, false - also switch mod_php off in the paths on the file side. Covers
#  other file extensions that a .htaccess maps to PHP (AddHandler, AddType,
#  SetHandler).
#
# Paths are plain relative paths ('media', 'out/pictures'), matched
# case-insensitively at any depth. Exclude wins over extra.
#
# === Examples
#
# ---
# classes:
#   - sc_apache::static
#
# sc_apache::static::extra_paths:
#   - userfiles
# sc_apache::static::exclude_paths:
#   - images
#   - media/catalog/flipbook
#
# # switch it off
# sc_apache::static::ensure: absent
#
# === Copyright
#
# Copyright 2026 ScaleCommerce GmbH.
#
class sc_apache::static (
  Enum['present', 'absent'] $ensure         = 'present',
  Array[Sc_apache::Relpath] $extra_paths    = [],
  Array[Sc_apache::Relpath] $exclude_paths  = [],
  Boolean                   $php_engine_off = true,
){
  include sc_apache

  $default_paths = [
    'media', 'thumbnail', 'thumbnails', 'upload', 'uploads', 'fileadmin', 'typo3temp', 'mediafiles',
    'out/pictures', 'files', 'bilder', 'images',
  ]
  # regex fragments; everything the PHP handler is mapped to plus .phps
  $extensions = ['php[0-9]?', 'phtml', 'phar', 'pht', 'phps']

  $known    = unique(downcase($default_paths + $extra_paths))
  $excluded = unique(downcase($exclude_paths))

  # A typo here would silently leave a customer script blocked.
  $excluded.each |$path| {
    unless $known.any |$static| { $path == $static or $path[0, length($static) + 1] == "${static}/" } {
      fail("sc_apache::static::exclude_paths: '${path}' is not one of the static paths or below one (${join($known, ', ')})")
    }
  }

  $paths = $known - $excluded
  # Excluded paths below a path that stays static are left open inside the regex.
  $open_paths = ($excluded - $known).filter |$path| {
    $paths.any |$static| { $path[0, length($static) + 1] == "${static}/" }
  }

  # A docroot like /var/www/media contains a static path itself. For those the
  # file side only looks at the path below the docroot. Longest first, so that
  # a nested docroot wins over the one around it.
  $docroots = unique($sc_apache::vhosts.map |$name, $vhost| { regsubst("${vhost['docroot']}", '/+$', '') })
  $docroots_with_path = $docroots.filter |$docroot| {
    $paths.any |$static| { "/${static}/" in "${docroot}/" }
  }
  $skip_docroots = sort($docroots_with_path) |$a, $b| { compare(length($b), length($a)) }

  if $ensure == 'present' and !empty($paths) {
    $config_ensure = 'present'
  } else {
    $config_ensure = 'absent'
  }

  # Verifies the syntax before Apache is restarted and removes the file again
  # if it is invalid. Not while sc_apache::locked: the config then fails to
  # load on purpose and the check would remove this file on every run.
  apache::custom_config { 'sc-static-paths':
    ensure        => $config_ensure,
    priority      => '05',
    verify_config => !$sc_apache::locked,
    content       => epp('sc_apache/static.conf.epp', {
      paths          => $paths,
      open_paths     => $open_paths,
      skip_docroots  => $skip_docroots,
      extensions     => $extensions,
      php_engine_off => $php_engine_off,
    }),
  }
}
