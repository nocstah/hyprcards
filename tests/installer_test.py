#!/usr/bin/env python3
"""When install_hyprflip.py asks Hyprflip's bootstrap for the movement shortcuts."""
import importlib.util
from pathlib import Path
import tempfile
import unittest

spec = importlib.util.spec_from_file_location('install_hyprflip', Path(__file__).resolve().parents[1] / 'hyprcards/install_hyprflip.py')
installer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(installer)


class NewSetup(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory(prefix='omacards-installer-')
        self.addCleanup(directory.cleanup)
        self.home = Path(directory.name)
        self.state = self.home / '.local/state/hyprflip'

    def test_nothing_recorded_is_a_new_setup(self):
        self.assertTrue(installer.new_setup({'HOME': str(self.home)}))
        self.state.mkdir(parents=True)
        self.assertTrue(installer.new_setup({'HOME': str(self.home)}))

    def test_an_install_or_a_choice_is_not(self):
        self.state.mkdir(parents=True)
        for name in ('installed-release', 'installed-commit', 'navigation-choice'):
            with self.subTest(name=name):
                (self.state / name).write_text('x\n')
                self.assertFalse(installer.new_setup({'HOME': str(self.home)}))
                (self.state / name).unlink()

    def test_state_home_is_honoured(self):
        other = self.home / 'state'
        (other / 'hyprflip').mkdir(parents=True)
        (other / 'hyprflip/installed-release').write_text('0.3.0-rc.22\n')
        self.assertFalse(installer.new_setup({'HOME': str(self.home), 'XDG_STATE_HOME': str(other)}))
        self.assertTrue(installer.new_setup({'HOME': str(self.home)}))


class Arguments(unittest.TestCase):
    def source(self, bootstrap):
        directory = tempfile.TemporaryDirectory(prefix='omacards-source-')
        self.addCleanup(directory.cleanup)
        source = Path(directory.name)
        (source / 'scripts').mkdir()
        (source / 'scripts/bootstrap.py').write_text(bootstrap)
        return source

    def test_new_setup_asks_for_the_shortcuts(self):
        source = self.source("parser.add_argument('--navigation', action='store_true')\n")
        self.assertEqual(installer.bootstrap_arguments(source, True), ['--json', '--navigation'])

    def test_updates_never_do(self):
        source = self.source("parser.add_argument('--navigation', action='store_true')\n")
        self.assertEqual(installer.bootstrap_arguments(source, False), ['--json'])

    def test_a_bootstrap_without_them_is_not_asked(self):
        source = self.source("parser.add_argument('--json', action='store_true')\n")
        self.assertEqual(installer.bootstrap_arguments(source, True), ['--json'])


class DownloadGuards(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory(prefix='omacards-download-')
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)

    def test_refuses_regular_file_or_broken_symlink_at_source_path(self):
        file_target = self.root / 'not-a-dir'
        file_target.write_text('hello\n')
        with self.assertRaisesRegex(RuntimeError, 'not a Hyprflip checkout'):
            installer.download('0' * 40, file_target)
        broken = self.root / 'broken-link'
        broken.symlink_to(self.root / 'missing-target')
        with self.assertRaisesRegex(RuntimeError, 'not a Hyprflip checkout'):
            installer.download('0' * 40, broken)
        non_empty = self.root / 'non-empty'
        non_empty.mkdir()
        (non_empty / 'file.txt').write_text('x')
        with self.assertRaisesRegex(RuntimeError, 'not a Hyprflip checkout'):
            installer.download('0' * 40, non_empty)


if __name__ == '__main__':
    unittest.main()
