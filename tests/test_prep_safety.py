"""Packaging/workspace .env policy regression checks, not application tests."""
import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest

spec = importlib.util.spec_from_file_location(
    'check_prep', Path(__file__).resolve().parents[1] / 'scripts/check_prep.py'
)
prep = importlib.util.module_from_spec(spec)
spec.loader.exec_module(prep)


class PrivateEnvironmentPolicy(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.git('init', '--quiet')
        (self.root / '.env').write_text('SYNTHETIC_ONLY=yes\n', encoding='utf-8')

    def git(self, *args):
        subprocess.run(['git', *args], cwd=self.root, check=True, capture_output=True)

    def ignore(self):
        (self.root / '.gitignore').write_text('.env\n', encoding='utf-8')

    def test_packaging_rejects_even_ignored_environment(self):
        self.ignore()
        with self.assertRaises(ValueError):
            prep.check_private_env(self.root)

    def test_workspace_accepts_ignored_untracked_environment(self):
        self.ignore()
        prep.check_private_env(self.root, workspace=True)

    def test_workspace_rejects_unignored_environment(self):
        with self.assertRaises(ValueError):
            prep.check_private_env(self.root, workspace=True)

    def test_workspace_rejects_force_tracked_ignored_environment(self):
        self.ignore()
        self.git('add', '--force', '.env')
        with self.assertRaises(ValueError):
            prep.check_private_env(self.root, workspace=True)


if __name__ == '__main__':
    unittest.main()
