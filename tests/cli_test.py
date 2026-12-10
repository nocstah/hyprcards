#!/usr/bin/env python3
"""Unit tests for the standalone bin/hyprcards CLI and scripts/install.py."""
from importlib.machinery import SourceFileLoader
import importlib.util
import json
import os
from pathlib import Path
import stat
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


def load_module(name, path):
    loader = SourceFileLoader(name, str(path))
    spec = importlib.util.spec_from_loader(name, loader)
    mod = importlib.util.module_from_spec(spec)
    loader.exec_module(mod)
    return mod


cli = load_module('hyprcards_cli', ROOT / 'bin/hyprcards')
installer = load_module('hyprcards_installer', ROOT / 'scripts/install.py')


class CliPathAndWaybarTest(unittest.TestCase):
    def test_find_runtime_dir_from_repo_and_env(self):
        self.assertEqual(cli.find_runtime_dir(env={}, script_path=ROOT / 'bin/hyprcards'), ROOT)
        with tempfile.TemporaryDirectory() as tmp:
            custom = Path(tmp) / 'custom'
            (custom / 'hyprcards').mkdir(parents=True)
            (custom / 'shell.qml').write_text('// stub\n')
            (custom / 'hyprcards/CardsService.qml').write_text('// stub\n')
            self.assertEqual(cli.find_runtime_dir(env={'HYPRCARDS_HOME': str(custom)}, script_path=Path('/nowhere/bin/hyprcards')),
                             custom)
            xdg = Path(tmp) / 'xdg'
            (xdg / 'hyprcards/hyprcards').mkdir(parents=True)
            (xdg / 'hyprcards/shell.qml').write_text('// stub\n')
            (xdg / 'hyprcards/hyprcards/CardsService.qml').write_text('// stub\n')
            self.assertEqual(cli.find_runtime_dir(env={'XDG_DATA_HOME': str(xdg)}, script_path=Path('/nowhere/bin/hyprcards')),
                             xdg / 'hyprcards')

    def test_waybar_formatting_states(self):
        stopped = cli.format_waybar({'running': False})
        self.assertEqual(stopped['class'], 'idle')
        self.assertIn('Click to open', stopped['tooltip'])

        idle_counts = cli.format_waybar({'running': True, 'opened': False, 'cards': 2, 'saved': 5})
        self.assertEqual(idle_counts['class'], 'idle')
        self.assertIn('2 open · 5 saved', idle_counts['tooltip'])

        opened = cli.format_waybar({'running': True, 'opened': True, 'cards': 1, 'saved': 3})
        self.assertEqual(opened['class'], 'open')

        installing = cli.format_waybar({'running': True, 'busy': True, 'installing': True})
        self.assertEqual(installing['class'], 'busy')
        self.assertIn('Installing Hyprflip', installing['tooltip'])

        opening = cli.format_waybar({'running': True, 'busy': True, 'opening': 'Comms'})
        self.assertEqual(opening['class'], 'busy')
        self.assertIn('Comms', opening['tooltip'])

        quiet = cli.format_waybar({'running': True, 'busy': True, 'quiet': True})
        self.assertIn('Saving your preference', quiet['tooltip'])

        err = cli.format_waybar({'running': True, 'error': 'Hyprflip is not loaded.'})
        self.assertEqual(err['class'], 'error')
        self.assertIn('Hyprflip is not loaded.', err['tooltip'])

    def test_open_auto_starts_daemon_and_retries_ipc(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            state_file = tmp_path / 'daemon-running'
            log_file = tmp_path / 'qs-calls.jsonl'
            mock_qs = tmp_path / 'mock-quickshell'
            mock_qs.write_text(
                '#!/usr/bin/env python3\n'
                'import json, os, pathlib, sys\n'
                'state = pathlib.Path(os.environ["MOCK_STATE"])\n'
                'log = pathlib.Path(os.environ["MOCK_LOG"])\n'
                'with log.open("a") as f: f.write(json.dumps(sys.argv[1:]) + "\\n")\n'
                'if sys.argv[1:2] == ["ipc"]:\n'
                '    if not state.exists():\n'
                '        sys.exit(1)\n'
                '    method = sys.argv[-2] if len(sys.argv) >= 2 and sys.argv[-2] in ("open", "toggle") else sys.argv[-1]\n'
                '    if method == "status":\n'
                '        print(json.dumps({"running": True, "opened": True, "cards": 1, "saved": 2}))\n'
                '    else:\n'
                '        print("ok")\n'
                '    sys.exit(0)\n'
                'if "-d" in sys.argv:\n'
                '    state.write_text("up")\n'
                '    sys.exit(0)\n'
                'sys.exit(0)\n'
            )
            mock_qs.chmod(mock_qs.stat().st_mode | stat.S_IXUSR)
            env = os.environ | {
                'HYPRCARDS_QUICKSHELL': str(mock_qs),
                'MOCK_STATE': str(state_file),
                'MOCK_LOG': str(log_file),
            }
            res = subprocess.run([sys.executable, str(ROOT / 'bin/hyprcards'), 'open', 'edit'],
                                 env=env, capture_output=True, text=True, timeout=15)
            self.assertEqual(res.returncode, 0, res.stderr)
            self.assertEqual(res.stdout.strip(), 'ok')
            calls = [json.loads(line) for line in log_file.read_text().splitlines()]
            self.assertEqual(calls[0][0], 'ipc')
            self.assertIn('-d', calls[1])
            self.assertEqual(calls[2][:1], ['ipc'])
            self.assertEqual(calls[2][-2:], ['open', 'edit'])

            wb = subprocess.run([sys.executable, str(ROOT / 'bin/hyprcards'), 'waybar'],
                                env=env, capture_output=True, text=True, timeout=15)
            self.assertEqual(wb.returncode, 0, wb.stderr)
            payload = json.loads(wb.stdout)
            self.assertEqual(payload['class'], 'open')
            self.assertIn('1 open · 2 saved', payload['tooltip'])


class StandaloneInstallerTest(unittest.TestCase):
    def test_dry_run_install_and_uninstall(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            data_dir = root / 'share/hyprcards'
            bin_dir = root / 'bin'

            # Dry run leaves filesystem untouched
            actions, _, _ = installer.install(ROOT, data_dir=data_dir, bin_dir=bin_dir, dry_run=True)
            self.assertTrue(actions)
            self.assertFalse(data_dir.exists())
            self.assertFalse((bin_dir / 'hyprcards').exists())

            # Real install copies runtime and symlinks CLI
            installer.install(ROOT, data_dir=data_dir, bin_dir=bin_dir, dry_run=False)
            self.assertTrue((data_dir / 'shell.qml').is_file())
            self.assertTrue((data_dir / 'hyprcards/CardsService.qml').is_file())
            self.assertTrue((data_dir / 'standalone/StandalonePopup.qml').is_file())
            self.assertTrue((data_dir / 'examples/hyprland.lua').is_file())
            self.assertTrue((data_dir / 'examples/waybar.jsonc').is_file())
            self.assertTrue((data_dir / 'bin/hyprcards').is_file())
            link = bin_dir / 'hyprcards'
            self.assertTrue(link.is_symlink())
            self.assertEqual(link.resolve(), (data_dir / 'bin/hyprcards').resolve())

            # CLI path command resolves to the installed runtime root
            out = subprocess.run([str(link), 'path'], capture_output=True, text=True, check=True)
            self.assertEqual(Path(out.stdout.strip()), data_dir)

            # Uninstall cleans up everything
            removed = installer.uninstall(data_dir=data_dir, bin_dir=bin_dir)
            self.assertEqual(len(removed), 2)
            self.assertFalse(data_dir.exists())
            self.assertFalse(link.exists() or link.is_symlink())

    def test_link_mode_points_at_checkout(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            bin_dir = root / 'bin'
            installer.install(ROOT, data_dir=root / 'unused', bin_dir=bin_dir, link_checkout=True)
            link = bin_dir / 'hyprcards'
            self.assertTrue(link.is_symlink())
            self.assertEqual(link.resolve(), (ROOT / 'bin/hyprcards').resolve())


if __name__ == '__main__':
    unittest.main()
