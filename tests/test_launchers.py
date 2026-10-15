"""Exercise the actual Bash entry points without network access or music downloads."""

import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import textwrap
import unittest


ROOT = Path(__file__).resolve().parents[1]


class LauncherTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        # Spaces exercise shell quoting; a different cwd exercises path resolution.
        self.project = self.base / "downloader folder"
        self.project.mkdir()
        for name in ("setup.sh", "download.sh", "requirements.txt"):
            shutil.copy2(ROOT / name, self.project / name)
        self.bin = self.base / "bin"
        self.bin.mkdir()
        self.log = self.base / "calls.jsonl"
        self.env = {
            **os.environ,
            "PATH": f"{self.bin}{os.pathsep}{os.defpath}",
            "FAKE_LOG": str(self.log),
        }
        self.python_stub = f"#!{sys.executable}\n" + textwrap.dedent('''\
            import json
            import os
            from pathlib import Path
            import shutil
            import sys

            args = sys.argv[1:]
            with open(os.environ["FAKE_LOG"], "a") as log:
                log.write(json.dumps(args) + "\\n")
            if args[:2] == ["-m", "venv"]:
                if os.environ.get("FAKE_VENV_FAIL"):
                    sys.exit(1)
                target = Path(args[2]) / "bin" / "python"
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(__file__, target)
            elif args[:2] == ["-m", "pip"]:
                if "--version" in args:
                    sys.exit(int(os.environ.get("FAKE_PIP_MISSING", "0")))
                sys.exit(int(os.environ.get("FAKE_PIP_EXIT", "0")))
            elif args[:2] == ["-m", "yt_dlp"]:
                if args[2:] == ["--version"]:
                    print("2026.08.19")
                sys.exit(int(os.environ.get("FAKE_DOWNLOAD_EXIT", "0")))
            elif args == ["-c", "import yt_dlp"]:
                sys.exit(int(os.environ.get("FAKE_IMPORT_FAIL", "0")))
            elif args and args[0] == "-c":
                sys.exit(int(os.environ.get("FAKE_OLD_PYTHON", "0")))
            else:
                sys.exit("Unexpected fake Python invocation: " + repr(args))
            ''')
        self.write_executable(self.bin / "python3", self.python_stub)
        for tool in ("ffmpeg", "ffprobe"):
            self.write_executable(self.bin / tool, "#!/bin/sh\nexit 0\n")

    def write_executable(self, path, content):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content)
        path.chmod(0o755)

    def install_fake_python(self):
        self.write_executable(self.project / ".venv/bin/python", self.python_stub)

    def run_script(self, script, *args, **env):
        return subprocess.run(
            [str(self.project / script), *args],
            cwd=self.base,
            env={**self.env, **env},
            capture_output=True,
            text=True,
            timeout=10,
        )

    def calls(self):
        if not self.log.exists():
            return []
        return [json.loads(line) for line in self.log.read_text().splitlines()]

    def test_help_and_no_arguments_do_not_require_installation(self):
        for args in ((), ("--help",), ("-h",)):
            with self.subTest(args=args):
                result = self.run_script("download.sh", *args)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertIn("Usage:", result.stdout)
        self.assertEqual(self.calls(), [])
        self.assertFalse((self.project / ".venv").exists())

    def test_missing_or_incomplete_installation_has_actionable_error(self):
        result = self.run_script("download.sh", "https://soundcloud.com/a/b")
        self.assertEqual(result.returncode, 1)
        self.assertIn("setup.sh", result.stderr)
        self.install_fake_python()
        result = self.run_script(
            "download.sh", "https://soundcloud.com/a/b", FAKE_IMPORT_FAIL="1"
        )
        self.assertEqual(result.returncode, 1)
        self.assertIn("setup.sh", result.stderr)

    def test_paths_are_independent_of_working_directory(self):
        self.install_fake_python()
        result = self.run_script("download.sh", "https://soundcloud.com/a/b")
        self.assertEqual(result.returncode, 0, result.stderr)
        args = self.calls()[-1]
        self.assertEqual(args[args.index("--paths") + 1],
                         str(self.project / "Music Files/Downloads"))
        self.assertEqual(args[args.index("--download-archive") + 1],
                         str(self.project / ".download-archive.txt"))

    def test_overrides_and_shell_metacharacters_pass_through_unchanged(self):
        self.install_fake_python()
        url = "https://soundcloud.com/a/b?x=1&title=$(touch INJECTED);hello"
        user_args = ["-P", "my music folder", "--no-download-archive", url]
        result = self.run_script("download.sh", *user_args)
        self.assertEqual(result.returncode, 0, result.stderr)
        args = self.calls()[-1]
        self.assertEqual(args[-len(user_args):], user_args)
        self.assertLess(args.index("--paths"), args.index("-P"))
        self.assertFalse((self.base / "INJECTED").exists())

    def test_batch_and_simulation_arguments_are_supported_without_creating_media(self):
        self.install_fake_python()
        user_args = ["--simulate", "--batch-file", "my urls.txt"]
        result = self.run_script("download.sh", *user_args)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls()[-1][-len(user_args):], user_args)
        self.assertFalse((self.project / ".download-archive.txt").exists())
        self.assertFalse((self.project / "Music Files").exists())

    def test_download_failures_reach_the_caller(self):
        self.install_fake_python()
        result = self.run_script(
            "download.sh", "https://soundcloud.com/a/b", FAKE_DOWNLOAD_EXIT="7"
        )
        self.assertEqual(result.returncode, 7)
        args = self.calls()[-1]
        self.assertIn("--no-abort-on-error", args)
        self.assertNotIn("--ignore-errors", args)

    def test_setup_creates_local_environment_and_reuses_it_for_updates(self):
        for _ in range(2):
            result = self.run_script("setup.sh")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("Ready.", result.stdout)
        calls = self.calls()
        self.assertEqual(sum(args[:2] == ["-m", "venv"] for args in calls), 1)
        installs = [args for args in calls if args[:3] == ["-m", "pip", "install"]]
        self.assertEqual(len(installs), 2)
        for args in installs:
            self.assertIn("--upgrade", args)
            self.assertNotIn("--pre", args)
            self.assertEqual(args[-1], str(self.project / "requirements.txt"))

    def test_update_alias_can_opt_into_nightly(self):
        result = self.run_script("download.sh", "--update", "--nightly")
        self.assertEqual(result.returncode, 0, result.stderr)
        installs = [args for args in self.calls()
                    if args[:3] == ["-m", "pip", "install"]]
        self.assertEqual(len(installs), 1)
        self.assertIn("--pre", installs[0])

    def test_setup_rejects_invalid_options_before_changing_anything(self):
        for args in (("--bad-option",), ("--nightly", "extra")):
            with self.subTest(args=args):
                result = self.run_script("setup.sh", *args)
                self.assertEqual(result.returncode, 2)
        self.assertEqual(self.calls(), [])
        self.assertFalse((self.project / ".venv").exists())

    def test_old_python_and_venv_failure_have_actionable_errors(self):
        result = self.run_script("setup.sh", FAKE_OLD_PYTHON="1")
        self.assertEqual(result.returncode, 1)
        self.assertIn("Python 3.10+", result.stderr)
        result = self.run_script("setup.sh", FAKE_VENV_FAIL="1")
        self.assertEqual(result.returncode, 1)
        self.assertIn("python3-venv", result.stderr)

    def test_setup_recovers_an_environment_without_pip(self):
        self.install_fake_python()
        result = self.run_script("setup.sh", FAKE_PIP_MISSING="1")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(["-m", "venv", str(self.project / ".venv")], self.calls())

    def test_pip_failure_does_not_report_ready(self):
        result = self.run_script("setup.sh", FAKE_PIP_EXIT="1")
        self.assertEqual(result.returncode, 1)
        self.assertIn("Internet/PyPI", result.stderr)
        self.assertNotIn("Ready.", result.stdout)


if __name__ == "__main__":
    unittest.main()
