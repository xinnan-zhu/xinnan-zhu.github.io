#!/usr/bin/env python3
"""
Zero-dependency BibTeX -> Jekyll _data/publications.yml converter.

Usage:
    python3 scripts/bib2yaml.py [publications.bib] [_data/publications.yml]
"""

import re
import sys
from pathlib import Path

STANDARD_BIB_FIELDS = ("title", "author", "booktitle", "journal", "year", "volume", "number", "pages", "publisher", "doi", "url")


def parse_bib(text: str):
    entries = []
    # Strip full-line % comments
    lines = [ln for ln in text.splitlines() if not ln.lstrip().startswith("%")]
    src = "\n".join(lines)

    i = 0
    n = len(src)
    while i < n:
        at = src.find("@", i)
        if at == -1:
            break
        m = re.match(r"@(\w+)\s*\{\s*([^,\s]+)\s*,", src[at:])
        if not m:
            i = at + 1
            continue
        entry_type = m.group(1).lower()
        cite_key = m.group(2).strip()
        pos = at + m.end()

        depth = 1
        start_body = pos
        while pos < n and depth > 0:
            ch = src[pos]
            if ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
            pos += 1

        body = src[start_body : pos - 1]
        fields = parse_fields(body)
        entries.append((entry_type, cite_key, fields))
        i = pos
    return entries


def parse_fields(body: str):
    fields = {}
    i = 0
    n = len(body)
    while i < n:
        while i < n and body[i] in " \t\r\n,":
            i += 1
        if i >= n:
            break
        m = re.match(r"([A-Za-z0-9_\-]+)\s*=\s*", body[i:])
        if not m:
            break
        key = m.group(1).lower()
        i += m.end()
        if i >= n:
            break
        if body[i] == "{":
            depth = 1
            i += 1
            start = i
            while i < n and depth > 0:
                if body[i] == "{":
                    depth += 1
                elif body[i] == "}":
                    depth -= 1
                i += 1
            val = body[start : i - 1].strip()
        elif body[i] == '"':
            i += 1
            start = i
            while i < n and body[i] != '"':
                i += 1
            val = body[start:i].strip()
            i += 1
        else:
            start = i
            while i < n and body[i] not in ",\r\n":
                i += 1
            val = body[start:i].strip()
        fields[key] = re.sub(r"\s+", " ", val)
    return fields


def yaml_quote(s: str) -> str:
    escaped = s.replace("\\", "\\\\").replace('"', '\\"')
    return f'"{escaped}"'


def clean_bibtex_author(author_str: str) -> str:
    parts = [p.strip().rstrip("*†") for p in re.split(r"\s+and\s+", author_str)]
    formatted = []
    for p in parts:
        if "," in p:
            formatted.append(p)
        else:
            tokens = p.split()
            if len(tokens) >= 2:
                formatted.append(f"{tokens[-1]}, {' '.join(tokens[:-1])}")
            else:
                formatted.append(p)
    return " and ".join(formatted)


def build_clean_bibtex(entry_type: str, key: str, fields: dict) -> str:
    lines = [f"@{entry_type}{{{key},"]
    present = [k for k in STANDARD_BIB_FIELDS if k in fields]
    pad = max((len(k) for k in present), default=9)
    for idx, k in enumerate(present):
        val = clean_bibtex_author(fields[k]) if k == "author" else fields[k]
        comma = "," if idx < len(present) - 1 else ""
        lines.append(f"  {k.ljust(pad)} = {{{val}}}{comma}")
    lines.append("}")
    return "\n".join(lines)


def emit_yaml(entries) -> str:
    out = [
        "# Auto-generated from publications.bib via scripts/bib2yaml.py",
        "# You may edit either publications.bib (and re-run) or this YAML directly.",
        "",
    ]
    for entry_type, key, f in entries:
        authors_display = ", ".join(p.strip() for p in re.split(r"\s+and\s+", f.get("author", "")))
        venue = f.get("venue") or f.get("booktitle") or f.get("journal") or "Preprint"
        year = f.get("year", "2026")
        venue_short = f.get("venue_short") or f"{venue.split()[0]} '{str(year)[-2:]}"
        selected = str(f.get("selected", "false")).lower() == "true"
        topics = [t.strip() for t in f.get("topics", "Research").split(",") if t.strip()]

        out.append(f"- id: {yaml_quote(key)}")
        out.append(f"  title: {yaml_quote(f.get('title', 'Untitled'))}")
        out.append(f"  authors: {yaml_quote(authors_display)}")
        out.append(f"  venue: {yaml_quote(venue)}")
        out.append(f"  venue_short: {yaml_quote(venue_short)}")
        out.append(f"  year: {year}")
        if f.get("award"):
            out.append(f"  award: {yaml_quote(f['award'])}")
        out.append(f"  selected: {'true' if selected else 'false'}")
        out.append("  topics:")
        for t in topics:
            out.append(f"    - {yaml_quote(t)}")
        out.append(f"  teaser: {yaml_quote(f.get('teaser', '/assets/img/teaser-sparse.svg'))}")
        if f.get("tldr"):
            out.append(f"  tldr: {yaml_quote(f['tldr'])}")
        if f.get("github_stars"):
            out.append(f"  github_stars: {yaml_quote(f['github_stars'])}")

        links = {k: f[k] for k in ("paper", "arxiv", "code", "project", "dataset", "model") if f.get(k)}
        if links:
            out.append("  links:")
            for lk, lv in links.items():
                out.append(f"    {lk}: {yaml_quote(lv)}")

        if f.get("abstract"):
            out.append(f"  abstract: {yaml_quote(f['abstract'])}")

        bib = build_clean_bibtex(entry_type, key, f)
        out.append("  bibtex: |-")
        for bl in bib.splitlines():
            out.append(f"    {bl}")
        out.append("")
    return "\n".join(out)


def main():
    root = Path(__file__).resolve().parent.parent
    bib_path = Path(sys.argv[1]) if len(sys.argv) > 1 else root / "publications.bib"
    out_path = Path(sys.argv[2]) if len(sys.argv) > 2 else root / "_data" / "publications.yml"

    entries = parse_bib(bib_path.read_text(encoding="utf-8"))
    out_path.write_text(emit_yaml(entries), encoding="utf-8")
    try:
        display_out = out_path.resolve().relative_to(root)
    except ValueError:
        display_out = out_path
    print(f"Synced {len(entries)} publications: {bib_path.name} -> {display_out}")


if __name__ == "__main__":
    main()
