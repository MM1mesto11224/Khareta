#!/usr/bin/env bash
# ينشئ مفتاح توقيع أندرويد (مجاناً) ويطبع قيمة KEYSTORE_BASE64 لوضعها في أسرار GitHub.
set -e
keytool -genkeypair -v -keystore release.keystore -alias khareeta \
  -keyalg RSA -keysize 2048 -validity 10000 -storetype PKCS12
echo
echo "== انسخ هذا السطر كاملاً إلى سر KEYSTORE_BASE64 =="
base64 -w0 release.keystore 2>/dev/null || base64 release.keystore | tr -d '\n'
echo
echo "== احتفظ بنسخة احتياطية من release.keystore وكلمة المرور: ضياعهما يمنع تحديث التطبيق =="
