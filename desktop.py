#!/usr/bin/env python3
"""Small, argv-only bridge to the installed Omarchy workspace implementation."""
import heapq
import json
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys

TAG = "nov-dock-borderless"
# Borderless is one setting for every window on floating workspaces, kept
# across restarts; the dock applies it to windows as they open or move in.
BORDERLESS_FILE = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "nov-dock/borderless"
# The Alt+Tab focus glow is on unless this file exists; the Hyprland hook
# checks for it before asking the dock to draw the glow.
NO_FOCUS_GLOW_FILE = BORDERLESS_FILE.with_name("no-focus-glow")
# Exposé (three-finger swipe up) is on unless this file exists.
NO_EXPOSE_FILE = BORDERLESS_FILE.with_name("no-expose")
# The dock shows each app's own icon instead of Omarchy's theme-colored one
# while this file exists; off by default.
ORIGINAL_ICONS_FILE = BORDERLESS_FILE.with_name("original-icons")


def run(*args):
    return subprocess.run(args, check=True, text=True, capture_output=True, timeout=5).stdout.strip()


def mode(workspace):
    if not str(workspace).isdigit() or int(workspace) < 1:
        return "dwindle"
    state = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "omarchy/workspace-layouts"
    for path in (state / f"{workspace}.lua", state / "default.lua"):
        if path.exists():
            match = re.search(r'(?:mode|default)\s*=\s*"([a-z]+)"', path.read_text())
            if match:
                return match[1]
    return "dwindle"


def state(workspace=None):
    active = json.loads(run("hyprctl", "activewindow", "-j"))
    if workspace is None:
        workspace = json.loads(run("hyprctl", "activeworkspace", "-j")).get("id", -1)
    active_workspace = active.get("workspace", {}).get("id", -1)
    return {"floating": mode(workspace) == "floating", "address": active.get("address", ""),
            "title": active.get("title", ""), "borderless": borderless(), "focusGlow": not NO_FOCUS_GLOW_FILE.exists(),
            "expose": not NO_EXPOSE_FILE.exists(), "originalIcons": ORIGINAL_ICONS_FILE.exists(),
            "canControl": bool(active.get("floating")) and mode(active_workspace) == "floating"}


def borderless():
    return BORDERLESS_FILE.exists()


def set_border(window, hidden):
    """Show or hide one window's border; a no-op when it is already so."""
    address = window.get("address", "")
    if not re.fullmatch(r"0x[0-9a-fA-F]+", address) or (TAG in window.get("tags", [])) == hidden:
        return
    target = f'window = "address:{address}"'
    run("hyprctl", "dispatch", f'hl.dsp.window.set_prop({{ prop = "border_size", value = "{"0" if hidden else "unset"}", {target} }})')
    run("hyprctl", "dispatch", f'hl.dsp.window.tag({{ tag = "{"+" if hidden else "-"}{TAG}", {target} }})')


def on_floating_workspace(window, modes):
    workspace = window.get("workspace", {}).get("id", -1)
    if workspace not in modes:
        modes[workspace] = mode(workspace)
    return bool(window.get("floating")) and modes[workspace] == "floating"


def apply_borders(address=None):
    """Bring every floating window (or just one) in line with the setting."""
    hidden = borderless()
    modes = {}
    for window in json.loads(run("hyprctl", "clients", "-j")):
        if address and window.get("address") != address:
            continue
        if hidden and on_floating_workspace(window, modes):
            set_border(window, True)
        elif TAG in window.get("tags", []) and (not hidden or not on_floating_workspace(window, modes)):
            set_border(window, False)


def toggle_borders():
    if borderless():
        BORDERLESS_FILE.unlink(missing_ok=True)
    else:
        BORDERLESS_FILE.parent.mkdir(parents=True, exist_ok=True)
        BORDERLESS_FILE.touch()
    # The rule in ~/.config/hypr/nov-floating-dock.lua covers windows from
    # their first frame; open windows are brought in line below.
    try:
        run("hyprctl", "eval", f'hl.window_rule({{ name = "nov-dock-borderless", enabled = {"true" if borderless() else "false"} }})')
    except subprocess.SubprocessError:
        pass
    apply_borders()


def control(action, address):
    if not re.fullmatch(r"0x[0-9a-fA-F]+", address):
        raise ValueError("Invalid window address")
    windows = json.loads(run("hyprctl", "clients", "-j"))
    window = next((w for w in windows if w.get("address") == address), None)
    if not window or not window.get("floating") or mode(window.get("workspace", {}).get("id", -1)) != "floating":
        raise ValueError("The window is no longer on a floating workspace")
    target = f'window = "address:{address}"'
    if action == "minimize":
        run("omarchy-hyprland-window-minimize", address)
    else:
        raise ValueError("Unknown action")


VISIBILITY_BEFORE_OFF_FILE = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "nov-dock/visibility-before-off"


def toggle_dock():
    """Turn the dock off, or back on as it was before (Super+Alt+D)."""
    current = run("omarchy-dock", "visibility").strip()
    if current != "off":
        VISIBILITY_BEFORE_OFF_FILE.parent.mkdir(parents=True, exist_ok=True)
        VISIBILITY_BEFORE_OFF_FILE.write_text(current + "\n")
        run("omarchy-dock", "visibility", "off")
        return
    try:
        before = VISIBILITY_BEFORE_OFF_FILE.read_text().strip()
    except OSError:
        before = ""
    run("omarchy-dock", "visibility", before if before in ("always", "first-app", "hidden") else "always")


# The Downloads stack draws each file with the icon set's nov-dock-<kind>
# icon, in the theme's colors (see icons/build.py).
FILE_KINDS = {
    "text": "txt text log nfo md markdown rst org adoc asciidoc tex srt vtt sub ass readme me",
    "code": "c h cc cpp cxx hpp hh hxx cs java kt kts scala go rs swift m mm py pyw rb php pl pm lua "
            "js mjs cjs jsx ts tsx vue svelte html htm xhtml css scss sass less qml dart zig nim hs elm "
            "ex exs erl clj cljs lisp el vim r jl sql diff patch asm s cmake mk makefile gradle",
    "data": "json jsonc json5 xml yaml yml toml ini cfg conf env properties plist ics vcf ldif lock",
    "document": "doc docx docm dot dotx odt ott rtf pages wpd abw epub mobi azw azw3 fb2 djvu xps oxps",
    "spreadsheet": "xls xlsx xlsm xlsb xltx ods ots csv tsv numbers",
    "presentation": "ppt pptx pptm pps ppsx pot potx odp otp key",
    "image": "png jpg jpeg jpe jfif gif webp avif heic heif jxl bmp tif tiff ico icns svg svgz psd xcf "
             "kra ora raw cr2 cr3 nef arw dng orf rw2 raf exr hdr tga",
    "audio": "mp3 flac ogg oga opus wav wave aac m4a m4b wma aif aiff alac ape mid midi mka",
    "video": "mp4 m4v mkv webm mov avi wmv flv mpg mpeg mpe m2ts mts ts3 3gp ogv vob",
    "archive": "zip tar gz tgz bz2 tbz tbz2 xz txz zst tzst lz lzma lz4 7z rar cab arj lha z cpio jar war",
    "package": "iso img dmg appimage deb rpm apk exe msi msix flatpak flatpakref snap pkg vhd vhdx qcow2 vdi vmdk",
    "font": "ttf otf woff woff2 ttc pfb pfa fon bdf pcf",
    "script": "sh bash zsh fish ksh csh ps1 psm1 bat cmd command",
    "pdf": "pdf",
}
KIND_OF_SUFFIX = {suffix: kind for kind, suffixes in FILE_KINDS.items() for suffix in suffixes.split()}
KIND_OF_MIME = {
    "application/pdf": "pdf", "application/json": "data", "application/xml": "data", "text/csv": "spreadsheet",
    "application/x-sh": "script", "application/x-shellscript": "script",
}


def looks_like_text(path):
    """A file with no known suffix counts as text when its start has no NUL
    byte and reads as UTF-8."""
    try:
        with open(path, "rb") as f:
            head = f.read(4096)
    except OSError:
        return False
    if not head or b"\0" in head:
        return False
    try:
        head.decode("utf-8")
    except UnicodeDecodeError as error:
        # A multi-byte character cut off at the end of the read is fine.
        return error.start >= len(head) - 3
    return True


def file_kind(name, path=None):
    lower = name.lower()
    # Two-part suffixes first: archive.tar.gz, a package's .pkg.tar.zst.
    if lower.endswith((".pkg.tar.zst", ".pkg.tar.xz")):
        return "package"
    stem, _, suffix = lower.rpartition(".")
    if stem and suffix in KIND_OF_SUFFIX:
        return KIND_OF_SUFFIX[suffix]
    if not stem and lower in ("makefile", "dockerfile", "justfile", "rakefile", "gemfile", "pkgbuild"):
        return "code"
    if not stem and lower.startswith(("readme", "license", "licence", "changelog", "authors", "copying")):
        return "text"
    import mimetypes
    mime = mimetypes.guess_type(name)[0] or ""
    if mime in KIND_OF_MIME:
        return KIND_OF_MIME[mime]
    major = mime.split("/")[0]
    if major in ("image", "audio", "video", "font"):
        return major
    if major == "text":
        return "text"
    if any(word in mime for word in ("zip", "compressed", "archive", "tar")):
        return "archive"
    if not mime and path is not None and looks_like_text(path):
        return "text"
    return "file"


def downloads(directory=None, limit=8):
    path = Path(directory or run("xdg-user-dir", "DOWNLOAD")).expanduser().absolute()
    def entries():
        with os.scandir(path) as files:
            for entry in files:
                if entry.name.startswith(".") or entry.name.endswith((".part", ".crdownload", ".download")):
                    continue
                try:
                    yield (entry.stat().st_mtime_ns, entry.name, entry.is_dir())
                except OSError:
                    continue
    items = heapq.nlargest(limit, entries()) if path.is_dir() else []
    import mimetypes
    def icon(name, directory):
        if directory:
            return "folder"
        mime = mime_of(name)
        if mime == "application/pdf":
            return "application-pdf"
        return {"image": "image-x-generic", "video": "video-x-generic", "audio": "audio-x-generic",
                "text": "text-x-generic"}.get(mime.split('/')[0], "application-x-generic")
    def mime_of(name):
        return mimetypes.guess_type(name)[0] or "application/octet-stream"
    # Plain text and source-like files open in the editor (nvim in a
    # terminal) rather than through their desktop entry.
    text_types = {"application/json", "application/xml", "application/x-sh", "application/x-shellscript",
                  "application/toml", "application/yaml", "application/x-yaml", "application/javascript",
                  "application/sql", "application/x-python"}
    text_suffixes = {".txt", ".md", ".log", ".csv", ".conf", ".ini", ".cfg", ".lua", ".toml", ".yaml", ".yml",
                     ".json", ".sh", ".py", ".js", ".ts", ".rs", ".go", ".c", ".h", ".cpp", ".hpp", ".qml",
                     ".nfo", ".srt", ".env", ".diff", ".patch"}
    def text(name, directory):
        if directory:
            return False
        mime = mimetypes.guess_type(name)[0] or ""
        return mime.startswith("text/") or mime in text_types or Path(name).suffix.lower() in text_suffixes
    return {"uri": path.as_uri(), "items": [
        {"name": name, "uri": (path / name).as_uri(), "path": str(path / name), "directory": directory,
         "icon": icon(name, directory), "mime": "" if directory else mime_of(name).replace("/", "-"),
         "kind": "" if directory else file_kind(name, path / name), "text": text(name, directory)}
        for _, name, directory in items]}


def new_window(desktop_id):
    import gi
    gi.require_version("Gio", "2.0")
    from gi.repository import Gio
    if not desktop_id or '/' in desktop_id or '\x00' in desktop_id:
        raise ValueError("Invalid desktop id")
    info = Gio.DesktopAppInfo.new(desktop_id if desktop_id.endswith('.desktop') else desktop_id + '.desktop')
    if not info:
        raise ValueError("Application desktop entry not found")
    executable = Path(info.get_executable() or '').name
    args = [word.replace('%%', '%') for word in shlex.split(info.get_commandline() or '')
            if not re.fullmatch(r'%[fFuUdDnNickvm]', word)]
    # These applications otherwise commonly activate a running window/tab.
    browsers = ('chromium', 'chromium-browser', 'google-chrome', 'google-chrome-stable', 'brave', 'brave-browser', 'firefox', 'librewolf', 'helium')
    if executable in browsers:
        args.insert(1, '--new-window')
        subprocess.Popen(['uwsm-app', '--', *args], start_new_session=True,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    elif 'new-window' in info.list_actions():
        info.launch_action('new-window', None)
    elif info.get_boolean('Terminal'):
        subprocess.Popen(['omarchy-launch-tui', *args], start_new_session=True,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    else:
        # Bypass D-Bus activation for a new process (e.g. terminals and editors).
        # Single-window applications ultimately decide whether to accept it.
        subprocess.Popen(['uwsm-app', '--', *args], start_new_session=True,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def main():
    command, *args = sys.argv[1:]
    if command == "state":
        print(json.dumps(state(args[0] if args else None)))
    elif command == "downloads":
        print(json.dumps(downloads()))
    elif command in ("focus-glow", "expose", "original-icons"):
        marker = {"focus-glow": NO_FOCUS_GLOW_FILE, "expose": NO_EXPOSE_FILE,
                  "original-icons": ORIGINAL_ICONS_FILE}[command]
        if marker.exists():
            marker.unlink()
        else:
            marker.parent.mkdir(parents=True, exist_ok=True)
            marker.touch()
    elif command == "border":
        toggle_borders()
    elif command == "apply-borders":
        apply_borders(args[0] if args else None)
    elif command == "toggle-dock":
        toggle_dock()
    elif command == "new-window":
        new_window(args[0])
    else:
        control(command, args[0])


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.SubprocessError, IndexError) as error:
        print(str(error), file=sys.stderr)
        sys.exit(1)
