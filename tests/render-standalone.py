#!/usr/bin/env python3
"""Offscreen render and behavioral check for standalone Hyprcards with ZERO Omarchy libraries."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

project = Path(__file__).resolve().parents[1]
captures = project / '.impeccable/review'
captures.mkdir(parents=True, exist_ok=True)

with tempfile.TemporaryDirectory(prefix='hyprcards-standalone-') as directory:
    root = Path(directory)
    for name in ('runtime', 'config', 'cache'):
        (root / name).mkdir(mode=0o700)
    # Deliberately stage ONLY hyprcards/ and standalone/ — NO /usr/share/omarchy/shell symlinks.
    shutil.copytree(project / 'hyprcards', root / 'hyprcards')
    shutil.copytree(project / 'standalone', root / 'standalone')
    shutil.copy2(project / 'tests/render-standalone.qml', root / 'shell.qml')
    env = os.environ | dict(
        XDG_RUNTIME_DIR=str(root / 'runtime'),
        XDG_CONFIG_HOME=str(root / 'config'),
        XDG_CACHE_HOME=str(root / 'cache'),
        QT_QPA_PLATFORM='offscreen',
        QT_QPA_PLATFORMTHEME='',
        QT_QUICK_BACKEND='software',
        LIBGL_ALWAYS_SOFTWARE='1',
        HYPRCARDS_FIXTURE=str(project / 'tests/fixture.json'),
        HYPRCARDS_CAPTURE_DIR=str(captures),
        HYPRCARDS_BACKEND=str(project / 'tests/fake-helper.py'),
        HYPRCARDS_INSTALLER=str(project / 'tests/fake-installer.py'),
        HYPRCARDS_OMARELAY=str(root / 'no-omarelay/ovis.py'),
        HYPRCARDS_CONFIG=str(root / 'config/hyprcards/config.json'),
    )
    env.pop('WAYLAND_DISPLAY', None)
    env.pop('DISPLAY', None)
    env.pop('HYPRLAND_INSTANCE_SIGNATURE', None)
    result = subprocess.run(['quickshell', '-p', str(root), '--no-color'], env=env,
                            capture_output=True, text=True, timeout=180)
    log = result.stdout + result.stderr
    (project / 'tests/render-standalone-result.log').write_text(log)
    allowed = ('Unable to find hyprland socket', 'No PanelWindow backend loaded')
    unexpected = [line for line in log.splitlines()
                  if ('ERROR' in line or 'WARN scene' in line or 'FAIL:' in line)
                  and not any(a in line for a in allowed)]
    assert not unexpected, '\n'.join(unexpected)
    assert result.returncode == 0 and 'HYPRCARDS_STANDALONE_CAPTURE_OK' in log, log
    checked = {line.split('HYPRCARDS_CHECKED ')[1].strip() for line in log.splitlines() if 'HYPRCARDS_CHECKED ' in line}
    assert checked == {'cards-dark', 'cards-light', 'settings-dark', 'install-progress', 'custom-config', 'shortcuts-dark'}, log

    # Also boot the real root shell.qml via quickshell -p <root> and verify IPC status responds cleanly
    # (catches any Quickshell config-root / qs-blackhole import escape regressions).
    real_root = Path(directory) / 'real-shell'
    real_root.mkdir()
    shutil.copy2(project / 'shell.qml', real_root / 'shell.qml')
    shutil.copytree(project / 'hyprcards', real_root / 'hyprcards')
    shutil.copytree(project / 'standalone', real_root / 'standalone')
    proc = subprocess.Popen(['quickshell', '-p', str(real_root), '--no-color'], env=env,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    try:
        import json, time
        status_out = ''
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline:
            if proc.poll() is not None:
                break
            ipc = subprocess.run(['quickshell', 'ipc', '-p', str(real_root), 'call', 'hyprcards', 'status'],
                                 env=env, capture_output=True, text=True, timeout=5)
            if ipc.returncode == 0 and ipc.stdout.strip():
                status_out = ipc.stdout.strip()
                break
            time.sleep(0.1)
        assert status_out, 'Real shell.qml failed to answer IPC status:\n' + (proc.stdout.read() if proc.poll() is not None else '')
        parsed = json.loads(status_out)
        assert parsed.get('running') is True, parsed
    finally:
        proc.terminate()
        try:
            real_log, _ = proc.communicate(timeout=5)
        except subprocess.TimeoutExpired:
            proc.kill()
            real_log, _ = proc.communicate()
    real_unexpected = [line for line in real_log.splitlines()
                       if ('ERROR' in line or 'WARN scene' in line or 'qs-blackhole' in line)
                       and not any(a in line for a in allowed)]
    assert not real_unexpected, 'Real shell.qml errors:\n' + '\n'.join(real_unexpected)
    print('Standalone Hyprcards render and real shell.qml IPC checks passed:', captures)
