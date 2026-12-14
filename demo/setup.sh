#!/bin/sh
set -eu
php -r 'echo PHP_VERSION, " ", PHP_OS, " ", php_uname("m"), "\n";'
composer --no-plugins --version
sha256sum Tests/Handler/RotatingFileHandlerTest.php Handler/RotatingFileHandlerTrait.php vendor/monolog/monolog/src/Monolog/Handler/RotatingFileHandler.php
