#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMPDIR=$(mktemp -d)
trap 'rm -rf "$TMPDIR"' EXIT

PASS=0
FAIL=0
TOTAL=0

pass() { ((PASS++)); ((TOTAL++)); echo "  PASS: $1"; }
fail() { ((FAIL++)); ((TOTAL++)); echo "  FAIL: $1 -- $2"; }

assert_eq() {
  local description="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    pass "$description"
  else
    fail "$description" "expected '$expected', got '$actual'"
  fi
}

assert_exit_code() {
  local description="$1" expected_code="$2"
  shift 2
  set +e
  "$@" >/dev/null 2>&1
  local actual_code=$?
  set -e
  if [ "$expected_code" -eq "$actual_code" ]; then
    pass "$description"
  else
    fail "$description" "expected exit code $expected_code, got $actual_code"
  fi
}

assert_contains() {
  local description="$1" needle="$2" haystack="$3"
  if echo "$haystack" | grep -qF -- "$needle"; then
    pass "$description"
  else
    fail "$description" "output does not contain '$needle'"
  fi
}

assert_not_contains() {
  local description="$1" needle="$2" haystack="$3"
  if echo "$haystack" | grep -qF -- "$needle"; then
    fail "$description" "output should not contain '$needle'"
  else
    pass "$description"
  fi
}

echo "Running tests for: todo-scanner"
echo "================================"

# --- Setup test project ---
mkdir -p "$TMPDIR/src" "$TMPDIR/lib" "$TMPDIR/docs"

cat > "$TMPDIR/src/app.js" << 'EOF'
// Main application entry
function start() {
  // TODO: add proper error handling
  console.log("starting");
  // FIXME: this crashes on empty input
  process(null);
}

// TODO(high): implement authentication
function login() {}

// TODO(low): add color output
function render() {}
EOF

cat > "$TMPDIR/src/utils.js" << 'EOF'
// TODO: refactor this function
function parse(input) {
  return input.split(",");
}

// FIXME(critical): SQL injection vulnerability
function query(sql) {
  return db.exec(sql);
}
EOF

cat > "$TMPDIR/lib/helper.py" << 'EOF'
# TODO: add type hints
def helper():
    pass

# HACK: workaround for upstream bug
def patch():
    pass
EOF

cat > "$TMPDIR/docs/notes.md" << 'EOF'
# Project Notes
This is just documentation, no TODOs here.
EOF

# --- Happy path tests ---
echo ""
echo "Happy path:"

result=$("$SCRIPT_DIR/run.sh" "$TMPDIR")
assert_contains "finds TODO in app.js" "TODO" "$result"
assert_contains "finds FIXME in app.js" "FIXME" "$result"
assert_contains "finds TODO in utils.js" "utils.js" "$result"
assert_contains "finds TODO in helper.py" "helper.py" "$result"
assert_contains "groups by file" "src/app.js" "$result"
assert_not_contains "excludes docs with no TODOs" "notes.md" "$result"

# Priority detection
result_prio=$("$SCRIPT_DIR/run.sh" "$TMPDIR")
assert_contains "detects high priority" "high" "$result_prio"
assert_contains "detects low priority" "low" "$result_prio"
assert_contains "detects critical priority" "critical" "$result_prio"

# --- JSON output ---
echo ""
echo "JSON output:"

result_json=$("$SCRIPT_DIR/run.sh" --format json "$TMPDIR")
assert_contains "json has opening bracket" "[" "$result_json"
assert_contains "json has file field" '"file"' "$result_json"
assert_contains "json has type field" '"type"' "$result_json"
assert_contains "json has line field" '"line"' "$result_json"
assert_contains "json has text field" '"text"' "$result_json"

# --- Count mode ---
echo ""
echo "Count mode:"

result_count=$("$SCRIPT_DIR/run.sh" --count "$TMPDIR")
assert_contains "count shows total" "total" "$result_count"
assert_contains "count shows TODO count" "TODO" "$result_count"
assert_contains "count shows FIXME count" "FIXME" "$result_count"

# --- Custom tags ---
echo ""
echo "Custom tags:"

result_hack=$("$SCRIPT_DIR/run.sh" --tags "HACK" "$TMPDIR")
assert_contains "finds HACK tag" "HACK" "$result_hack"
assert_not_contains "excludes TODO when custom tags" "TODO" "$result_hack"

# --- Edge cases ---
echo ""
echo "Edge cases:"

mkdir -p "$TMPDIR/empty"
result_empty=$("$SCRIPT_DIR/run.sh" "$TMPDIR/empty")
assert_contains "empty dir shows no items" "No items found" "$result_empty"

assert_exit_code "fails with no args" 2 "$SCRIPT_DIR/run.sh"
assert_exit_code "fails with nonexistent dir" 2 "$SCRIPT_DIR/run.sh" "$TMPDIR/nonexistent"

# --- Error cases ---
echo ""
echo "Error cases:"

assert_exit_code "help flag exits 0" 0 "$SCRIPT_DIR/run.sh" --help

echo ""
echo "================================"
echo "Results: $PASS passed, $FAIL failed, $TOTAL total"
[ "$FAIL" -eq 0 ] || exit 1
