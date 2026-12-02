#!/usr/bin/env python3
"""GUI phát hành: nhập phiên bản, số build, nội dung thay đổi rồi đẩy lên GitHub.

Chạy:  python3 tool/release_app.py
Kiểm tra nhanh không mở cửa sổ:  python3 tool/release_app.py --check
"""
from __future__ import annotations

import argparse
import queue
import re
import subprocess
import sys
import threading
import tkinter as tk
from pathlib import Path
from tkinter import messagebox, scrolledtext, ttk

APP_TITLE = 'Phát hành Xe Máy Toàn Hợp'
NOTES_FILE = 'RELEASE_NOTES.md'
REPO_SLUG = 'hoicauviet-svg/xemay-app'

VERSION_RE = re.compile(r'^\d+\.\d+\.\d+$')
PUBSPEC_RE = re.compile(r'(?m)^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$')
SECRET_RE = re.compile(
    r'(^|/)\.env($|\.)|\.pem$|credentials\.json$|(^|/)test-results/'
)


class ReleaseError(Exception):
    """Lỗi nghiệp vụ, hiển thị nguyên văn cho người dùng."""


def repo_root() -> Path:
    return Path(__file__).resolve().parent.parent


# --------------------------------------------------------------------------
# Đọc / ghi phiên bản
# --------------------------------------------------------------------------


def read_versions(root: Path) -> tuple[str, int]:
    """Đọc version trong pubspec.yaml và đối chiếu với app_version.dart."""
    pubspec = (root / 'pubspec.yaml').read_text(encoding='utf-8')
    match = PUBSPEC_RE.search(pubspec)
    if match is None:
        raise ReleaseError('Không đọc được version trong pubspec.yaml.')
    name, build = match.group(1), int(match.group(2))
    version_file = (root / 'lib/core/app_version.dart').read_text(encoding='utf-8')
    if f"static const name = '{name}';" not in version_file:
        raise ReleaseError('lib/core/app_version.dart không khớp tên phiên bản.')
    if f'static const build = {build};' not in version_file:
        raise ReleaseError('lib/core/app_version.dart không khớp số build.')
    return name, build


def write_versions(root: Path, name: str, build: int) -> None:
    pubspec_path = root / 'pubspec.yaml'
    pubspec = pubspec_path.read_text(encoding='utf-8')
    match = PUBSPEC_RE.search(pubspec)
    if match is None:
        raise ReleaseError('Không đọc được version trong pubspec.yaml.')
    pubspec_path.write_text(
        pubspec[: match.start()] + f'version: {name}+{build}' + pubspec[match.end():],
        encoding='utf-8',
    )
    version_path = root / 'lib/core/app_version.dart'
    version_file = version_path.read_text(encoding='utf-8')
    version_file = re.sub(
        r"static const name = '[^']*';",
        f"static const name = '{name}';",
        version_file,
        count=1,
    )
    version_file = re.sub(
        r'static const build = \d+;',
        f'static const build = {build};',
        version_file,
        count=1,
    )
    version_path.write_text(version_file, encoding='utf-8')


def read_notes(root: Path) -> str:
    path = root / NOTES_FILE
    return path.read_text(encoding='utf-8') if path.exists() else ''


def write_notes(root: Path, text: str) -> None:
    (root / NOTES_FILE).write_text(text.rstrip() + '\n', encoding='utf-8')


MAX_COMMITS = 30


def commits_since_release(root: Path) -> list[str]:
    """Tiêu đề các commit mới hơn lần phát hành gần nhất, cũ đến mới."""
    out = run(root, 'git', 'log', '--no-merges', '--format=%s', '-n', '400')
    subjects = [line.strip() for line in out.splitlines() if line.strip()]
    collected: list[str] = []
    for subject in subjects:
        if subject.startswith('Release '):
            break
        collected.append(subject)
        if len(collected) >= MAX_COMMITS:
            break
    collected.reverse()
    return collected


def suggest_notes(root: Path) -> str:
    """Gợi ý nội dung thay đổi từ git để người dùng sửa lại trước khi đăng."""
    lines = [f'- {commit}' for commit in commits_since_release(root)]
    pending = [f for f in changed_files(root) if f != NOTES_FILE]
    if pending:
        lines.append(f'- Còn {len(pending)} file thay đổi chưa commit.')
    return '\n'.join(lines)


# --------------------------------------------------------------------------
# Kiểm tra dữ liệu nhập
# --------------------------------------------------------------------------


def validate(version: str, build: str) -> tuple[str, int]:
    name = version.strip()
    if not VERSION_RE.match(name):
        raise ReleaseError('Phiên bản phải có dạng 1.2.3 (chỉ số và dấu chấm).')
    raw = build.strip()
    if not raw.isdigit() or int(raw) < 1:
        raise ReleaseError('Số build phải là số nguyên lớn hơn 0.')
    return name, int(raw)


# --------------------------------------------------------------------------
# Git
# --------------------------------------------------------------------------


def run(root: Path, *args: str) -> str:
    result = subprocess.run(
        args,
        cwd=root,
        capture_output=True,
        text=True,
        encoding='utf-8',
        errors='replace',
    )
    if result.returncode != 0:
        detail = (result.stderr or result.stdout).strip()
        raise ReleaseError(detail or f'Lệnh thất bại: {" ".join(args)}')
    return result.stdout.strip()


def changed_files(root: Path) -> list[str]:
    out = run(root, 'git', 'status', '--porcelain')
    return [line[3:] for line in out.splitlines() if line.strip()]


def check_repository(root: Path, log) -> list[str]:
    """Các kiểm tra an toàn trước khi đẩy bản phát hành."""
    if run(root, 'git', 'rev-parse', '--is-inside-work-tree') != 'true':
        raise ReleaseError('Không phải git repo.')
    branch = run(root, 'git', 'rev-parse', '--abbrev-ref', 'HEAD')
    if branch != 'main':
        raise ReleaseError(f'Chỉ phát hành trên nhánh main. Đang ở {branch}.')
    files = changed_files(root)
    secrets = [f for f in files if SECRET_RE.search(f)]
    if secrets:
        raise ReleaseError(
            'Dừng lại vì có thể chứa bí mật:\n' + '\n'.join(secrets)
        )
    log('Đang kiểm tra GitHub...')
    run(root, 'git', 'fetch', 'origin', 'main')
    counts = run(root, 'git', 'rev-list', '--left-right', '--count', 'origin/main...HEAD')
    behind, ahead = (int(x) for x in counts.split())
    if behind and ahead:
        raise ReleaseError(
            'Nhánh main lệch với GitHub. Hợp nhất thủ công rồi chạy lại.'
        )
    if behind:
        log('Đang cập nhật từ GitHub...')
        run(root, 'git', 'pull', '--ff-only', 'origin', 'main')
    return files


def publish(
    root: Path,
    version: str,
    build: str,
    notes: str,
    include_others: bool,
    log,
) -> str:
    name, number = validate(version, build)
    label = f'{name}+{number}'
    log(f'Bắt đầu phát hành {label}')
    files = check_repository(root, log)
    others = [f for f in files if f not in (NOTES_FILE,)]
    if others and not include_others:
        log(f'Bỏ qua {len(others)} thay đổi khác (không nằm trong bản phát hành).')

    log('Đang ghi phiên bản...')
    write_versions(root, name, number)
    write_notes(root, notes)

    if include_others:
        run(root, 'git', 'add', '-A')
    else:
        run(root, 'git', 'add', 'pubspec.yaml', 'lib/core/app_version.dart', NOTES_FILE)

    staged = run(root, 'git', 'diff', '--cached', '--name-only')
    if not staged.strip():
        raise ReleaseError('Không có thay đổi nào để phát hành.')

    log('Đang tạo commit...')
    run(root, 'git', 'commit', '-m', f'Release {label} so shop PCs download the new installer.')
    log('Đang đẩy lên GitHub...')
    run(root, 'git', 'push', 'origin', 'HEAD')
    log(f'Đã đẩy {label} lên GitHub.')
    return label


# --------------------------------------------------------------------------
# Giao diện
# --------------------------------------------------------------------------


class ReleaseWindow(tk.Tk):
    def __init__(self, root: Path):
        super().__init__()
        self.root_dir = root
        self.events: queue.Queue[tuple[str, str]] = queue.Queue()
        self.busy = False

        self.title(APP_TITLE)
        self.geometry('760x640')
        self.minsize(640, 560)

        frame = ttk.Frame(self, padding=16)
        frame.pack(fill='both', expand=True)
        frame.columnconfigure(0, weight=1)

        self.status = tk.StringVar(value='')
        ttk.Label(frame, textvariable=self.status, font=('', 12, 'bold')).grid(
            row=0, column=0, sticky='w'
        )

        row = ttk.Frame(frame)
        row.grid(row=1, column=0, sticky='w', pady=(12, 0))
        ttk.Label(row, text='Phiên bản').pack(side='left')
        self.version = tk.StringVar()
        ttk.Entry(row, textvariable=self.version, width=14).pack(side='left', padx=(8, 20))
        ttk.Label(row, text='Số build').pack(side='left')
        self.build = tk.StringVar()
        ttk.Entry(row, textvariable=self.build, width=10).pack(side='left', padx=(8, 0))

        ttk.Label(frame, text='Nội dung thay đổi').grid(row=2, column=0, sticky='w', pady=(16, 4))
        self.notes = scrolledtext.ScrolledText(frame, height=10, wrap='word')
        self.notes.grid(row=3, column=0, sticky='nsew')
        frame.rowconfigure(3, weight=1)

        self.include_others = tk.BooleanVar(value=True)
        ttk.Checkbutton(
            frame,
            text='Gói cả các thay đổi khác đang chờ (nếu không, bản phát hành chỉ gồm phiên bản và ghi chú)',
            variable=self.include_others,
        ).grid(row=4, column=0, sticky='w', pady=(10, 0))

        buttons = ttk.Frame(frame)
        buttons.grid(row=5, column=0, sticky='w', pady=(12, 0))
        self.publish_button = ttk.Button(
            buttons, text='Phát hành', command=self.on_publish
        )
        self.publish_button.pack(side='left')
        ttk.Button(buttons, text='Lấy thay đổi từ git', command=self.on_suggest).pack(
            side='left', padx=(10, 0)
        )
        ttk.Button(buttons, text='Tải lại thông tin', command=self.refresh).pack(
            side='left', padx=(10, 0)
        )

        ttk.Label(frame, text='Nhật ký').grid(row=6, column=0, sticky='w', pady=(16, 4))
        self.log_view = scrolledtext.ScrolledText(frame, height=10, wrap='word', state='disabled')
        self.log_view.grid(row=7, column=0, sticky='nsew')
        frame.rowconfigure(7, weight=1)

        self.refresh()
        self.after(120, self.drain)
        # Khi mở từ Finder, tiến trình có thể chạy nền: ép cửa sổ lên trước.
        self.after(150, self._bring_to_front)

    def _bring_to_front(self) -> None:
        try:
            self.deiconify()
            self.lift()
            self.attributes('-topmost', True)
            self.focus_force()
            self.after(600, lambda: self.attributes('-topmost', False))
        except tk.TclError:
            pass

    # -- tiện ích ---------------------------------------------------------

    def log(self, message: str) -> None:
        self.events.put(('log', message))

    def drain(self) -> None:
        try:
            while True:
                _, message = self.events.get_nowait()
                self.log_view.configure(state='normal')
                self.log_view.insert('end', message + '\n')
                self.log_view.see('end')
                self.log_view.configure(state='disabled')
        except queue.Empty:
            pass
        self.after(120, self.drain)

    def refresh(self) -> None:
        try:
            name, build = read_versions(self.root_dir)
        except (OSError, ReleaseError) as error:
            self.status.set(f'Không đọc được phiên bản: {error}')
            return
        self.status.set(f'Phiên bản hiện tại: {name}+{build}')
        if not self.version.get():
            self.version.set(name)
        if not self.build.get():
            self.build.set(str(build + 1))
        if not self.notes.get('1.0', 'end').strip():
            try:
                self.notes.insert('1.0', suggest_notes(self.root_dir))
            except (OSError, ReleaseError):
                pass

    def on_suggest(self) -> None:
        try:
            text = suggest_notes(self.root_dir)
        except (OSError, ReleaseError) as error:
            messagebox.showerror(APP_TITLE, str(error))
            return
        if not text:
            messagebox.showinfo(
                APP_TITLE, 'Chưa có commit mới nào kể từ bản phát hành trước.'
            )
            return
        self.notes.delete('1.0', 'end')
        self.notes.insert('1.0', text)

    # -- hành động --------------------------------------------------------

    def on_publish(self) -> None:
        if self.busy:
            return
        try:
            name, number = validate(self.version.get(), self.build.get())
        except ReleaseError as error:
            messagebox.showerror(APP_TITLE, str(error))
            return
        notes = self.notes.get('1.0', 'end').strip()
        if not notes:
            if not messagebox.askyesno(
                APP_TITLE, 'Chưa nhập nội dung thay đổi. Vẫn phát hành?'
            ):
                return
        if not messagebox.askyesno(
            APP_TITLE,
            f'Phát hành {name}+{number} lên GitHub?\n\n'
            'GitHub Actions sẽ dựng bộ cài Windows và đăng bản phát hành.',
        ):
            return

        self.busy = True
        self.publish_button.state(['disabled'])
        include = self.include_others.get()
        threading.Thread(
            target=self._publish_worker,
            args=(name, number, notes, include),
            daemon=True,
        ).start()

    def _publish_worker(self, name: str, number: int, notes: str, include: bool) -> None:
        try:
            label = publish(
                self.root_dir, name, str(number), notes, include, self.log
            )
            self.after(0, lambda: self._finished(label, None))
        except (ReleaseError, OSError) as error:
            self.after(0, lambda: self._finished(None, str(error)))

    def _finished(self, label: str | None, error: str | None) -> None:
        self.busy = False
        self.publish_button.state(['!disabled'])
        if error is not None:
            self.log(f'LỖI: {error}')
            messagebox.showerror(APP_TITLE, error)
            return
        self.log('Hoàn tất.')
        self.status.set(f'Đã phát hành {label}')
        self.build.set(str(int(self.build.get()) + 1))
        messagebox.showinfo(
            APP_TITLE,
            f'Đã đẩy {label} lên GitHub.\n\n'
            f'Theo dõi: https://github.com/{REPO_SLUG}/actions\n'
            f'Bản phát hành: https://github.com/{REPO_SLUG}/releases/latest',
        )


# --------------------------------------------------------------------------
# Chế độ dòng lệnh
# --------------------------------------------------------------------------


def check(root: Path) -> int:
    try:
        name, build = read_versions(root)
    except (OSError, ReleaseError) as error:
        print(f'LỖI: {error}')
        return 1
    branch = run(root, 'git', 'rev-parse', '--abbrev-ref', 'HEAD')
    files = changed_files(root)
    commits = commits_since_release(root)
    print(f'Phiên bản hiện tại : {name}+{build}')
    print(f'Nhánh              : {branch}')
    print(f'Thay đổi đang chờ  : {len(files)} file')
    print(f'Commit từ bản trước: {len(commits)}')
    print(f'Ghi chú phát hành  : {NOTES_FILE} ({len(read_notes(root))} ký tự)')
    return 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=APP_TITLE)
    parser.add_argument(
        '--check', action='store_true', help='chỉ in thông tin, không mở cửa sổ'
    )
    args = parser.parse_args(argv)
    root = repo_root()
    if args.check:
        return check(root)
    try:
        window = ReleaseWindow(root)
    except tk.TclError as error:
        print(f'Không mở được giao diện: {error}', file=sys.stderr)
        return 1
    window.mainloop()
    return 0


if __name__ == '__main__':
    raise SystemExit(main(sys.argv[1:]))
