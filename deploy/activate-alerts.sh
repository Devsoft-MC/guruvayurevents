#!/bin/bash
set -euo pipefail
cd /opt/guruvayurevents-alerts
umask 077
exec 9>activation.lock
flock -n 9
read -r secret
[[ $secret =~ ^[a-z]{16}$ ]] || exit 2
if [[ -f config/password ]]; then
    echo 'Alerts are already configured. No changes made.'
    exit 1
fi
trap 'rm -f config/password.pending' EXIT
printf '%s' "$secret" > config/password.pending
unset secret
chown 1654:1654 config/password.pending
docker compose run --rm -T mail activate
mv config/password.pending config/password
docker compose up -d
echo 'Gmail accepted the test message. Alerts are enabled for new enquiries.'
