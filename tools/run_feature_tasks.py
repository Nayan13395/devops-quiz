"""Run the requested app improvements serially, with verified live progress.

python tools\\run_feature_tasks.py --prepare
python tools\\run_feature_tasks.py --run
python tools\\run_feature_tasks.py --status
python tools\\run_feature_tasks.py --serve

The run action auto-approves tools for its local Copilot steps. Git publishing
and destructive Git commands remain denied. No global permission settings change.
"""

import argparse
from http.server import ThreadingHTTPServer
import json
from pathlib import Path
import shutil
import sys

import run_pending_tasks as serial

BATCH = "requested-app-improvements-2026-12-11"
VIDEO_BLOCKER = "Waiting for the user's reference video; do not invent the requested behavior."


def task(identifier, name, instructions, checks, blocked=False):
    return {
        "id": identifier,
        "name": name,
        "status": "blocked" if blocked else "pending",
        "detail": VIDEO_BLOCKER if blocked else "Queued; one task at a time.",
        "instructions": instructions,
        "checks": [{"name": check, "done": False} for check in checks],
    }


def requested_tasks(references=None):
    references = references or {}
    tasks = [
        task("arrow-500-levels", "Arrow Puzzle: 500 unique levels",
             "Add 300 genuinely distinct, solvable levels to the existing 200, total 500. "
             "Preserve levels 1-200 and saved progress, rewards, selection and hints. "
             "Check generator scaling so later boards remain playable on mobile.",
             ["Verify exactly 500 unique solvable layouts",
              "Verify existing level identities and saved progress remain compatible"]),
        task("answer-vibration", "Settings: vibration control and correct-answer haptics",
             "Add a persisted vibration setting using the existing settings/localization patterns. "
             "Trigger haptics once for a correct quiz answer only when enabled. "
             "Disabling must suppress the feedback, and unsupported platforms must remain usable.",
             ["Verify vibration setting persistence and disabled behavior",
              "Verify correct-answer feedback fires once and wrong answers do not trigger it"]),
        task("answer-video-animation", "Correct-answer button animation from reference video",
             "Use the supplied button.mp4 reference: at about 1.6-2.8 seconds and 12.0-12.8 "
             "seconds, the selected option transitions to an outlined/light success state, "
             "a small burst of green rectangular confetti flies outward, and a green circled "
             "checkmark appears beside the answer. Other options fade, then the quiz advances. "
             "Implement this feedback using original Flutter visuals and existing theme/fonts, "
             "not copied footage. Preserve scoring, one-answer locking and existing navigation "
             "timing unless a small change is required for visible feedback. Respect reduced "
             "motion, dispose animation resources and support narrow/RTL layouts.",
             ["Match the supplied reference animation",
              "Verify answer locking, scoring, reduced motion and animation disposal"], blocked=True),
        task("plinko-video-game", "New Plenko/Plinko game from reference video",
             "The supplied L7GhMaEZgcXd3FRH.mp4 shows a Plinko board: the player chooses a "
             "horizontal release position at the top, drops a chip, watches it bounce through "
             "staggered pegs and lands in a labeled scoring slot. The center slot is the "
             "highest reward and some side slots score zero; the final total accumulates. "
             "Board close-ups appear around 185 and 333 seconds. Implement a polished original "
             "mobile game matching those mechanics, integrated into the existing Games hub, "
             "localization, point/reward, sound and vibration settings. Use in-app points, "
             "not money, wagering, purchases, broadcast footage, show logos or copied artwork. "
             "Use bounded collision-aware simulation that always settles, prevents overlapping "
             "drops/double rewards, handles pause/disposal, and fits narrow screens.",
             ["Match the supplied game reference",
              "Verify chip collision, settling, scoring and duplicate-reward protection",
              "Verify Games navigation, mobile layout and lifecycle"], blocked=True),
        task("jigsaw-no-timer", "Jigsaw: remove the timer",
             "Remove the Jigsaw game timer, its display, ticking resources and timer-specific "
             "controls/behavior. Preserve completion, saving, rewards, drag/snap, arrangement, "
             "picture preview and pre-existing uncommitted auto-control improvements. "
             "Do not affect timers in other games.",
             ["Verify Jigsaw gameplay and completion without a timer",
              "Verify no Jigsaw timer UI or ticking resources remain"]),
        task("remove-test-sound", "Settings: remove Test Sound button",
             "Remove the test sound button and directly unused handlers. Preserve normal "
             "sound controls and gameplay audio. Do not remove shared localization keys unnecessarily.",
             ["Verify Test Sound is absent and normal sound controls still work"]),
        task("devops-category-routing", "Fix Scripting questions appearing in DevOps",
             "Trace category selection through bank loading, mixed pools, fallbacks and "
             "localization. The DevOps quiz displayed 'In Perl, Which function returns the "
             "type of a reference?' Keep Perl/Scripting questions in Scripting, not core DevOps. "
             "Fix routing/filtering at its source, retaining valid DevOps content and all "
             "translated question/answer alignment. Do not simply delete the reported question.",
             ["Verify DevOps excludes Perl-only Scripting questions",
              "Verify Scripting retains its questions and language/category routing is correct"]),
        task("configurable-quiz-timer", "Quiz: adjustable or disabled question timer",
             "Allow users to adjust or disable the current 25-second quiz timer with a clear "
             "persisted setting. Keep 25 seconds as the backward-compatible default. "
             "Use an appropriate bounded duration selector consistent with current settings. "
             "Off must prevent countdown, expiry and timeout transitions. Handle pause, resume, "
             "next question, restore and disposal correctly; do not change unrelated game timers.",
             ["Verify default, changed and disabled timer behavior",
              "Verify persistence, question transitions and timer lifecycle"]),
        task("mobile-category-layout", "Mobile: compact category navigation and long text",
             "Improve mobile category navigation to reduce excessive scrolling using existing "
             "navigation patterns. Adapt typography for long questions and answer options "
             "without clipping, inaccessible tap targets, unlimited shrinking or defeating "
             "system text scaling. Preserve localized/RTL layouts, app fonts and selection.",
             ["Verify mobile category navigation and selection",
              "Verify long questions/options on narrow screens and enlarged text without overflow"]),
        task("report-question-email", "Report this question with background email",
             "Add a Report this question flow carrying question identity/text, selected category "
             "and current language metadata automatically, without asking users to enter or "
             "displaying the language field. Send reports server-side to the recipient specified "
             "by the user in this task: devopsquizs@gmail.com. Reuse existing backend and "
             "mail infrastructure if present. Never embed email credentials/API keys in the app, "
             "open a mail composer as a fake background send, claim delivery on failure, or log "
             "secrets. Include validation, abuse/rate-limit controls, pending/success/error feedback "
             "and tests. Do not read credentials or change deployed services. If mail delivery "
             "needs backend secrets, an extension or deployment, implement and test the safe local "
             "flow and document the exact setup blocker; report blocked, not delivered.",
             ["Verify report payload includes correct question, category and language",
              "Verify background delivery integration, validation and visible failure handling",
              "Verify email delivery is configured without client-side credentials"]),
        task("signed-in-login-bonus", "Login bonus: signed-in users only",
             "Remove login/daily login bonuses for guests, not unrelated gameplay rewards. "
             "Gate both award logic and UI with genuine signed-in state. Prevent a guest "
             "from bypassing the gate through a service/direct call and preserve existing "
             "signed-in daily limits and guest-to-account migration.",
             ["Verify guests cannot see or claim login bonuses",
              "Verify signed-in users retain the bonus and duplicate-claim protection"]),
        task("github-sign-in", "Add GitHub login alongside Google",
             "Add GitHub sign-in alongside Google using existing Firebase/Auth abstractions "
             "and all supported platform flows. Preserve account linking, sign-out, guest "
             "migration, cancellation and error handling. Do not fake successful authentication, "
             "embed OAuth secrets, read credentials, or change live provider configuration. "
             "Test local behavior and document required Firebase/GitHub callback/provider setup. "
             "If provider credentials or console setup are unavailable, record that concrete "
             "external blocker instead of claiming real sign-in was verified.",
             ["Verify GitHub and Google entry points, cancellation and errors",
              "Verify identity migration/linking and sign-out behavior",
              "Verify GitHub provider configuration and genuine sign-in"]),
        task("feature-batch-regression", "Verify the integrated feature batch",
             "Run applicable combined regressions for this batch after preceding steps, plus "
             "Flutter analysis, existing Python runner/tracker tests and backend tests if changed. "
             "Fix tightly coupled regressions only. Record missing-video, real-device haptic, "
             "mail delivery and OAuth checks honestly; do not certify them from mocks. "
             "Do not restore old tracker entries or commit/push.",
             ["Run integrated feature regressions",
              "Run relevant analysis, formatting and automation checks"]),
    ]
    for entry in tasks:
        if entry["id"] in references:
            entry.update(status="pending", detail="Video supplied and reviewed; queued.",
                         reference_video=str(references[entry["id"]]))
    return tasks


def prepare(references=None):
    references = references or {}
    for path in references.values():
        if not Path(path).is_file():
            raise ValueError(f"Reference video does not exist: {path}")
    previous_queue = serial.read(serial.QUEUE) if serial.QUEUE.exists() else {}
    if previous_queue.get("batch") == BATCH:
        raise ValueError("This batch is already prepared; use --run to resume, not --prepare")
    references = stage_references(references)
    previous_state = serial.read(serial.TRACKER) if serial.TRACKER.exists() else {}
    history = serial.read(serial.HISTORY) if serial.HISTORY.exists() else {"archives": []}
    history["archives"].append({
        "archived_at": serial.now(),
        "reason": "User requested a fresh feature tracker and removal of old live entries",
        "previous_tracker": previous_state,
        "previous_queue": previous_queue,
        "tasks": previous_state.get("tasks", []),
    })
    serial.write(serial.HISTORY, history)
    tasks = requested_tasks(references)
    queue = {
        "batch": BATCH, "created_at": serial.now(), "updated_at": serial.now(),
        "order": [entry["id"] for entry in tasks],
        "completed": [], "blocked": [entry["id"] for entry in tasks if entry["status"] == "blocked"],
        "status": "ready", "active_task": None, "runner_pid": None,
        "parallel_tasks": 1, "auto_approval": True, "mode": "sequential",
    }
    serial.write(serial.TRACKER, {
        "task": "Requested app improvements",
        "batch": BATCH, "updated_at": serial.now(), "status": "in_progress",
        "phase": f"Prepared sequential queue; {len(queue['blocked'])} reference-video tasks blocked.",
        "scope": "Only this feature batch. Old live entries are archived, not discarded.",
        "notes": [
            "One Copilot task at a time; completion requires independently rerun validation.",
            "Video tasks run only when their reference paths were supplied during preparation.",
            "Physical haptics, deployed email delivery and real OAuth need external verification.",
            "Completed entries move to history; blocked entries remain visible.",
        ],
        "queue_script": "tools\\run_feature_tasks.py",
        "queue_state": "tools\\pending_task_queue.json",
        "completed_history": "tools\\completed_task_history.json",
        "tasks": tasks,
    })
    serial.write(serial.QUEUE, queue)
    return queue


def stage_references(references):
    staged = {}
    directory = serial.ROOT / "translator" / "cache" / "feature_references"
    for identifier, source in references.items():
        source = Path(source)
        if not source.is_file():
            raise ValueError(f"Reference video does not exist: {source}")
        directory.mkdir(parents=True, exist_ok=True)
        destination = directory / f"{identifier}{source.suffix}"
        if source.resolve() != destination.resolve():
            shutil.copy2(source, destination)
        staged[identifier] = destination
    return staged


def configure_worker():
    original = serial.prompt_for

    def prompt_for(entry, result_path):
        return original(entry, result_path) + (
            "\nAdditional batch constraints: Do not edit tools/run_feature_tasks.py, "
            "tools/progress_server.py or the Python runner/tracker tests. "
            "Do not launch any other Copilot processes. The instructions field in the task "
            "is part of its acceptance requirements. Keep unrelated uncommitted edits intact. "
            "Use Windows paths. Write a receipt even when external configuration blocks completion. "
            "Do not send real reports/emails, sign in with real accounts, deploy, or change "
            "external services during automated verification. Never install packages unless "
            "a changed manifest or a missing-dependency validation failure requires it."
        )

    serial.prompt_for = prompt_for


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument("--prepare", action="store_true")
    action.add_argument("--run", action="store_true")
    action.add_argument("--status", action="store_true")
    action.add_argument("--serve", action="store_true")
    parser.add_argument("--button-video", type=Path)
    parser.add_argument("--plinko-video", type=Path)
    parser.add_argument("--port", type=int, default=8080)
    parser.add_argument("--task-timeout", type=int, default=21600)
    args = parser.parse_args(argv)
    if args.task_timeout < 1:
        parser.error("Task timeout must be positive")
    if args.serve:
        from progress_server import Handler
        with ThreadingHTTPServer(("127.0.0.1", args.port), Handler) as server:
            print(f"Live tracker: http://127.0.0.1:{server.server_port}", flush=True)
            server.serve_forever()
        return 0
    if args.status:
        print(json.dumps(serial.read(serial.QUEUE), indent=2))
        return 0
    with serial.queue_lock():
        if args.prepare:
            references = {}
            for identifier, path in (("answer-video-animation", args.button_video),
                                     ("plinko-video-game", args.plinko_video)):
                if path is not None:
                    references[identifier] = path.resolve()
            queue = prepare(references)
            print(f"Prepared {len(queue['order'])} tasks; "
                  f"{len(queue['blocked'])} await videos; concurrency=1.")
            return 0
        queue = serial.read(serial.QUEUE)
        if queue.get("batch") != BATCH:
            parser.error("Run --prepare first")
        executable = shutil.which("copilot")
        if executable is None:
            parser.error("GitHub Copilot CLI is required")
        configure_worker()
        return serial.run_queue(executable, args.task_timeout, auto_approve=True)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    try:
        raise SystemExit(main())
    except (OSError, ValueError, RuntimeError, KeyboardInterrupt) as error:
        print(f"Feature queue stopped: {error}", file=sys.stderr)
        raise SystemExit(1)
