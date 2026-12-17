<?php
namespace Tests\Unit\Ci;

use PHPUnit\Framework\TestCase;

/**
 * The contract that lets `check: Bezugsweg von aussen` have two answers (000-000-0119).
 *
 * ## Why the check needed two answers
 * The job measures two things at once, and they have different owners:
 *
 *  - Does the **skeleton** still fit the package? A property of the change under review.
 *  - Is the **published package** resolvable at all? A statement about the last release that
 *    no pull request can alter.
 *
 * While both collapsed into one red tick, an unusable release blocked every pull request —
 * including the one that would fix it. On 2026-12-09 this repository was mergeable for no
 * pull request at all (runs 48252819853 and 48261209834, ADR 0002).
 *
 * ## What carries the distinction, and why it is not a heuristic
 * Composer publishes its exit codes as named constants in `Composer\Installer`:
 *
 *     ERROR_NONE                            = 0
 *     ERROR_GENERIC_FAILURE                 = 1
 *     ERROR_DEPENDENCY_RESOLUTION_FAILED    = 2
 *     ERROR_NO_LOCK_FILE_FOR_PARTIAL_UPDATE = 3
 *     ERROR_LOCK_FILE_INVALID               = 4
 *
 * Measured against the real package repository: a satisfiable constraint gives 0, an
 * unsatisfiable one gives 2, and an unreachable github.com gives 1. So the network case is
 * *not* the resolution case, and only code 2 opens the non-blocking exit.
 *
 * ## Why these assertions and not a behavioural test
 * The behaviour was measured against live Composer; reproducing that here would need the
 * network. What this test protects is the part that could silently rot: that the mapping
 * stays the one that was measured, and — more importantly — that **the probe's two inputs
 * cannot be edited into a free pass**. The non-blocking exit is a function of
 * `PAKET_REPO_URL` and `CONSTRAINT` alone. Someone who lowers the constraint to something
 * unsatisfiable would get a green required check; pinning both defaults here makes that turn
 * the test suite red instead, and the suite is a required check too.
 */
class BezugswegExitCodesTest extends TestCase
{
    /** The one exit code that may skip the block, as a named thing rather than a magic number. */
    private const COMPOSER_DEPENDENCY_RESOLUTION_FAILED = 2;

    /** What the script answers with when the published package is the problem. EX_TEMPFAIL. */
    private const SCRIPT_RELEASE_UNRESOLVABLE = 75;

    public function testProbeTreatsOnlyResolutionFailureAsNonBlocking(): void
    {
        $script = $this->script();

        $this->assertStringContainsString(
            'if [ "$PROBE_CODE" -eq ' . self::COMPOSER_DEPENDENCY_RESOLUTION_FAILED . ' ]; then',
            $script,
            'The probe must single out Composer\'s resolution-failure code. Any widening here '
            .'turns other failures — the network among them — into a free pass.'
        );

        $this->assertStringContainsString(
            'exit ' . self::SCRIPT_RELEASE_UNRESOLVABLE,
            $script,
            'That branch must leave with the agreed code; the job maps exactly it.'
        );
    }

    public function testEveryOtherFailureStaysBlocking(): void
    {
        $script = $this->script();

        $this->assertStringContainsString(
            'if [ "$PROBE_CODE" -ne 0 ]; then',
            $script,
            'After the resolution branch, anything non-zero must still end the run.'
        );
        $this->assertStringContainsString(
            'exit "$PROBE_CODE"',
            $script,
            'And it must end it with the code it got, not with a fixed one — otherwise an '
            .'unknown failure becomes indistinguishable from the handled case.'
        );
    }

    public function testProbeInputsArePinned(): void
    {
        $script = $this->script();

        $this->assertStringContainsString(
            'PAKET_REPO_URL="${PAKET_REPO_URL:-https://github.com/area-net-gmbh/contentfly-framework-dist.git}"',
            $script,
            'The probe asks about this repository. Changing the default would make the '
            .'non-blocking exit say something about a different package.'
        );
        $this->assertStringContainsString(
            'CONSTRAINT="${BEZUGSWEG_CONSTRAINT:-^2.0}"',
            $script,
            'And about this constraint. An unsatisfiable default would hand out a green '
            .'required check for free — this assertion is the lock on that door.'
        );
    }

    public function testProbeUsesNoSkeletonFile(): void
    {
        $probe = $this->probeSection();

        foreach (['.htaccess', 'bin', 'custom', 'data', 'index.php', 'plugins'] as $entry) {
            $this->assertStringNotContainsString(
                '"$WURZEL/' . $entry,
                $probe,
                'The probe must stay independent of the checkout. The moment it reads a '
                .'skeleton path, its answer depends on the change under review and can no '
                .'longer excuse one.'
            );
        }

        $this->assertStringContainsString(
            '"no-api": true',
            $probe,
            'And it goes the same way the documented one does (000-000-0107), or it would '
            .'measure a path nobody else takes.'
        );
    }

    public function testWorkflowMapsTheCodeAndNeverSuppresses(): void
    {
        $workflow = (string) file_get_contents(dirname(__DIR__, 3) . '/.github/workflows/pipeline.yml');

        foreach (array('bezugsweg', 'bezugsweg-melden') as $name) {
            $this->assertStringNotContainsString(
                'continue-on-error',
                $this->withoutComments($this->job($name)),
                'continue-on-error on the ' . $name . ' job would hide a failure that has to be '
                .'seen — on the gate a real defect, on the reporter the fact that reporting '
                .'itself broke. The finding from 000-000-0112: a gate whose red result reaches '
                .'nobody is a logbook. Scoped to these two jobs on purpose: the test job uses it '
                .'deliberately so the deprecation gate still runs after a red suite '
                .'(006-005-0003), and that use must stay possible.'
            );
        }

        $this->assertStringContainsString(
            'if [ "$CODE" -eq ' . self::SCRIPT_RELEASE_UNRESOLVABLE . ' ]; then',
            $workflow,
            'The job must map exactly the code the script promises.'
        );

        $this->assertStringContainsString(
            "(needs.bezugsweg.outputs.code == '0' || needs.bezugsweg.outputs.code == '75')",
            $workflow,
            'The report runs only when the probe actually made a statement. On any other code '
            .'nobody knows whether the package resolves — and an open incident must not be '
            .'called off on no evidence.'
        );

        $this->assertStringContainsString(
            'code: ${{ steps.bezugsweg.outputs.code }}',
            $this->job('bezugsweg'),
            'And it can only read the code because the gate publishes it as a job output.'
        );
    }

    /**
     * The reporter must live outside the gate's container — measured, not assumed.
     *
     * In run 50088714733 the reporting step sat inside the gate job and died because gh was not
     * on PATH: its `container: php:8.3-cli` has no gh, while the bare ubuntu-latest runner does.
     * Installing gh into the container is the obvious fix and the wrong one — the gate has to
     * prove the package can be fetched WITHOUT credentials (000-000-0087), so no token belongs
     * in its environment, not even on a single step.
     */
    public function testReportingRunsWhereGhExists(): void
    {
        $gate = $this->job('bezugsweg');

        $this->assertStringNotContainsString(
            'zeitplan-melden.sh',
            $this->withoutComments($gate),
            'The gate job must not report. It runs in a PHP container without gh, and giving it '
            .'a token would cost the very statement the gate exists to make.'
        );
        $this->assertStringNotContainsString(
            'GH_TOKEN',
            $this->withoutComments($gate),
            'For the same reason no token may enter the gate job, on any step.'
        );

        $reporter = $this->withoutComments($this->job('bezugsweg-melden'));

        $this->assertStringNotContainsString(
            'container:',
            $reporter,
            'And the reporter must stay on the bare runner, which is where gh exists.'
        );
        $this->assertStringContainsString(
            'zeitplan-melden.sh',
            $reporter,
            'It reuses the reporting path from 000-000-0112 rather than copying its state machine.'
        );
    }

    public function testConstraintMatchesTheDocumentedOne(): void
    {
        $runbook = (string) file_get_contents(dirname(__DIR__, 3) . '/an_project/docs/runbook.md');

        $this->assertStringContainsString(
            '"areanet/contentfly": "^2.0"',
            $runbook,
            'The probe measures the constraint the runbook hands to a new project. If the two '
            .'drift apart, the gate excuses a release that a real project still cannot use.'
        );
    }

    /** One job only — from its key to the next job key at the same indent. */
    private function job(string $name): string
    {
        $workflow = (string) file_get_contents(dirname(__DIR__, 3) . '/.github/workflows/pipeline.yml');
        $start    = strpos($workflow, "\n  " . $name . ':');

        self::assertIsInt($start, 'The ' . $name . ' job is gone — this test is about it.');

        $rest = substr($workflow, $start + 1);
        $end  = preg_match('/\n  [a-z][a-z0-9-]*:\n/', $rest, $m, PREG_OFFSET_CAPTURE)
            ? $m[0][1]
            : strlen($rest);

        return substr($rest, 0, $end);
    }

    /** Comments state the rules; they must not be mistaken for the rules being broken. */
    private function withoutComments(string $yaml): string
    {
        $kept = array();
        foreach (preg_split('/\r\n|\n/', $yaml) ?: array() as $line) {
            if (!preg_match('/^\s*#/', $line)) {
                $kept[] = $line;
            }
        }

        return implode("\n", $kept);
    }

    private function script(): string
    {
        return (string) file_get_contents(dirname(__DIR__, 3) . '/tools/ci/bezugsweg-pruefen.sh');
    }

    /** Step 0 only — from its heading to the heading of step 1. */
    private function probeSection(): string
    {
        $script = $this->script();
        $start  = strpos($script, '# ── 0.');
        $end    = strpos($script, '# ── 1.');

        self::assertIsInt($start, 'Step 0 is gone — the probe is what this test is about.');
        self::assertIsInt($end, 'Step 1 is gone; the section boundary cannot be found.');

        return substr($script, $start, $end - $start);
    }
}
