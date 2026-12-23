---
name: "test-driven-development"
description: "Choose proportional verification and apply RED-GREEN-REFACTOR when persistent tests provide worthwhile regression protection. Use for TDD, regression tests, cosmetic tests, disproportionate test harnesses, and deciding between automated tests and focused manual checks."
version: 2
created: "2026-11-10"
updated: "2026-11-10"
---
# Test-Driven Development (TDD)

## When to Use

Use TDD when a persistent automated test provides worthwhile regression protection, particularly for shared APIs, substantial logic, rare failures, data loss, security boundaries, and behavior that is hard to reproduce.
For dependency upgrades that fix observable compatibility bugs, test the affected public boundary rather than checking version strings. See `references/dependency-compatibility-tdd.md`.

Explicit user instructions and repository requirements take precedence. Do not require permission merely to choose focused manual verification for a small, reversible personal script.

## Choose Proportional Verification

Choose the smallest check that provides useful evidence. Reuse an existing test or integration check before creating a new harness. A focused manual reproduction, assert-based check, or real execution can be sufficient for a small, reversible change.

- **Cosmetic tests** check incidental source text, formatting, or internal structure without proving required behavior. Test syntax or formatting when it is itself a required contract.
- **Meaningful tests** check observable behavior or reproduce a plausible failure. Ask what concrete broken behavior would make the test fail.
- **Disproportionate tests** check meaningful behavior but need scaffolding and maintenance that exceed their regression value. A test reproducing a real bug can still be disproportionate for a small personal tool.

Daily use supplies evidence about paths actually exercised. It does not establish that fresh setup, stale state, rare failures, or recovery works. Check relevant paths directly, and retain automated coverage when their risk or reproduction cost warrants it.

## Procedure

1. Identify the observable success criterion and relevant failure cases. Decide whether to retain an automated test based on regression value, risk, and maintenance cost.
2. **RED:** reproduce the failure before changing behavior. When using TDD, write a focused automated test and verify it fails for the expected reason. If focused manual verification is appropriate, reproduce the problem directly instead.
3. **GREEN:** make the smallest complete change and repeat the same check. Preserve validation, error handling, and relevant edge cases.
4. Run the relevant existing checks. Broaden testing when changes, failures, or unresolved concerns justify it.
5. **REFACTOR:** simplify only where necessary for the requested change, keeping the chosen checks passing.
6. Report what was checked and any material paths that were not exercised. A manual check does not need to become a permanent harness.

For new behavior, define the expected result before implementation. If code already exists, add or run meaningful checks; do not delete working code merely to recreate a test-first chronology.

## Pitfalls

- Passing tests do not prove they detect the intended failure. Demonstrate failure against broken behavior when practical; a syntax error or broken fixture is not a useful RED result.
- Test behavior through real public boundaries. Use stubs only where real external side effects would be costly, destructive, or impractical.
- Match relevant runtime conditions: caller aliases, environment, persisted state, and integration boundaries can differ from a clean test scope.
- Do not introduce dependencies, abstractions, or a separate framework solely to satisfy a blanket testing rule.
- Do not discard required regression coverage merely because the code runs frequently or a manual check is faster.
- Avoid coverage quotas and one-test-per-function rules. Keep each retained test tied to a meaningful failure or required contract.

## Verification

- The chosen checks demonstrate the requested behavior and relevant failure handling.
- A reproduced bug no longer occurs under the same conditions.
- Relevant existing tests and required repository checks pass.
- Retained tests provide useful regression protection at a reasonable maintenance cost.
- The report distinguishes observed results from assumptions and untested paths.