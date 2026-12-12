"""Run the December 2026 app update requests one by one through Copilot CLI.

python tools\\run_app_update_tasks.py --prepare
python tools\\run_app_update_tasks.py --run
python tools\\run_app_update_tasks.py --status

Each task is a separate Copilot CLI session started only after the previous one
finished and its validation commands were independently rerun. Git publishing
and destructive Git commands remain denied.
"""

import argparse
import json
import shutil
import sys

import run_pending_tasks as serial

BATCH = "app-update-requests-2026-12-12"
MASTER_COUPON = "DQ-05122025"
COUPON_OUTPUT = "translator\\cache\\coupon_codes\\generated_coupon_codes.csv"


def task(identifier, name, instructions, checks):
    return {
        "id": identifier,
        "name": name,
        "status": "pending",
        "detail": "Queued; one task at a time.",
        "instructions": instructions,
        "checks": [{"name": check, "done": False} for check in checks],
    }


def requested_tasks():
    return [
        task("special-theme-category", "Themes: move Barbee and Valentine to Special",
             "In lib/models/app_theme.dart, Barbee (AppThemeType.barbee, 30000 points) and "
             "Valentine Day (AppThemeType.valentineDay, 40000 points) are currently unlocked "
             "by points. Remove them from points-based unlocking and from the points unlock "
             "progression/notifications, and show them in a dedicated Special category in the "
             "theme screen. Keep the existing annual Valentine's week free period behaviour. "
             "Special themes are obtained through their special availability or coupon codes "
             "(added by a later task), never by reaching a point total. Users who already "
             "selected or unlocked them must not lose their current theme. Localize the "
             "category label for every supported locale.",
             ["Verify Barbee and Valentine are not unlocked by points",
              "Verify both appear in the Special category and existing selections survive"]),
        task("avengers-doomsday-theme", "Themes: Avengers Doomsday (16-31 Dec 2026)",
             "Add an original Avengers: Doomsday inspired theme (original colours/emoji only, "
             "no copyrighted logos or artwork) available from 16 Dec 2026 00:00 to 31 Dec 2026 "
             "23:59:59 local time inclusive, shown in the Special category, and hidden "
             "outside that window. If a user has it selected when the window ends, fall back "
             "safely to their previous/default theme. Use an injectable clock so date "
             "boundaries are testable.",
             ["Verify the Avengers Doomsday theme is visible only from 16 to 31 Dec 2026",
              "Verify selected expired themes fall back safely"]),
        task("movie-release-themes", "Themes: upcoming Bollywood and Hollywood releases",
             "Add data-driven time-limited themes for major upcoming Bollywood and Hollywood "
             "theatrical releases through 31 Dec 2027. Research current release dates with "
             "web search and record the source URL and date checked next to each entry; skip "
             "films without a confirmed specific date. Each theme is visible for exactly 15 "
             "days: from 7 days before release to 7 days after release (inclusive), then hidden "
             "permanently. Use the same Special category, expiry fallback and injectable clock "
             "as the Avengers Doomsday theme (do not duplicate the Avengers entry). Use "
             "original colour palettes and emoji only; no posters, logos or copyrighted art.",
             ["Verify each movie theme is visible for exactly 15 days around its release",
              "Verify movie themes are hidden after their window and release data cites sources"]),
        task("sky-orange-theme", "Themes: sky blue and orange at 175000 points",
             "Add a new points-unlocked theme requiring 175000 points using a sky blue and "
             "orange combination with readable contrast in both its components. Integrate "
             "it with the existing theme ordering, unlock notifications and localization.",
             ["Verify the sky blue and orange theme unlocks at 175000 points",
              "Verify theme contrast and theme screen ordering"]),
        task("coupon-codes", "Settings: coupon codes and master unlock",
             "Add a Coupon code entry in Settings. Codes are case-insensitive, trimmed and "
             f"redeemed permanently (persisted, and synced via existing profile storage if "
             f"present). The master code {MASTER_COUPON} permanently unlocks everything: all "
             "themes (including Special and time-limited themes), all quizzes/categories, "
             "certificates, achievements and every game level. Add a single entitlement check "
             "consulted by every existing unlock gate instead of faking point totals. Also "
             "generate a reasonable set of random single-purpose codes (e.g. per Special "
             "theme, all themes, all game levels, all quizzes, certificates) with a secure "
             "generator. Store only salted SHA-256 hashes in source, never plaintext codes "
             "(including the master code). Write the plaintext generated codes and what each "
             f"unlocks to {COUPON_OUTPUT} (git-ignored) and mention that path in the receipt. "
             "Show localized success, invalid and already-redeemed messages; throttle repeated "
             "invalid attempts.",
             ["Verify the master coupon unlocks every theme, quiz, certificate, achievement and game level",
              "Verify generated coupons unlock only their scope and persist forever",
              "Verify invalid and repeated codes are rejected and no plaintext codes are in source"]),
        task("system-theme-day-night", "System theme: selected theme by day, dark at night",
             "Change the System/automatic theme mode so that during daytime it uses the "
             "user's selected theme instead of Light, and at night it uses Dark. Reuse the "
             "existing day/night boundaries if any (see test/auto_theme_test.dart); otherwise "
             "use 06:00-18:00 as day. Switch automatically at the boundary while the app is open.",
             ["Verify system mode uses the selected theme during the day",
              "Verify system mode uses dark at night and switches at the boundary"]),
        task("mobile-vibration-fix", "Mobile: make vibration actually vibrate",
             "Vibration does not work on phones. lib/services/game_vibration_service.dart only "
             "calls HapticFeedback.vibrate()/mediumImpact(), which Android suppresses when "
             "system touch feedback is off, and android/app/src/main/AndroidManifest.xml has "
             "no android.permission.VIBRATE. Make enabled vibration produce a real vibration on "
             "Android and iOS (e.g. a maintained vibration plugin or platform channel, plus the "
             "permission), keeping the existing setting, disabled behaviour and web/desktop "
             "safety. Check every place that should vibrate uses the service. Physical-device "
             "confirmation is outside automated checks; state that honestly in the summary.",
             ["Verify Android vibration permission and real vibrator integration",
              "Verify vibration respects the setting and is safe on unsupported platforms"]),
        task("whats-new-1-10-7", "Notifications: only 1.10.7 features",
             "Show only version 1.10.7 features in What's New and in-app notifications. Hide "
             "older version feature announcements from the notification list (do not delete "
             "user-generated or non-feature notifications). Keep localization for every locale.",
             ["Verify only 1.10.7 features are shown in What's New",
              "Verify older feature notifications are hidden"]),
        task("compact-points", "Points: M/B/T formatting above 1 crore",
             "When a points value exceeds 1 crore (10,000,000), display it with Millions (M), "
             "Billions (B) and Trillions (T) suffixes (e.g. 12.5M, 3.2B, 1.1T) everywhere points "
             "are shown: header, drawer, leaderboard, theme requirements, rewards and games. "
             "Values up to 1 crore keep the current formatting. Use one shared formatter with "
             "sensible rounding and no overflow on narrow screens.",
             ["Verify values above 1 crore use M, B and T suffixes",
              "Verify values up to 1 crore are unchanged and all point displays use the formatter"]),
        task("plinko-fixes", "Plinko: responsive board, 5 drops per day, leaderboard",
             "The Plinko board (lib/screens/plinko_screen.dart) overflows the screen. Make it "
             "fit all screen sizes and orientations (small phones through tablets/desktop) "
             "without clipping pegs, slots or controls. Limit play to 5 drops per day "
             "(local day reset, persisted, remaining count visible, duplicate-reward safe). "
             "Ensure Plinko points are credited to the leaderboard through the existing "
             "leaderboard/point services.",
             ["Verify the Plinko board fits small, large and landscape screens",
              "Verify the 5 drops per day limit and daily reset",
              "Verify Plinko points reach the leaderboard"]),
        task("menu-localization", "Localization: all menus in every language",
             "Audit every menu, drawer item, settings entry, dialog, bottom bar and button label "
             "in the app (including those added by earlier tasks in this batch) for hard-coded "
             "or untranslated strings. Move them to ARB resources and translate into every "
             "supported locale using the existing translation tooling with --workers 1, then "
             "regenerate localizations. Use the existing translation audit tests.",
             ["Verify no hard-coded menu strings remain",
              "Verify every menu key is translated in every supported locale"]),
        task("app-update-regression", "Verify the integrated update batch",
             "Run combined regressions for this batch after all preceding steps: flutter "
             "analyze (no new diagnostics), relevant flutter tests and the Python runner "
             "tests. Fix tightly coupled regressions only. Report physical-device vibration "
             "honestly as not certified by automation. Do not commit or push.",
             ["Run integrated update regressions",
              "Run analysis and automation checks"]),
    ]


def prepare():
    previous_queue = serial.read(serial.QUEUE) if serial.QUEUE.exists() else {}
    if previous_queue.get("batch") == BATCH:
        raise ValueError("This batch is already prepared; use --run to resume, not --prepare")
    if previous_queue.get("status") == "running":
        raise ValueError("Another queue is still running; wait for it before preparing")
    previous_state = serial.read(serial.TRACKER) if serial.TRACKER.exists() else {}
    history = serial.read(serial.HISTORY) if serial.HISTORY.exists() else {"archives": []}
    history["archives"].append({
        "archived_at": serial.now(),
        "reason": "New app update batch prepared",
        "previous_tracker": previous_state,
        "previous_queue": previous_queue,
        "tasks": previous_state.get("tasks", []),
    })
    serial.write(serial.HISTORY, history)
    tasks = requested_tasks()
    queue = {
        "batch": BATCH, "created_at": serial.now(), "updated_at": serial.now(),
        "order": [entry["id"] for entry in tasks], "completed": [], "blocked": [],
        "status": "ready", "active_task": None, "runner_pid": None,
        "parallel_tasks": 1, "auto_approval": True, "mode": "sequential",
    }
    serial.write(serial.TRACKER, {
        "task": "App update requests",
        "batch": BATCH, "updated_at": serial.now(), "status": "in_progress",
        "phase": f"Prepared sequential queue of {len(tasks)} tasks.",
        "scope": "Only this update batch. Previous entries are archived, not discarded.",
        "notes": [
            "One Copilot task at a time; completion requires independently rerun validation.",
            "Physical-device vibration needs a real phone to confirm.",
            f"Plaintext coupon codes are written only to {COUPON_OUTPUT} (git-ignored).",
        ],
        "queue_script": "tools\\run_app_update_tasks.py",
        "queue_state": "tools\\pending_task_queue.json",
        "completed_history": "tools\\completed_task_history.json",
        "tasks": tasks,
    })
    serial.write(serial.QUEUE, queue)
    return queue


def configure_worker():
    original = serial.prompt_for

    def prompt_for(entry, result_path):
        return original(entry, result_path) + (
            "\nAdditional batch constraints: Do not edit tools/run_app_update_tasks.py, "
            "tools/run_feature_tasks.py, tools/progress_server.py or the Python runner tests. "
            "Do not launch any other Copilot processes. The instructions field in the task is "
            "part of its acceptance requirements. Keep unrelated uncommitted edits intact. "
            "Use Windows paths. The app version is 1.10.7; do not change it. Add focused "
            "Flutter tests for new behaviour in existing test files where they fit. "
            "Never install packages unless a changed manifest or a missing-dependency "
            "validation failure requires it. Never put plaintext coupon codes in tracked files "
            "or in the receipt."
        )

    serial.prompt_for = prompt_for


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument("--prepare", action="store_true")
    action.add_argument("--run", action="store_true")
    action.add_argument("--status", action="store_true")
    parser.add_argument("--task-timeout", type=int, default=21600)
    args = parser.parse_args(argv)
    if args.task_timeout < 1:
        parser.error("Task timeout must be positive")
    if args.status:
        print(json.dumps(serial.read(serial.QUEUE), indent=2))
        return 0
    with serial.queue_lock():
        if args.prepare:
            queue = prepare()
            print(f"Prepared {len(queue['order'])} tasks; concurrency=1.")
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
        print(f"App update queue stopped: {error}", file=sys.stderr)
        raise SystemExit(1)
