$ErrorActionPreference='Continue'
$key = "$env:USERPROFILE\.ssh\id_ed25519_kimi_5090"
$h = 'tangzh@10.19.138.148'
scp -i $key -o StrictHostKeyChecking=no C:\Users\tzh03\Downloads\kd-check-smtp.sh "${h}:/tmp/cs.sh" 2>&1 | Out-Null
ssh -i $key -o StrictHostKeyChecking=no -o ConnectTimeout=20 $h 'bash /tmp/cs.sh' 2>&1
