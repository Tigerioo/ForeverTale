"""Safe, pure-Python parser for World of Warcraft SavedVariables (.lua) files.

Never executes Lua code via eval/exec. Handles UTF-8 strings, Lua escape
sequences, inline comments (`-- [1]`), nested tables, and mixed arrays/dicts.
"""

from __future__ import annotations

import math
from dataclasses import dataclass
from typing import Any


class LuaParseError(ValueError):
    """Raised when a SavedVariables Lua file has invalid syntax."""


@dataclass(frozen=True)
class _Token:
    kind: str
    value: Any
    pos: int


def _tokenize(src: str) -> list[_Token]:
    tokens: list[_Token] = []
    i = 0
    n = len(src)

    while i < n:
        ch = src[i]

        # Whitespace
        if ch in " \t\r\n":
            i += 1
            continue

        # Comments: --[[ ... ]] or -- ...
        if ch == "-" and i + 1 < n and src[i + 1] == "-":
            if src[i : i + 4] == "--[[":
                end = src.find("]]", i + 4)
                if end == -1:
                    raise LuaParseError(f"Unterminated block comment at position {i}")
                i = end + 2
            else:
                nl = src.find("\n", i + 2)
                i = n if nl == -1 else nl + 1
            continue

        # Punctuation
        if ch in "{}[]=;,":
            tokens.append(_Token(ch, ch, i))
            i += 1
            continue

        # Quoted strings
        if ch in ('"', "'"):
            quote = ch
            start = i
            i += 1
            # Numeric escapes are individual *bytes* in Lua. Decode the complete
            # string once, including any multibyte UTF-8 characters they encode.
            buf = bytearray()
            chunk = i
            while i < n and src[i] != quote:
                c = src[i]
                if c == "\\":
                    buf.extend(src[chunk:i].encode("utf-8"))
                    i += 1
                    if i >= n:
                        raise LuaParseError(f"Unterminated escape at position {start}")
                    esc = src[i]
                    escape_map = {
                        "a": "\a",
                        "b": "\b",
                        "f": "\f",
                        "v": "\v",
                        "n": "\n",
                        "r": "\r",
                        "t": "\t",
                        "\\": "\\",
                        '"': '"',
                        "'": "'",
                    }
                    if esc in escape_map:
                        buf.append(ord(escape_map[esc]))
                        i += 1
                    elif esc.isdigit():
                        # Lua decimal escape \ddd (up to 3 digits)
                        j = i
                        while j < min(n, i + 3) and src[j].isdigit():
                            j += 1
                        code = int(src[i:j])
                        if code > 255:
                            raise LuaParseError(f"Invalid byte escape at position {i}")
                        buf.append(code)
                        i = j
                    else:
                        buf.extend(esc.encode("utf-8"))
                        i += 1
                    chunk = i
                else:
                    if c in "\r\n":
                        raise LuaParseError(f"Unescaped newline at position {i}")
                    i += 1
            if i >= n:
                raise LuaParseError(f"Unterminated string starting at position {start}")
            buf.extend(src[chunk:i].encode("utf-8"))
            i += 1  # consume closing quote
            try:
                text = buf.decode("utf-8")
            except UnicodeDecodeError as exc:
                raise LuaParseError(f"Invalid UTF-8 escape at position {start}") from exc
            tokens.append(_Token("STRING", text, start))
            continue

        # Numbers (including negative and scientific notation)
        if ch.isdigit() or (ch == "-" and i + 1 < n and (src[i + 1].isdigit() or src[i + 1] == ".")):
            start = i
            if src[i] == "-":
                i += 1
            has_dot = False
            has_exp = False
            while i < n:
                c = src[i]
                if c.isdigit():
                    i += 1
                elif c == "." and not has_dot and not has_exp:
                    has_dot = True
                    i += 1
                elif c in ("e", "E") and not has_exp:
                    has_exp = True
                    i += 1
                    if i < n and src[i] in ("+", "-"):
                        i += 1
                else:
                    break
            raw = src[start:i]
            try:
                val: int | float = float(raw) if (has_dot or has_exp) else int(raw)
            except ValueError as exc:
                raise LuaParseError(f"Invalid number at position {start}") from exc
            if isinstance(val, float) and not math.isfinite(val):
                raise LuaParseError(f"Number out of range at position {start}")
            tokens.append(_Token("NUMBER", val, start))
            continue

        # Identifiers / keywords
        if ch.isalpha() or ch == "_":
            start = i
            while i < n and (src[i].isalnum() or src[i] == "_"):
                i += 1
            ident = src[start:i]
            if ident == "true":
                tokens.append(_Token("BOOL", True, start))
            elif ident == "false":
                tokens.append(_Token("BOOL", False, start))
            elif ident == "nil":
                tokens.append(_Token("NIL", None, start))
            else:
                tokens.append(_Token("IDENT", ident, start))
            continue

        raise LuaParseError(f"Unexpected character {ch!r} at position {i}")

    tokens.append(_Token("EOF", None, n))
    return tokens


class _Parser:
    def __init__(self, tokens: list[_Token]) -> None:
        self._tokens = tokens
        self._idx = 0

    def _peek(self, offset: int = 0) -> _Token:
        pos = min(self._idx + offset, len(self._tokens) - 1)
        return self._tokens[pos]

    def _advance(self) -> _Token:
        tok = self._tokens[self._idx]
        self._idx += 1
        return tok

    def _expect(self, kind: str) -> _Token:
        tok = self._advance()
        if tok.kind != kind:
            raise LuaParseError(f"Expected {kind}, got {tok.kind} ({tok.value!r}) at pos {tok.pos}")
        return tok

    def parse_file(self) -> dict[str, Any]:
        result: dict[str, Any] = {}
        while self._peek().kind != "EOF":
            name_tok = self._expect("IDENT")
            if name_tok.value in result:
                raise LuaParseError(f"Duplicate SavedVariables assignment at pos {name_tok.pos}")
            self._expect("=")
            result[name_tok.value] = self._parse_value()
            if self._peek().kind == ";":
                self._advance()
        return result

    def _parse_value(self) -> Any:
        tok = self._peek()
        if tok.kind in ("STRING", "NUMBER", "BOOL", "NIL"):
            self._advance()
            return tok.value
        if tok.kind == "{":
            return self._parse_table()
        raise LuaParseError(f"Unexpected token {tok.kind} ({tok.value!r}) at pos {tok.pos}")

    def _parse_table(self) -> dict[Any, Any] | list[Any]:
        self._expect("{")
        items: dict[Any, Any] = {}
        next_array_idx = 1

        while self._peek().kind != "}":
            tok = self._peek()
            if tok.kind == "[":
                self._advance()
                key = self._parse_value()
                if isinstance(key, float) and key.is_integer():
                    key = int(key)
                if isinstance(key, bool) or not isinstance(key, (int, str)):
                    raise LuaParseError(f"Unsupported SavedVariables key at pos {tok.pos}")
                self._expect("]")
                self._expect("=")
            elif tok.kind == "IDENT" and self._peek(1).kind == "=":
                key = self._advance().value
                self._expect("=")
            else:
                key = next_array_idx
                next_array_idx += 1
            if key in items:
                raise LuaParseError(f"Duplicate SavedVariables table key at pos {tok.pos}")
            items[key] = self._parse_value()

            if self._peek().kind in (",", ";"):
                self._advance()
            elif self._peek().kind != "}":
                raise LuaParseError(f"Expected a separator at pos {self._peek().pos}")

        self._expect("}")

        if not items:
            return {}

        # Convert pure 1..N integer-keyed Lua tables into Python lists
        keys = list(items.keys())
        if all(isinstance(k, int) and not isinstance(k, bool) for k in keys):
            sorted_keys = sorted(keys)
            if sorted_keys == list(range(1, len(sorted_keys) + 1)):
                return [items[k] for k in sorted_keys]

        return items


def parse_saved_variables(lua_source: str) -> dict[str, Any]:
    """Parse a WoW SavedVariables Lua source string into Python dictionaries/lists."""
    # Strip optional UTF-8 BOM
    if lua_source.startswith("\ufeff"):
        lua_source = lua_source[1:]
    tokens = _tokenize(lua_source)
    return _Parser(tokens).parse_file()
