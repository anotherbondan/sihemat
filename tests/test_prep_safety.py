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


class SourceInventoryPolicy(unittest.TestCase):
    def test_source_files_checked_but_generated_private_trees_skipped(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ('docs/STATUS.md', 'contracts/example.json',
                         'backend/.venv/dependency/README.md',
                         'mobile/build/generated.json', 'data/private/session.json',
                         '.railway/node_modules/dependency/package.json'):
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text('synthetic', encoding='utf-8')
            found = {p.relative_to(root).as_posix() for p in prep.source_files(root)}
            self.assertEqual(found, {'docs/STATUS.md', 'contracts/example.json'})

    def test_broken_source_json_is_not_hidden_by_workspace_mode(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            path = root / 'malformed.json'
            path.write_text('not JSON', encoding='utf-8')
            self.assertIn(path, list(prep.source_files(root)))


class LocalLinkPolicy(unittest.TestCase):
    def test_angle_wrapped_space_path_resolves_without_weakening_containment(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory).resolve()
            source = root / 'README.md'
            target = root / 'Reference file.md'
            target.write_text('synthetic', encoding='utf-8')
            self.assertEqual(prep.resolve_local_link(source, '<Reference file.md>', root), target)
            with self.assertRaisesRegex(ValueError, 'outside kit'):
                prep.resolve_local_link(source, '<../private.md>', root)
            with self.assertRaisesRegex(ValueError, 'Broken link'):
                prep.resolve_local_link(source, '<Missing file.md>', root)
            self.assertIsNone(prep.resolve_local_link(source, '<https://example.invalid>', root))


if __name__ == '__main__':
    unittest.main()
