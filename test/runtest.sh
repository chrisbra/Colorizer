#!/bin/sh
# Each case runs in a fresh Vim instance, including standalone regression tests.
set -eu

vim=${VIM:-vim}
if ! vim=$(command -v "$vim"); then
    printf 'Vim executable not found: %s\n' "${VIM:-vim}" >&2
    exit 1
fi
case "$vim" in
    /*) ;;
    */*) vim="$(cd "$(dirname "$vim")" && pwd)/$(basename "$vim")" ;;
esac
cd "$(dirname "$0")/.."

# Discover cases by name; keep the standalone regression in its own process.
if [ "$#" -eq 0 ]; then
    set -- color-function-boundaries $(sed -n 's/^function! s:Test_\([a-z0-9_]*\)() abort$/\1/p' test/suite.vim)
elif [ "$#" -eq 1 ] && [ "$1" = --known ]; then
    set -- $(sed -n 's/^function! s:Known_\([a-z0-9_]*\)() abort$/\1/p' test/suite.vim)
fi

logs=$(mktemp -d "${TMPDIR:-/tmp}/colorizer-test.XXXXXXXX")
trap 'rm -rf "$logs"' 0
trap 'exit 130' INT
trap 'exit 143' TERM

run_vim() {
    if command -v timeout >/dev/null 2>&1; then
        timeout -k 5s "${TEST_TIMEOUT:-30}" "$vim" "$@"
    else
        "$vim" "$@"
    fi
}

passed=0
failed=0
for name do
    case "$name" in
        color-function-boundaries) script=test/color-function-boundaries.vim ;;
        *) script=test/suite.vim ;;
    esac
    log="$logs/run.log"
    # Ex mode is non-interactive; -V1 retains diagnostics even for silent errors.
    # If a script returns without explicitly exiting, the final :cquit fails it.
    if TERM=xterm-256color LC_ALL=C COLORIZER_TEST="$name" \
        run_vim -Nu NONE -i NONE -n -es -V1 -S "$script" -c 'cquit' >"$log" 2>&1; then
        printf '  PASS %s\n' "$name"
        passed=$((passed + 1))
    else
        status=$?
        printf '  FAIL %s (Vim exit status: %s)\n' "$name" "$status"
        sed 's/^/    /' "$log"
        printf '\n'
        failed=$((failed + 1))
    fi
done
printf 'Colorizer: %s passed, %s failed (%s total)\n' "$passed" "$failed" "$((passed + failed))"
[ "$failed" -eq 0 ]
