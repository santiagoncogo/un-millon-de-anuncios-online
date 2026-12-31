#!/usr/bin/env bash
set -euo pipefail
umask 077
test "$GITHUB_ACTIONS" = true
here=$(pwd)
tmp=$(mktemp -d /tmp/uma-wp.XXXXXXXX)
trap 'if [ -S "$tmp/db.sock" ]; then mysqladmin --no-defaults --socket="$tmp/db.sock" -uroot shutdown >/dev/null 2>&1 || true; fi; if [[ "$tmp" =~ ^/tmp/uma-wp\.[a-zA-Z0-9]{8}$ ]]; then rm -rf -- "$tmp"; fi' EXIT
curl --proto '=https' --proto-redir '=https' --location --fail --silent --show-error --max-time 70 --retry 1 https://wordpress.org/wordpress-7.2.tar.gz -o "$tmp/core.tar.gz" ||
  curl --proto '=https' --proto-redir '=https' --location --fail --silent --show-error --max-time 70 https://wordpress.org/latest.tar.gz -o "$tmp/core.tar.gz"
tar -xzf "$tmp/core.tar.gz" -C "$tmp" --no-same-owner
test ! -e "$tmp/wordpress/wp-config.php"
mkdir "$tmp/db"
mkdir -p "$tmp/wordpress/wp-content/plugins/uma-flutter-2027"
cp ../uma-flutter-2027/*.php "$tmp/wordpress/wp-content/plugins/uma-flutter-2027/"
unzip -qq UMA-Moderacion-1.0.3.zip -d "$tmp/wordpress/wp-content/plugins/"
unzip -qq UMA-Diagnostico-Moderacion-1.0.0.zip -d "$tmp/wordpress/wp-content/plugins/"
cp ../theme-build/uma-flutter-2027-theme/{centro168.php,editorial169.php,studio169.php,firmantes.json} "$tmp/"
cp wordpress.php "$tmp/"
touch "$tmp/solo-uma-qa"
mysqld --no-defaults --initialize-insecure --datadir="$tmp/db" --log-error="$tmp/sql.log"
mysqld --no-defaults --datadir="$tmp/db" --socket="$tmp/db.sock" --skip-networking --mysqlx=0 --secure-file-priv=NULL --log-error="$tmp/sql.log" --pid-file="$tmp/server.pid" --daemonize
mysql --no-defaults --socket="$tmp/db.sock" -uroot -e 'CREATE DATABASE qa_uma CHARACTER SET utf8mb4; SELECT VERSION() AS MySQL;'
cd "$tmp"
for phase in preparar normal probar restaurar; do
  sudo -n unshare --net -- runuser -u "$(id -un)" -- env -i PATH=/usr/bin:/bin HOME="$tmp" TMPDIR="$tmp" php \
    -d disable_functions='mail,exec,system,shell_exec,passthru,popen,proc_open,fsockopen,stream_socket_client,curl_exec,curl_multi_exec' \
    -d allow_url_fopen=0 -d sendmail_path=/bin/false -d memory_limit=512M -d open_basedir="$tmp" \
    -d display_errors=1 -d error_reporting=32767 "$tmp/wordpress.php" "$phase"
done
cd "$here"
