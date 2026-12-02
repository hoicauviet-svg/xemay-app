#!/usr/bin/env bash
# Đóng gói cửa sổ phát hành thành ứng dụng macOS: "Phát hành.app".
# Bấm đúp file này một lần, sau đó bấm đúp "Phát hành.app" để dùng.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

app="$root/Phát hành.app"
iconset_source="$root/macos/Runner/Assets.xcassets/AppIcon.appiconset"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"

cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Phát hành</string>
  <key>CFBundleDisplayName</key><string>Phát hành</string>
  <key>CFBundleIdentifier</key><string>vn.cuahang.xemay.release</string>
  <key>CFBundleExecutable</key><string>PhatHanh</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>11.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
</dict>
</plist>
PLIST

cat > "$app/Contents/MacOS/PhatHanh" <<'LAUNCHER'
#!/bin/bash
# Ứng dụng này chạy thẳng, không mở Terminal.
# Lỗi (nếu có) được ghi vào ~/Library/Logs/PhatHanh.log để còn tìm được nguyên nhân.
set -euo pipefail
here="$(cd "$(dirname "$0")/../Resources" && pwd)"
log="$HOME/Library/Logs/PhatHanh.log"
mkdir -p "$(dirname "$log")"
echo "--- $(date '+%Y-%m-%d %H:%M:%S') mở ứng dụng ---" >> "$log"

# Finder chạy app với PATH tối giản, nên "python3" dễ trỏ vào bản của Xcode;
# bản đó bị macOS chặn đọc thư mục Desktop/Downloads. Ưu tiên Python của python.org.
python=""
for candidate in /Library/Frameworks/Python.framework/Versions/3.*/bin/python3; do
  [[ -x "$candidate" ]] || continue
  if "$candidate" -c 'import tkinter' >/dev/null 2>&1; then
    python="$candidate"
  fi
done
if [[ -z "$python" ]]; then
  for candidate in "$(command -v python3 || true)" /usr/bin/python3; do
    if [[ -n "$candidate" && -x "$candidate" ]] && "$candidate" -c 'import tkinter' >/dev/null 2>&1; then
      python="$candidate"
      break
    fi
  done
fi
if [[ -z "$python" ]]; then
  echo "Không tìm thấy Python 3 có tkinter." >> "$log"
  osascript -e 'display dialog "Chưa tìm thấy Python 3 có tkinter.\nCài Python 3 từ python.org rồi mở lại." buttons {"OK"} default button 1' >/dev/null 2>&1 || true
  exit 1
fi

echo "python: $python" >> "$log"
exec "$python" "$here/repo/tool/release_app.py" "$@" 2>>"$log"
LAUNCHER
chmod 755 "$app/Contents/MacOS/PhatHanh"

# Trỏ về mã nguồn thật; sửa mã xong chỉ cần bấm đúp lại app.
ln -s "$root" "$app/Contents/Resources/repo"

if [[ -d "$iconset_source" ]]; then
  mkdir -p "$work/AppIcon.iconset"
  cp "$iconset_source/app_icon_16.png"   "$work/AppIcon.iconset/icon_16x16.png"
  cp "$iconset_source/app_icon_32.png"   "$work/AppIcon.iconset/icon_16x16@2x.png"
  cp "$iconset_source/app_icon_32.png"   "$work/AppIcon.iconset/icon_32x32.png"
  cp "$iconset_source/app_icon_64.png"   "$work/AppIcon.iconset/icon_32x32@2x.png"
  cp "$iconset_source/app_icon_128.png"  "$work/AppIcon.iconset/icon_128x128.png"
  cp "$iconset_source/app_icon_256.png"  "$work/AppIcon.iconset/icon_128x128@2x.png"
  cp "$iconset_source/app_icon_256.png"  "$work/AppIcon.iconset/icon_256x256.png"
  cp "$iconset_source/app_icon_512.png"  "$work/AppIcon.iconset/icon_256x256@2x.png"
  cp "$iconset_source/app_icon_512.png"  "$work/AppIcon.iconset/icon_512x512.png"
  cp "$iconset_source/app_icon_1024.png" "$work/AppIcon.iconset/icon_512x512@2x.png"
  iconutil -c icns "$work/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"
fi

echo "Đã tạo: $app"
echo "Bấm đúp \"Phát hành.app\" để mở cửa sổ phát hành (không có Terminal)."
