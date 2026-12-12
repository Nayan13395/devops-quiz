from contextlib import ExitStack
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import run_pending_tasks as queue
import run_feature_tasks as features
import run_app_update_tasks as updates


def task(identifier, status="pending"):
    return {"id": identifier, "name": identifier, "status": status, "detail": "",
            "checks": [{"name": "Verify behavior", "done": status == "done"}]}


class SequentialQueueTests(unittest.TestCase):
    def setUp(self):
        self.temp = TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.stack = ExitStack()
        self.addCleanup(self.stack.close)
        for name, value in {
            "ROOT": self.root,
            "TRACKER": self.root / "tracker.json",
            "QUEUE": self.root / "queue.json",
            "HISTORY": self.root / "history.json",
            "WORK": self.root / "work",
        }.items():
            self.stack.enter_context(patch.object(queue, name, value))
        queue.write(queue.TRACKER, {"tasks": [
            task("old", "done"), task("second"), task("active", "in_progress"),
            task("expert-content-review"),
        ], "card_languages": ["old"], "current_evidence": {"old": True}})

    def test_prepare_archives_old_entries_and_prioritizes_only_active_work(self):
        result = queue.prepare()
        self.assertEqual(result["order"], ["active", "second", "expert-content-review"])
        state = queue.read(queue.TRACKER)
        self.assertNotIn("card_languages", state)
        self.assertEqual([item["id"] for item in state["tasks"]], result["order"])
        self.assertEqual(queue.read(queue.HISTORY)["archives"][0]["tasks"][0]["id"], "old")
        queue.prepare()
        self.assertEqual(len(queue.read(queue.HISTORY)["archives"]), 1)

    def test_second_runner_cannot_acquire_the_same_lock(self):
        with queue.queue_lock():
            with self.assertRaisesRegex(RuntimeError, "already running"):
                with queue.queue_lock():
                    self.fail("Two runners acquired the same lock")

    def test_tasks_and_their_validation_run_in_strict_sequence(self):
        queue.prepare()
        events = []

        def execute(command, log, timeout):
            identifier = log.parent.parent.name
            events.append((identifier, log.name))
            if log.name == "work.log":
                queue.write(log.parent / "result.json", {
                    "task_id": identifier, "status": "done", "summary": "Verified",
                    "checks": ["Verify behavior"],
                    "validation": [{"command": ["python", "-m", "unittest"]}],
                })
            return 0

        with patch.object(queue, "execute", side_effect=execute):
            self.assertEqual(queue.run_queue("copilot", 10), 0)
        self.assertEqual(events, [
            ("active", "work.log"), ("active", "validation-1.log"),
            ("second", "work.log"), ("second", "validation-1.log"),
        ])
        self.assertEqual(queue.read(queue.QUEUE)["completed"], ["active", "second"])
        self.assertEqual(queue.read(queue.QUEUE)["blocked"], ["expert-content-review"])
        self.assertEqual([item["id"] for item in queue.read(queue.TRACKER)["tasks"]],
                         ["expert-content-review"])

    def test_failed_independent_validation_stops_before_the_next_task(self):
        queue.prepare()
        events = []

        def execute(command, log, timeout):
            events.append(log.name)
            if log.name == "work.log":
                queue.write(log.parent / "result.json", {
                    "task_id": "active", "status": "done", "summary": "Claimed done",
                    "checks": ["Verify behavior"],
                    "validation": [{"command": ["python", "-m", "unittest"]}],
                })
                return 0
            return 1

        with patch.object(queue, "execute", side_effect=execute):
            self.assertEqual(queue.run_queue("copilot", 10), 1)
        self.assertEqual(events, ["work.log", "validation-1.log"])
        self.assertEqual(queue.read(queue.QUEUE)["completed"], [])
        self.assertEqual(queue.read(queue.QUEUE)["status"], "stopped_on_error")

    def test_completion_without_acceptance_checks_or_validation_is_rejected(self):
        with self.assertRaisesRegex(ValueError, "acceptance"):
            queue.receipt_checks(task("test"), {
                "task_id": "test", "status": "done", "summary": "No proof", "checks": [],
            })
        with self.assertRaisesRegex(ValueError, "validation"):
            queue.receipt_checks(task("test"), {
                "task_id": "test", "status": "done", "summary": "No proof",
                "checks": ["Verify behavior"],
            })

    def test_feature_batch_archives_all_old_entries_and_blocks_missing_videos(self):
        result = features.prepare()
        self.assertEqual(len(result["order"]), 13)
        self.assertEqual(result["blocked"], ["answer-video-animation", "plinko-video-game"])
        self.assertTrue(result["auto_approval"])
        archived = queue.read(queue.HISTORY)["archives"][0]
        self.assertEqual(len(archived["tasks"]), 4)
        self.assertNotIn("old", result["order"])
        with self.assertRaisesRegex(ValueError, "already prepared"):
            features.prepare()
        self.assertEqual(len(queue.read(queue.HISTORY)["archives"]), 1)

    def test_app_update_batch_queues_every_request_in_order(self):
        queue.write(queue.QUEUE, {"batch": "other", "status": "running"})
        with self.assertRaisesRegex(ValueError, "still running"):
            updates.prepare()
        queue.write(queue.QUEUE, {"batch": "other", "status": "done"})
        result = updates.prepare()
        self.assertEqual(result["order"][0], "special-theme-category")
        self.assertEqual(result["order"][-1], "app-update-regression")
        self.assertLess(result["order"].index("coupon-codes"),
                        result["order"].index("menu-localization"))
        self.assertEqual(result["blocked"], [])
        self.assertEqual(len(queue.read(queue.HISTORY)["archives"][0]["tasks"]), 4)
        tasks = {item["id"]: item for item in queue.read(queue.TRACKER)["tasks"]}
        self.assertIn("DQ-05122025", tasks["coupon-codes"]["instructions"])
        with self.assertRaisesRegex(ValueError, "already prepared"):
            updates.prepare()

    def test_auto_approval_keeps_git_denials_and_uses_a_request_file(self):
        features.prepare()
        state = queue.read(queue.TRACKER)
        for entry in state["tasks"]:
            entry["status"] = "blocked"
        state["tasks"][0]["status"] = "pending"
        queue.write(queue.TRACKER, state)
        commands = []

        def execute(command, log, timeout):
            commands.append(command)
            request = log.parent / "request.txt"
            self.assertIn("300 genuinely distinct", request.read_text(encoding="utf-8"))
            queue.write(log.parent / "result.json", {
                "task_id": "arrow-500-levels", "status": "blocked",
                "summary": "Explicit test blocker",
            })
            return 0

        with patch.object(queue, "execute", side_effect=execute):
            self.assertEqual(queue.run_queue("copilot", 10, auto_approve=True), 0)
        self.assertEqual(len(commands), 1)
        self.assertIn("--allow-all-tools", commands[0])
        self.assertIn("--deny-tool=shell(git push)", commands[0])
        self.assertIn("--deny-tool=shell(git reset)", commands[0])
        self.assertLess(len(commands[0][2]), 1000)

    def test_supplied_video_references_unblock_only_the_matching_tasks(self):
        video = self.root / "button.mp4"
        video.write_bytes(b"fixture")
        result = features.prepare({"answer-video-animation": video})
        self.assertEqual(result["blocked"], ["plinko-video-game"])
        entry = next(item for item in queue.read(queue.TRACKER)["tasks"]
                     if item["id"] == "answer-video-animation")
        staged = Path(entry["reference_video"])
        self.assertTrue(staged.is_relative_to(self.root))
        self.assertEqual(staged.read_bytes(), video.read_bytes())
        self.assertNotEqual(staged, video)
        self.assertEqual(entry["status"], "pending")

    def test_missing_video_does_not_replace_the_existing_tracker(self):
        before = queue.read(queue.TRACKER)
        with self.assertRaisesRegex(ValueError, "does not exist"):
            features.prepare({"answer-video-animation": self.root / "missing.mp4"})
        self.assertEqual(queue.read(queue.TRACKER), before)

    def test_backend_validation_commands_are_accepted(self):
        for command in (["node", "--test", "functions"], ["npm", "--prefix", "functions", "test"]):
            queue.receipt_checks(task("backend"), {
                "task_id": "backend", "status": "done", "summary": "Backend tests",
                "checks": ["Verify behavior"], "validation": [{"command": command}],
            })

    def test_reads_windows_powershell_utf8_bom_receipts(self):
        receipt = self.root / "receipt.json"
        receipt.write_text('{"status":"done"}', encoding="utf-8-sig")
        self.assertEqual(queue.read(receipt), {"status": "done"})

    def test_verified_recovery_clears_the_previous_blocker(self):
        result = queue.prepare()
        queue.finish_task("active", "blocked", "Receipt could not be read", result)
        self.assertIn("active", result["blocked"])
        queue.finish_task("active", "done", "Independently verified", result)
        self.assertNotIn("active", result["blocked"])
        self.assertIn("active", result["completed"])


if __name__ == "__main__":
    unittest.main()
