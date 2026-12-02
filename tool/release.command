#!/usr/bin/env bash
# Bấm đúp file này trong Finder để mở cửa sổ phát hành.
# Nhập phiên bản, số build, nội dung thay đổi rồi bấm "Phát hành".
# GitHub Actions dựng bộ cài Windows rồi đăng bản phát hành.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

if ! command -v python3 >/dev/null 2>&1; then
  echo "Chưa có python3. Cài Python 3 rồi chạy lại." >&2
  read -r -p "Nhấn Enter để đóng cửa sổ." _
  exit 1
fi

if ! python3 -c 'import tkinter' >/dev/null 2>&1; then
  echo "Python này thiếu tkinter. Cài bản Python có Tk (python.org) rồi chạy lại." >&2
  read -r -p "Nhấn Enter để đóng cửa sổ." _
  exit 1
fi

exec python3 tool/release_app.py "$@"
