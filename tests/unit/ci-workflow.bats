#!/usr/bin/env bats

setup() {
    load "${BATS_LIB_PATH}/bats-support/load.bash"
    load "${BATS_LIB_PATH}/bats-assert/load.bash"

    CI_WORKFLOW="$BATS_TEST_DIRNAME/../../.github/workflows/ci.yml"
    FLAKE_LOCK="$BATS_TEST_DIRNAME/../../flake.lock"
}

@test "ci.yml pins the guardrails reusable workflow to a full commit SHA" {
    run grep -cE '^    uses: "pr0d1r2/set-and-setting/\.github/workflows/guardrails\.yml@[0-9a-f]{40}"$' "$CI_WORKFLOW"
    assert_success
    assert_output "1"
}

@test "ci.yml pins guardrails to the current standard commit" {
    standard_commit=$(awk '
        /"repo": "set-and-setting"/ { in_node = 1 }
        in_node && /"rev":/ {
            value = $0
            sub(/^.*"rev": "*/, "", value)
            sub(/".*$/, "", value)
            print value
            exit
        }
    ' "$FLAKE_LOCK")
    run grep -F "    uses: \"pr0d1r2/set-and-setting/.github/workflows/guardrails.yml@$standard_commit\"" "$CI_WORKFLOW"
    assert_success
    assert_output "    uses: \"pr0d1r2/set-and-setting/.github/workflows/guardrails.yml@$standard_commit\""
}

@test "ci.yml does not use the mutable standard-current guardrails ref" {
    run awk '
        {
            line = $0
            sub(/[[:space:]]+#.*$/, "", line)
            while (match(line, /(^|[{,])[[:space:]]*["\047]?uses["\047]?[[:space:]]*:[[:space:]]*["\047]?[^,}[:space:]]+["\047]?/)) {
                value = substr(line, RSTART, RLENGTH)
                sub(/^.*:[[:space:]]*/, "", value)
                gsub(/["\047]/, "", value)
                if (value == "pr0d1r2/set-and-setting/.github/workflows/guardrails.yml@standard-current") found++
                line = substr(line, RSTART + RLENGTH)
            }
        }
        END { print found + 0 }
    ' "$CI_WORKFLOW"
    assert_success
    assert_output "0"
}

uses_refs_are_shas() {
    awk '
        /^[[:space:]]*(-[[:space:]]*)?["\047]?uses["\047]?:[[:space:]]*/ {
            value = $0
            sub(/^[[:space:]]*(-[[:space:]]*)?["\047]?uses["\047]?:[[:space:]]*/, "", value)
            sub(/[[:space:]]+#.*$/, "", value)
            sub(/^"/, "", value)
            sub(/"$/, "", value)
            sub(/^\047/, "", value)
            sub(/\047$/, "", value)
            if (value ~ /^\.\//) next
            reference = value
            sub(/^.*@/, "", reference)
            # POSIX awk implementations may not enable interval expressions
            # by default, so check the character class and length separately.
            if (reference !~ /^[[:xdigit:]]+$/ || length(reference) != 40) {
                print FILENAME ":" FNR ": " value
                found = 1
            }
        }
        END { if (found) exit 1 }
    ' "$1"
}

@test "every uses reference in ci.yml is a full 40-character commit SHA" {
    run uses_refs_are_shas "$CI_WORKFLOW"
    assert_success
    assert_output ""
}

@test "quoted uses keys with mutable references are flagged" {
    mutable="$BATS_TEST_TMPDIR/mutable.yml"
    pinned="$BATS_TEST_TMPDIR/pinned.yml"
    printf '  - "uses": actions/checkout@v4\n' >"$mutable"
    printf "  - 'uses': actions/checkout@f0a9b43feb4700f2dd91419d87aa26625aafe4a3\n" >"$pinned"
    run uses_refs_are_shas "$mutable"
    assert_failure
    assert_output --partial "actions/checkout@v4"
    run uses_refs_are_shas "$pinned"
    assert_success
    assert_output ""
}
