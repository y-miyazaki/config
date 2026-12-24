#!/usr/bin/env bats
# shellcheck disable=SC2016 # stub scripts must keep $ unexpanded

# Tests for .github/workflows/ci-python-mutation.yaml
#
# Use cases:
# - invalid mutation_mode or mutation_threshold is refused
# - zero mutants, a failing baseline, and an unevaluated mutant fail the job
# - efficacy below the threshold warns in warn mode and fails in fail mode
# - efficacy equal to the threshold, or threshold 0, passes

setup() {
    ROOT="$(git -C "${BATS_TEST_DIRNAME}" rev-parse --show-toplevel)"
    SCRIPT="${BATS_TEST_TMPDIR}/step.sh"
    awk '
        /- name: Exec cosmic-ray$/ { step = 1; next }
        step && /run: \|$/ { body = 1; next }
        body && /^      - name:/ { exit }
        body { sub(/^          /, ""); print }
    ' "${ROOT}/.github/workflows/ci-python-mutation.yaml" > "${SCRIPT}"

    mkdir -p "${BATS_TEST_TMPDIR}/bin" "${BATS_TEST_TMPDIR}/work"
    printf '#!/bin/sh\n[ "$1" = baseline ] && exit "${STUB_BASELINE_RC:-0}"\nexit 0\n' > "${BATS_TEST_TMPDIR}/bin/cosmic-ray"
    printf '#!/bin/sh\necho "${STUB_OUTCOME:-}"\necho "total jobs: ${STUB_JOBS:-10}"\n' > "${BATS_TEST_TMPDIR}/bin/cr-report"
    printf '#!/bin/sh\necho "${STUB_SURVIVAL:-30.00}"\n' > "${BATS_TEST_TMPDIR}/bin/cr-rate"
    chmod +x "${BATS_TEST_TMPDIR}/bin/"*
    export PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
    export COMPONENT=base CONFIG_PATH=cosmic-ray.toml MUTATION_MODE=fail MUTATION_THRESHOLD=70
    cd "${BATS_TEST_TMPDIR}/work" || return 1
}

@test "a failing baseline fails" {
    STUB_BASELINE_RC=1 run bash "${SCRIPT}"
    [ "${status}" -eq 1 ]
}

@test "a mutant that could not be evaluated fails" {
    STUB_OUTCOME="worker outcome: WorkerOutcome.EXCEPTION, test outcome: TestOutcome.INCOMPETENT" run bash "${SCRIPT}"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"could not evaluate"* ]]
}

@test "a threshold above 100 is refused" {
    MUTATION_THRESHOLD=101 run bash "${SCRIPT}"
    [ "${status}" -eq 2 ]
}

@test "an unknown mutation_mode is refused" {
    MUTATION_MODE=ignore run bash "${SCRIPT}"
    [ "${status}" -eq 2 ]
}

@test "efficacy below the threshold fails in fail mode" {
    STUB_SURVIVAL=30.01 run bash "${SCRIPT}"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"::error::Test efficacy is below 70%"* ]]
}

@test "efficacy below the threshold warns in warn mode" {
    MUTATION_MODE=warn STUB_SURVIVAL=30.01 run bash "${SCRIPT}"
    [ "${status}" -eq 0 ]
    [[ ${output} == *"::warning::Test efficacy is below 70%"* ]]
}

@test "efficacy equal to the threshold passes" {
    run bash "${SCRIPT}"
    [ "${status}" -eq 0 ]
    [[ ${output} != *"::error::"* ]]
}

@test "threshold 0 only reports" {
    MUTATION_THRESHOLD=0 STUB_SURVIVAL=100.00 run bash "${SCRIPT}"
    [ "${status}" -eq 0 ]
}

@test "zero mutants fails the job" {
    STUB_JOBS=0 run bash "${SCRIPT}"
    [ "${status}" -eq 1 ]
    [[ ${output} == *"generated no mutants"* ]]
}
