#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
setting() { sed -n "s/^$1=//p" .env | tr -d "\"'\r"; }
server="$(setting SSH_USER)@$(setting SERVER_IPV4)"
echo 'Guruvayur Events • Email alerts'
echo 'Open https://myaccount.google.com/apppasswords in the Ambadi Flowers Gmail account.'
echo 'Create an app password named Guruvayur Events. Do not enter your regular password.'
read -r -s -p 'Paste the 16-letter app password here (hidden), then press Return: ' secret
printf '\n'
secret=${secret// /}
if [[ ! $secret =~ ^[a-z]{16}$ ]]; then
    echo 'Expected a 16-letter Gmail app password. Nothing was sent.'
    exit 1
fi
read -r -p 'Send a test to the configured Ambadi Flowers Gmail account and enable alerts there? Type YES: ' answer
[[ $answer = YES ]] || { echo 'Cancelled.'; exit 0; }
printf '%s\n' "$secret" | ssh -T -o BatchMode=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=10 -p "$(setting SSH_PORT)" "$server" 'bash /opt/guruvayurevents-alerts/activate-alerts.sh'
unset secret
