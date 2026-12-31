#!/usr/bin/env bash
set -euo pipefail

APP_PATH="${1:?请传入 .app 路径}"
OUTPUT_PATH="${2:-unsigned.ipa}"

rm -rf Payload
mkdir -p Payload
cp -R "$APP_PATH" Payload/
ditto -c -k --sequesterRsrc --keepParent Payload "$OUTPUT_PATH"
echo "已生成 $OUTPUT_PATH"
