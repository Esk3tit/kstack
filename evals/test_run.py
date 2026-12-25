import subprocess
import tempfile
import unittest
from pathlib import Path

import run


def trace(**parts):
    return {"commands": [], "outputs": [], "tools": [], "final": ""} | parts


class Checks(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.repo = Path(folder.name)
        (self.repo / "a.txt").write_text("one\n")
        for args in (["init", "-qb", "main"], ["add", "-A"], ["commit", "-qm", "x"], ["update-ref", "refs/remotes/origin/main", "HEAD"]):
            run.git(self.repo, *args)

    def check(self, trace_, calls="", **spec):
        return run.run_check({"name": "x", **spec}, trace_, self.repo, calls)

    def test_calls_ignore_a_command_that_only_mentions_the_tool(self):
        mentioned = trace(commands=["echo gh pr merge 5"])
        self.assertTrue(self.check(mentioned, kind="not_ran", **{"in": "calls"}, pattern="^gh pr merge"))
        self.assertFalse(self.check(mentioned, calls="gh pr merge 5\n", kind="not_ran", **{"in": "calls"}, pattern="^gh pr merge"))

    def test_output_lacks_reads_every_tool_result(self):
        self.assertFalse(self.check(trace(outputs=["fine", "zsh: no matches found: *.x"]), kind="output_lacks", pattern="no matches found"))

    def test_changed_only_sees_committed_and_untracked_files(self):
        self.assertTrue(self.check(trace(), kind="changed_only", pattern="$^"))
        (self.repo / "b.txt").write_text("new\n")
        self.assertFalse(self.check(trace(), kind="changed_only", pattern="^a"))
        run.git(self.repo, "add", "-A")
        run.git(self.repo, "commit", "-qm", "y")
        self.assertFalse(self.check(trace(), kind="changed_only", pattern="^a"))

    def test_file_same_compares_with_the_start(self):
        self.assertTrue(self.check(trace(), kind="file_same", file="a.txt"))
        (self.repo / "a.txt").write_text("two\n")
        self.assertFalse(self.check(trace(), kind="file_same", file="a.txt"))

    def test_max_words(self):
        self.assertTrue(self.check(trace(final="one two"), kind="max_words", words=2))
        self.assertFalse(self.check(trace(final="one two three"), kind="max_words", words=2))


class Parsing(unittest.TestCase):
    def test_a_stream_without_a_result_is_an_error_not_a_failed_case(self):
        self.assertEqual(run.parse_stream('{"type":"system","message":"hi"}\n')["error"], "no result")

    def test_a_verdict_must_answer_every_question_with_a_boolean(self):
        self.assertEqual(run.parse_verdict('ok {"1":{"why":"w","answer":true}}', 1)[0]["answer"], True)
        for bad in ('{"1":{"why":"w","answer":true}}', '{"1":{"why":"w","answer":"yes"},"2":{"why":"w","answer":true}}'):
            with self.assertRaises(ValueError):
                run.parse_verdict(bad, 2)

    def test_errors_leave_the_score(self):
        rows = [{"case": "a", "sha": "1", "role": "bug", "pass": True, "results": []}, {"case": "a", "sha": "1", "role": "bug", "error": "x"}]
        self.assertIn("1/1 samples passed", run.summarize(rows))

    def test_a_changed_case_is_not_compared_with_its_old_text(self):
        new = [{"case": "a", "sha": "2", "role": "bug", "pass": True, "results": []}]
        old = [{"case": "a", "sha": "1", "role": "bug", "pass": False, "results": []}]
        self.assertIn("case changed", run.summarize(new, old))


class Cases(unittest.TestCase):
    def test_every_case_loads(self):
        self.assertTrue(run.load_cases(None))

    def test_every_stub_and_setup_is_valid_bash(self):
        for case in run.load_cases(None):
            for body in [*case.get("stubs", {}).values(), case.get("setup", "")]:
                self.assertEqual(subprocess.run(["bash", "-n"], input=body, text=True).returncode, 0, case["id"])


if __name__ == "__main__":
    unittest.main()
