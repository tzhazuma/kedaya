#!/usr/bin/env bash
grep -oE "^[A-Z_]+=" ~/kedaya-new/services/api/.env | sort
echo '--- mail sender impl ---'
grep -rn "class .*MailSender\|sendCode\|mock" ~/kedaya-new/services/api/src/modules/auth/data/*.ts 2>/dev/null | head -5
