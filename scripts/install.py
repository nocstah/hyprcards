#!/usr/bin/env python3
"""Install or uninstall standalone Hyprcards for Hyprland (no Omarchy required).

Copies `hyprcards/`, `standalone/`, `bin/hyprcards` and `examples/` into
`$XDG_DATA_HOME/hyprcards` (default `~/.local/share/hyprcards`) and links
`~/.local/bin/hyprcards` to the installed CLI. Pass `--link` to point the
CLI directly at this checkout for development.
"""
import argparse
import os
from pathlib import Path
import shutil
import sys

ROOT = Path(__file__).resolve().parents[1]
RUNTIME_DIRS = ('hyprcards', 'standalone', 'examples')


def default_paths(env=None):
    env = os.environ if env is None else env
    home = Path(env.get('HOME') or Path.home())
    data_home = Path(env.get('XDG_DATA_HOME') or home / '.local/share')
    return data_home / 'hyprcards', home / '.local/bin'


def copy_runtime(source_root, data_dir, dry_run=False):
    actions = []
    if data_dir.exists() or data_dir.is_symlink():
        actions.append(f'replace {data_dir}')
    else:
        actions.append(f'create {data_dir}')
    if not dry_run:
        if data_dir.is_symlink() or data_dir.is_file():
            data_dir.unlink()
        elif data_dir.exists():
            shutil.rmtree(data_dir)
        data_dir.mkdir(parents=True, exist_ok=True)
        for name in RUNTIME_DIRS:
            shutil.copytree(source_root / name, data_dir / name, ignore=shutil.ignore_patterns('__pycache__', '*.pyc'))
        shutil.copy2(source_root / 'shell.qml', data_dir / 'shell.qml')
        (data_dir / 'bin').mkdir(exist_ok=True)
        cli_dst = data_dir / 'bin/hyprcards'
        shutil.copy2(source_root / 'bin/hyprcards', cli_dst)
        cli_dst.chmod(0o755)
    return actions


def link_cli(target, bin_dir, dry_run=False):
    link = bin_dir / 'hyprcards'
    action = f'link {link} -> {target}'
    if not dry_run:
        bin_dir.mkdir(parents=True, exist_ok=True)
        if link.exists() or link.is_symlink():
            link.unlink()
        link.symlink_to(target)
    return action


def install(source_root=ROOT, data_dir=None, bin_dir=None, link_checkout=False, dry_run=False, env=None):
    default_data, default_bin = default_paths(env)
    data_dir = Path(data_dir).expanduser() if data_dir else default_data
    bin_dir = Path(bin_dir).expanduser() if bin_dir else default_bin
    actions = []
    if link_checkout:
        cli_target = (source_root / 'bin/hyprcards').resolve()
        actions.append(link_cli(cli_target, bin_dir, dry_run=dry_run))
    else:
        actions.extend(copy_runtime(source_root, data_dir, dry_run=dry_run))
        actions.append(link_cli(data_dir / 'bin/hyprcards', bin_dir, dry_run=dry_run))
    return actions, data_dir, bin_dir


def uninstall(data_dir=None, bin_dir=None, dry_run=False, env=None):
    default_data, default_bin = default_paths(env)
    data_dir = Path(data_dir).expanduser() if data_dir else default_data
    bin_dir = Path(bin_dir).expanduser() if bin_dir else default_bin
    actions = []
    link = bin_dir / 'hyprcards'
    if link.exists() or link.is_symlink():
        actions.append(f'remove {link}')
        if not dry_run:
            link.unlink()
    if data_dir.exists() or data_dir.is_symlink():
        actions.append(f'remove {data_dir}')
        if not dry_run:
            if data_dir.is_symlink() or data_dir.is_file():
                data_dir.unlink()
            else:
                shutil.rmtree(data_dir)
    return actions


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--data-dir', help='override install directory (default: ~/.local/share/hyprcards)')
    parser.add_argument('--bin-dir', help='override CLI symlink directory (default: ~/.local/bin)')
    parser.add_argument('--link', action='store_true', help='link ~/.local/bin/hyprcards directly to this checkout')
    parser.add_argument('--uninstall', action='store_true', help='remove installed standalone Hyprcards files')
    parser.add_argument('--dry-run', action='store_true', help='show actions without changing files')
    args = parser.parse_args(argv)

    if args.uninstall:
        actions = uninstall(data_dir=args.data_dir, bin_dir=args.bin_dir, dry_run=args.dry_run)
        if not actions:
            print('Nothing to uninstall.')
        else:
            for a in actions:
                print(('(dry-run) ' if args.dry_run else '') + a)
        return 0

    actions, data_dir, bin_dir = install(
        source_root=ROOT,
        data_dir=args.data_dir,
        bin_dir=args.bin_dir,
        link_checkout=args.link,
        dry_run=args.dry_run,
    )
    for a in actions:
        print(('(dry-run) ' if args.dry_run else '') + a)

    if not args.dry_run:
        missing = [tool for tool in ('quickshell', 'python3') if not shutil.which(tool)]
        if missing:
            print(f'Warning: missing runtime prerequisite(s) in PATH: {", ".join(missing)}', file=sys.stderr)
        print('\nNext steps for Hyprland:')
        print('  1. Ensure ~/.local/bin is in your PATH.')
        print('  2. Add the startup hook and keybinds from examples/hyprland.lua to ~/.config/hypr/hyprland.lua.')
        print('  3. Optional: add the Waybar snippet from examples/waybar.jsonc.')
        print('  4. Optional: customize theme/placement in ~/.config/hyprcards/config.json (see examples/config.json).')
        print('  5. Run `hyprcards open cards` to launch and install/connect to Hyprflip.')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
