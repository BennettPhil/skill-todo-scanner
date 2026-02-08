# todo-scanner

Scan a project directory for TODO, FIXME, and other comment tags, grouped by file with priority detection.

## Quick Start

```bash
./scripts/run.sh /path/to/project
```

## Usage

```bash
# Default text output grouped by file
./scripts/run.sh ./src

# JSON output
./scripts/run.sh --format json ./src

# Summary counts only
./scripts/run.sh --count ./src

# Custom tags
./scripts/run.sh --tags "TODO,FIXME,HACK,NOTE" ./src
```

## Testing

```bash
./scripts/test.sh
```

Tests are the source of truth — they define the behavioral contract.
