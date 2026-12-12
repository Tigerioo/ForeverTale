#!/usr/bin/env python3
"""ForeverTale AddOn static integrity, Lua syntax/balance, TOC & locale validator.

Zero external Python dependencies; automatically invokes `luac5.1`, `luac`, or
`luajit -bl` when available (and can require native bytecode verification via
`--require-luac` in CI).
"""

from __future__ import annotations

import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ADDON_DIR = ROOT / "addon"
SUB_ADDONS = (
    "ForeverTale",
    "ForeverTale_UI",
    "ForeverTale_Pets",
    "ForeverTale_LocaleEN",
)

# Keywords that open/close Lua lexical blocks
_BLOCK_OPENERS = {"function", "if", "do", "repeat"}
# `for` and `while` end their header with `do`, which is already counted by `do`!


def _strip_lua_to_tokens(source: str, rel_path: str) -> tuple[list[tuple[str, str, int]], list[str]]:
    """Tokenize Lua source into structural symbols & identifiers while checking strings/comments."""
    tokens: list[tuple[str, str, int]] = []
    errors: list[str] = []
    n = len(source)
    i = 0
    line = 1

    def _match_long_bracket(pos: int) -> int | None:
        if pos >= n or source[pos] != "[":
            return None
        j = pos + 1
        while j < n and source[j] == "=":
            j += 1
        if j < n and source[j] == "[":
            return j - pos - 1  # number of '='
        return None

    while i < n:
        ch = source[i]
        if ch == "\n":
            line += 1
            i += 1
            continue
        if ch in " \t\r\f\v":
            i += 1
            continue

        # Comments: --[[...]] or --...
        if ch == "-" and i + 1 < n and source[i + 1] == "-":
            i += 2
            eq = _match_long_bracket(i)
            if eq is not None:
                start_line = line
                i += eq + 2
                closer = "]" + ("=" * eq) + "]"
                end_idx = source.find(closer, i)
                if end_idx == -1:
                    errors.append(f"{rel_path}:{start_line}: unterminated long comment")
                    break
                line += source[i:end_idx].count("\n")
                i = end_idx + len(closer)
            else:
                nl = source.find("\n", i)
                if nl == -1:
                    break
                i = nl
            continue

        # Long string literal [[...]] / [=[...]=]
        if ch == "[":
            eq = _match_long_bracket(i)
            if eq is not None:
                start_line = line
                i += eq + 2
                closer = "]" + ("=" * eq) + "]"
                end_idx = source.find(closer, i)
                if end_idx == -1:
                    errors.append(f"{rel_path}:{start_line}: unterminated long string")
                    break
                line += source[i:end_idx].count("\n")
                i = end_idx + len(closer)
                tokens.append(("str", "", start_line))
                continue

        # Short string literal '...' or "..."
        if ch in ("'", '"'):
            quote = ch
            start_line = line
            i += 1
            closed = False
            while i < n:
                c = source[i]
                if c == "\\":
                    if i + 1 < n and source[i + 1] == "\n":
                        line += 1
                    i += 2
                    continue
                if c == "\n":
                    errors.append(f"{rel_path}:{start_line}: unescaped newline in string literal")
                    line += 1
                    i += 1
                    closed = True
                    break
                if c == quote:
                    i += 1
                    closed = True
                    break
                i += 1
            if not closed:
                errors.append(f"{rel_path}:{start_line}: unterminated string literal")
            tokens.append(("str", "", start_line))
            continue

        # Identifiers / keywords
        if ch.isalpha() or ch == "_":
            j = i + 1
            while j < n and (source[j].isalnum() or source[j] == "_"):
                j += 1
            word = source[i:j]
            tokens.append(("id", word, line))
            i = j
            continue

        # Numeric literals (consume digits & decimal point so `4.0` never leaves `.` as prev token)
        if ch.isdigit():
            j = i + 1
            while j < n and (source[j].isalnum() or source[j] == "."):
                j += 1
            tokens.append(("num", source[i:j], line))
            i = j
            continue

        # Multi-dot operators (`...` vararg and `..` concat) must NOT look like field access `.`
        if ch == ".":
            if source[i : i + 3] == "...":
                tokens.append(("op", "...", line))
                i += 3
                continue
            if source[i : i + 2] == "..":
                tokens.append(("op", "..", line))
                i += 2
                continue
            tokens.append(("sym", ".", line))
            i += 1
            continue

        # Punctuation / brackets
        if ch in "()[]:{}":
            tokens.append(("sym", ch, line))
            i += 1
            continue

        # Emit any other operator/separator so prev_kind/prev_val never stays stale on `.` or `:`
        tokens.append(("op", ch, line))
        i += 1

    return tokens, errors


def check_lua_structure(path: Path) -> list[str]:
    """Verify UTF-8 decoding, string/comment closure, bracket matching & Lua block balance."""
    rel = str(path.relative_to(ROOT))
    try:
        raw = path.read_text(encoding="utf-8")
    except UnicodeDecodeError as exc:
        return [f"{rel}: invalid UTF-8 ({exc})"]

    tokens, errors = _strip_lua_to_tokens(raw, rel)
    if errors:
        return errors

    bracket_stack: list[tuple[str, int]] = []
    block_stack: list[tuple[str, int]] = []
    pairs = {")": "(", "]": "[", "}": "{"}

    prev_kind = ""
    prev_val = ""
    for kind, val, ln in tokens:
        if kind == "sym":
            if val in "([{":
                bracket_stack.append((val, ln))
            elif val in ")]}":
                if not bracket_stack or bracket_stack[-1][0] != pairs[val]:
                    top = bracket_stack[-1] if bracket_stack else ("<empty>", 0)
                    errors.append(f"{rel}:{ln}: mismatched '{val}' (top is '{top[0]}' from line {top[1]})")
                else:
                    bracket_stack.pop()
        elif kind == "id" and not (prev_kind == "sym" and prev_val in (".", ":")):
            if val in _BLOCK_OPENERS:
                block_stack.append((val, ln))
            elif val == "until":
                if not block_stack or block_stack[-1][0] != "repeat":
                    top = block_stack[-1] if block_stack else ("<empty>", 0)
                    errors.append(f"{rel}:{ln}: unexpected 'until' (top block is '{top[0]}' from line {top[1]})")
                else:
                    block_stack.pop()
            elif val == "end":
                if not block_stack or block_stack[-1][0] == "repeat":
                    top = block_stack[-1] if block_stack else ("<empty>", 0)
                    errors.append(f"{rel}:{ln}: unexpected 'end' (top block is '{top[0]}' from line {top[1]})")
                else:
                    block_stack.pop()
        prev_kind, prev_val = kind, val

    for sym, ln in bracket_stack:
        errors.append(f"{rel}:{ln}: unclosed '{sym}'")
    for blk, ln in block_stack:
        errors.append(f"{rel}:{ln}: unclosed '{blk}' block")

    return errors


def find_native_lua_compiler() -> list[str] | None:
    """Return a command prefix capable of compiling Lua 5.1 syntax without executing code."""
    for bin_name in ("luac5.1", "luac"):
        found = shutil.which(bin_name)
        if found:
            return [found, "-p"]
    luajit = shutil.which("luajit")
    if luajit:
        return [luajit, "-bl"]
    return None


def check_tocs_and_files() -> tuple[list[Path], dict[str, str], list[str]]:
    """Verify every .toc entry exists, no orphan .lua files exist, and extract versions."""
    errors: list[str] = []
    registered: set[Path] = set()
    versions: dict[str, str] = {}

    for sub in SUB_ADDONS:
        sub_dir = ADDON_DIR / sub
        toc = sub_dir / f"{sub}.toc"
        if not toc.exists():
            errors.append(f"Missing TOC file: {toc.relative_to(ROOT)}")
            continue
        for ln_no, raw_line in enumerate(toc.read_text(encoding="utf-8").splitlines(), start=1):
            line = raw_line.strip()
            if not line:
                continue
            if line.startswith("## Version:"):
                versions[f"{sub}.toc"] = line.split(":", 1)[1].strip()
                continue
            if line.startswith("#"):
                continue
            target = sub_dir / line.replace("\\", "/")
            if not target.exists():
                errors.append(f"{toc.relative_to(ROOT)}:{ln_no}: missing file '{line}'")
            else:
                registered.add(target.resolve())

    all_lua = sorted(p.resolve() for p in ADDON_DIR.rglob("*.lua"))
    for lua_file in all_lua:
        if lua_file not in registered:
            errors.append(f"Orphan Lua file not listed in any .toc: {lua_file.relative_to(ROOT)}")

    return all_lua, versions, errors


def check_versions(toc_versions: dict[str, str]) -> list[str]:
    """Keep the four modules, release notes and companion on the same version."""
    versions = dict(toc_versions)

    core_lua = ADDON_DIR / "ForeverTale" / "Core" / "Core.lua"
    m_core = re.search(r'^AC\.VERSION\s*=\s*"([^"]+)"', core_lua.read_text(encoding="utf-8"), re.M)
    if m_core:
        versions["Core.lua"] = m_core.group(1)

    pyproj = ROOT / "backend" / "pyproject.toml"
    m_py = re.search(r'^version\s*=\s*"([^"]+)"', pyproj.read_text(encoding="utf-8"), re.M)
    if m_py:
        versions["backend/pyproject.toml"] = m_py.group(1)
    for path, pattern in (
        ("backend/azeroth_chronicle/__init__.py", r'^__version__\s*=\s*"([^"]+)"'),
        ("addon/ForeverTale_UI/Core/Changelog.lua", r'^\s*version\s*=\s*"([^"]+)"'),
        ("CHANGELOG.md", r'^## \[(\d+\.\d+\.\d+)\]'),
    ):
        match = re.search(pattern, (ROOT / path).read_text(encoding="utf-8"), re.M)
        versions[path] = match.group(1) if match else "missing"

    unique = set(versions.values())
    if len(unique) != 1:
        summary = ", ".join(f"{k}={v}" for k, v in sorted(versions.items()))
        return [f"Version mismatch across repo: {summary}"]
    return []


def check_locale_parity(lua_files: list[Path]) -> tuple[int, list[str]]:
    """Report static L[\"...\"] keys missing from LocalesEN.lua."""
    en_path = ADDON_DIR / "ForeverTale_LocaleEN" / "LocalesEN.lua"
    en_text = en_path.read_text(encoding="utf-8")
    en_keys = set(re.findall(r'\["((?:[^"\\]|\\.)*)"\]\s*=', en_text))

    used_keys: set[str] = set()
    for f in lua_files:
        if f.resolve() == en_path.resolve():
            continue
        txt = f.read_text(encoding="utf-8")
        for m in re.findall(r'\bL\["((?:[^"\\]|\\.)*)"\]', txt):
            # Ignore pure ASCII keys that naturally pass through unchanged
            if any(ord(ch) > 127 for ch in m):
                used_keys.add(m)

    missing = sorted(used_keys - en_keys)
    return len(used_keys), missing


def check_drill_routes(lua_files: list[Path]) -> list[str]:
    """Catch dead links to journal pages before packaging the load-on-demand UI."""
    calls = re.compile(r'\bDrill\.(Push|RegisterView)\(\s*"([^"]+)"')
    registered: set[str] = set()
    links: list[tuple[str, str]] = []
    for path in lua_files:
        for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            for method, key in calls.findall(line.split("--", 1)[0]):
                if method == "RegisterView":
                    registered.add(key)
                else:
                    links.append((key, f"{path.relative_to(ROOT)}:{number}"))
    return [f"{loc}: unknown drill route {key}" for key, loc in links if key not in registered]


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate ForeverTale WoW AddOn files.")
    parser.add_argument("--require-luac", action="store_true", help="Fail if no native luac/luajit binary is available")
    parser.add_argument("--strict-versions", action="store_true", help="Fail on version mismatch across .toc / Core.lua / pyproject.toml")
    parser.add_argument("--strict-locale", action="store_true", help="Fail if any Chinese L[...] key is missing from LocalesEN.lua")
    args = parser.parse_args()

    errors: list[str] = []

    lua_files, toc_versions, toc_errors = check_tocs_and_files()
    errors.extend(toc_errors)
    errors.extend(check_drill_routes(lua_files))

    for lua_file in lua_files:
        errors.extend(check_lua_structure(lua_file))

    compiler = find_native_lua_compiler()
    if compiler:
        for lua_file in lua_files:
            proc = subprocess.run([*compiler, str(lua_file)], capture_output=True)
            if proc.returncode != 0:
                err_txt = proc.stderr.decode("utf-8", errors="replace").strip()
                errors.append(f"Native Lua compile error ({lua_file.relative_to(ROOT)}): {err_txt}")
    elif args.require_luac:
        errors.append("Native Lua compiler (luac5.1 / luac / luajit) not found on PATH (--require-luac)")

    ver_errors = check_versions(toc_versions)
    if args.strict_versions:
        errors.extend(ver_errors)
    elif ver_errors:
        for w in ver_errors:
            print(f"[WARN] {w}")

    total_keys, missing_en = check_locale_parity(lua_files)
    if missing_en:
        msg = f"LocaleEN missing {len(missing_en)}/{total_keys} CJK L[...] keys (sample: {missing_en[:5]})"
        if args.strict_locale:
            errors.append(msg)
        else:
            print(f"[WARN] {msg}")

    if errors:
        print(f"[FAIL] ForeverTale AddOn lint found {len(errors)} error(s):", file=sys.stderr)
        for e in errors:
            print(f"  - {e}", file=sys.stderr)
        return 1

    compiler_note = " ".join(compiler) if compiler else "python-structural-only"
    print(
        f"[OK] ForeverTale AddOn lint passed: {len(lua_files)} Lua files checked "
        f"({compiler_note}), 4 TOCs verified, {total_keys - len(missing_en)}/{total_keys} EN locale keys matched."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
