#!/usr/bin/env bats

setup() {
    load "${BATS_LIB_PATH}/bats-support/load.bash"
    load "${BATS_LIB_PATH}/bats-assert/load.bash"

    CI_WORKFLOW="$BATS_TEST_DIRNAME/../../.github/workflows/ci.yml"
}

@test "ci.yml pins the guardrails reusable workflow to a full commit SHA" {
    run grep -cE '^    uses: pr0d1r2/set-and-setting/\.github/workflows/guardrails\.yml@[0-9a-f]{40}$' "$CI_WORKFLOW"
    assert_success
    assert_output "1"
}

@test "every uses reference in ci.yml is a full 40-character commit SHA" {
    run awk '
        /^[[:space:]]*(-[[:space:]]*)?uses:[[:space:]]*/ {
            value = $0
            sub(/^[[:space:]]*(-[[:space:]]*)?uses:[[:space:]]*/, "", value)
            sub(/[[:space:]]+#.*$/, "", value)
            sub(/^"/, "", value)
            sub(/"$/, "", value)
            sub(/^\047/, "", value)
            sub(/\047$/, "", value)
            if (value ~ /^\.\//) next
            reference = value
            sub(/^.*@/, "", reference)
            if (reference !~ /^[[:xdigit:]]{40}$/) {
                print FILENAME ":" FNR ": " value
                found = 1
            }
        }
        END { if (found) exit 1 }
    ' "$CI_WORKFLOW"
    assert_success
    assert_output ""
}
