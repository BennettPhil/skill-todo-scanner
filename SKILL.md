---
name: todo-scanner
description: Scan a project directory for TODO, FIXME, and other comment tags, grouped by file with priority detection.
version: 0.1.0
license: Apache-2.0
---

# todo-scanner

Scans a project directory for TODO, FIXME, HACK, and other tagged comments. Groups results by file, detects priority levels like `TODO(high)`, and outputs as text or JSON.

## Purpose

Developers leave TODO and FIXME comments throughout codebases but lose track of them. This skill scans a directory recursively, finds tagged comments, extracts priority levels, and presents a grouped summary.

## Contract

- Scans all text files recursively in a given directory
- Finds lines matching `TODO`, `FIXME`, `HACK`, `XXX` by default
- Detects priority in parentheses: `TODO(high)`, `FIXME(critical)`, etc.
- Groups output by file path (relative to the scanned directory)
- Shows line number, tag type, priority (if any), and the comment text
- Skips binary files
- Exits 0 when items are found or no items found (with message), 2 on invalid input

## Inputs

- **Positional argument**: Directory path to scan (required)
- `--format text|json`: Output format (default: text)
- `--count`: Show summary counts instead of individual items
- `--tags TAG1,TAG2`: Custom tags to search for (overrides defaults)
- `--help`: Show usage

## Outputs

- **text** (default): Items grouped by file, one per line
- **json**: Array of objects with `file`, `line`, `type`, `priority`, `text` fields
- **count**: Summary showing counts per tag type

## Error Handling

- Missing directory argument: exit 2 with usage message
- Nonexistent directory: exit 2 with error message
- Empty directory / no matches: exit 0 with "No items found" message

## Testing

Run `scripts/test.sh` to verify all behavior. Tests are the source of truth.
