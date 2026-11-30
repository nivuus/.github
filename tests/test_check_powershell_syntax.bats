#!/usr/bin/env bats
# Needs pwsh: preinstalled on the ubuntu-latest runner image that runs the
# socle self-test. A missing pwsh fails these tests rather than skipping them.

load helpers/repo

setup() {
    SCRIPT="${BATS_TEST_DIRNAME}/../scripts/check-powershell-syntax.sh"
    make_repo
}

@test "passes when every PowerShell file parses" {
    commit_file "a.ps1" 'Write-Output "fine"'
    commit_file "mod/b.psm1" 'function Get-B { 1 }'
    commit_file "mod/b.psd1" "@{ ModuleVersion = '1.0' }"
    run "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Parsed 3 PowerShell file(s)"* ]]
}

# The 2026-11-30 incident: a provisioning script whose last line was cut in
# the middle of a string literal.
@test "fails on a truncated string and names file, line and column" {
    commit_file "ok.ps1" 'Write-Output "fine"'
    commit_file "guest/31-explorer.ps1" $'Write-Output "fine"\nWrite-Output \'cut'
    run "$SCRIPT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"guest/31-explorer.ps1:2:14: "*"terminator"* ]]
    [[ "$output" == *"1 error(s) in 1 file(s)"* ]]
}

@test "reports every broken file, not only the first" {
    commit_file "one.ps1" 'if ($true) {'
    commit_file "two.ps1" 'function f( {'
    run "$SCRIPT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"one.ps1:"* ]]
    [[ "$output" == *"two.ps1:"* ]]
}

@test "reads only tracked files" {
    commit_file "ok.ps1" 'Write-Output "fine"'
    printf 'if ($true) {\n' > untracked.ps1
    run "$SCRIPT"
    [ "$status" -eq 0 ]
}

@test "handles paths with spaces" {
    commit_file "dir with space/x y.ps1" 'Write-Output "fine"'
    run "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Parsed 1 PowerShell file(s)"* ]]
}

@test "fails when git cannot list the files" {
    run "$SCRIPT" "$(mktemp -d)"
    [ "$status" -eq 2 ]
    [[ "$output" == *"git ls-files failed"* ]]
}

@test "passes, saying so, on a repository without PowerShell" {
    commit_file "a.sh" 'echo fine'
    run "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"No PowerShell files"* ]]
}

@test "fails, never skips, when pwsh is missing" {
    commit_file "a.ps1" 'Write-Output "fine"'
    # A PATH holding everything the script needs except pwsh.
    local bin="${REPO}/.bin"
    mkdir "$bin"
    local tool
    for tool in git dirname mktemp rm; do
        ln -s "$(command -v "$tool")" "${bin}/${tool}"
    done
    run env PATH="$bin" /bin/bash "$SCRIPT"
    [ "$status" -eq 2 ]
    [[ "$output" == *"pwsh not found"* ]]
}
