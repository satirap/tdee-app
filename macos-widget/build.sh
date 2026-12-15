#!/bin/bash
# Generate the Xcode project and (optionally) build it.
#   ./build.sh          → stamp + generate TDEEWidget.xcodeproj
#   ./build.sh build    → also compile the host app (needs a signing team)
set -euo pipefail
cd "$(dirname "$0")"

if [ ! -f Local.xcconfig ]; then
  echo "⚠️  ไม่มี Local.xcconfig — คัดลอกจากตัวอย่างก่อน แล้วใส่ PIN:"
  echo "    cp Local.xcconfig.example Local.xcconfig && edit Local.xcconfig"
  exit 1
fi

./stamp-widget.sh

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "❌ ต้องมี xcodegen ก่อน:  brew install xcodegen"
  echo "   (หรือสร้างโปรเจกต์ด้วยมือตาม README.md)"
  exit 1
fi

xcodegen generate
echo "✅ สร้าง TDEEWidget.xcodeproj แล้ว"

if [ "${1:-}" = "build" ]; then
  xcodebuild -project TDEEWidget.xcodeproj -scheme TDEEWidgetHost -configuration Debug build
else
  echo "เปิดใน Xcode:  open TDEEWidget.xcodeproj"
  echo "→ เลือก target ทั้งสอง ตั้ง Signing Team ของคุณ → Run (host app) ครั้งนึง"
  echo "→ เปิดศูนย์การแจ้งเตือน → แก้ไขวิดเจ็ต → เพิ่ม \"TDEE ต้น\""
fi
