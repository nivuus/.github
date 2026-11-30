#!/usr/bin/env bash
# Parse every PowerShell file tracked by the repository with the real
# PowerShell parser, and fail on the first syntax error it reports.
#
# Why the whole tree and not the changed files: a script broken on main stays
# broken until someone touches it, and nothing that only reads a diff would
# ever say so. On 2026-11-30 a guest provisioning script of nivuus/installer
# had been truncated mid-string for weeks; it parsed nowhere, and the first
# thing to notice was the real provisioning run. Parsing is cheap - a few
# hundred files in a second or two - so there is no reason to read less.
#
# Usage: check-powershell-syntax.sh [repository-root]   (default: .)
# Exits 0 when every file parses (or when the repository has none), 1 when
# any file does not, 2 when pwsh is missing. Each error is printed as
# path:line:column: message.
set -uo pipefail

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="${1:-.}"

main() {
    cd "$ROOT" || return 2

    # Through a file, not a process substitution: a failing git must fail the
    # check, not read as "no PowerShell files here".
    local list
    list="$(mktemp)" || return 2
    trap 'rm -f "$list"' RETURN
    if ! git ls-files -z -- '*.ps1' '*.psm1' '*.psd1' > "$list"; then
        echo "git ls-files failed: cannot list the PowerShell files." >&2
        return 2
    fi
    local -a files
    mapfile -d '' -t files < "$list"
    if [ "${#files[@]}" -eq 0 ]; then
        echo "No PowerShell files tracked, nothing to parse."
        return 0
    fi

    # A missing interpreter is a failure, never a skip: a green tick from a
    # check that could not run is the one outcome this gate exists to prevent.
    if ! command -v pwsh > /dev/null; then
        echo "pwsh not found: cannot parse ${#files[@]} PowerShell file(s)." >&2
        return 2
    fi

    printf '%s\0' "${files[@]}" \
        | pwsh -NoProfile -NonInteractive -File "${SELF_DIR}/lib/parse-powershell.ps1"
}

main
