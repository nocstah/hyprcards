# Hyprcards

**Keep a project or a workflow together in one two-sided card.** Hyprcards is
the desktop card panel for [Hyprflip](https://github.com/nocstah/hyprflip) on
Hyprland: create cards, edit their apps, save arrangements and bring them back
on a chosen workspace.

Hyprcards ships from one repository in two ways, both sharing the same
host-agnostic `hyprcards/` QML module:

- **Standalone on any Hyprland desktop** (`standalone/` + `bin/hyprcards`): a
  floating Quickshell layer-shell popup you summon from a keybind, terminal, or
  Waybar, with no dependency on Omarchy.
- **OmaCards on Omarchy** (`omarchy/` + `manifest.json`): the native Omarchy
  bar plugin (`io.github.nocstah.omacards`), built on `hyprcards/` and bound
  live to Omarchy's theme, font and shell controls.

A card has a **Front** and a **Back** (and up to four faces on recent Hyprflip
builds), with up to five real app windows on each side. Flip it to reveal the
other side in the same desktop space. Your apps stay running, and the card
remembers which app you were using on each side. Temporarily **Unfold** it when
you need to see both sides at once, then fold it back when you are done. On
native dwindle and floating cards, unfolded faces receive unequal space when
their apps need it; your saved pane layouts stay intact.

## What could you use it for?

| Card | Front | Back | Where it opens |
| --- | --- | --- | --- |
| Project | Editor and terminal | Browser preview | Workspace 2 |
| Comms | Gmail | WhatsApp and Telegram | Workspace 3 |
| Research | Document reader | Notes and a browser | Your current workspace |

These are examples, not presets or required apps. Build a card from the windows
you already use. Give each project its own saved arrangement and workspace, or
keep a floating communications card that you can move and resize as one unit.

![Hyprflip demonstrating a two-sided card](https://raw.githubusercontent.com/nocstah/hyprflip/22db6eb9bff869ed5614976757bc76eb191ec165/media/dwindle-preview.gif)

[Watch the full desktop demo](https://github.com/nocstah/hyprflip/blob/22db6eb9bff869ed5614976757bc76eb191ec165/media/dwindle-demo.mp4).
The footage uses sample windows on native dwindle with the Hyprflip core alone.
Hyprcards adds the desktop controls below.

![Hyprcards editor with sample app names](media/editor.png)

The screenshot uses synthetic example content. Standalone Hyprcards follows your
system light/dark preference and Hyprland accent (or `~/.config/hyprcards/config.json`);
OmaCards follows your current Omarchy theme and font.

## Your first card

After [installing Hyprflip and Hyprcards](#install):

1. Open the apps you want to use, then focus the app for the front, such as Gmail.
2. Open Hyprcards (`hyprcards toggle`, your Waybar button, or the OmaCards bar
   icon), choose **Create a new card**, then **Choose app for back…** and select
   WhatsApp. The apps are grouped automatically.
3. Open **Edit** to add Telegram to the back. Apps can come from this workspace
   or another one; you can arrange them beside each other or stack them vertically.
4. Save the arrangement as **Comms**. Under **Manage → Workspace… → Always use
   a workspace…**, choose `3` if that is where you want it to open every time.
5. Next time, select **Comms** from the saved-card library. Hyprcards goes to the
   existing card or uses Hyprflip to restore the arrangement and launch missing
   apps that have a supported launcher.

Saved cards remember their app assignments, pane layouts, floating mode and
workspace destination. They do not back up application data or unsaved documents;
each app controls its own documents, browser tabs and login state.

## What it does

- **Cards:** flip, unfold/fold, save, or create an arrangement. Search your saved
  cards and select one to open it here or go to its existing workspace.
- **Edit:** see Front and Back, add apps from this or another workspace, replace
  or remove any pane, move it across sides, reorder panes, and switch between
  beside/stacked layouts. Removed apps remain open.
- **Templates from OmaRelay:** with OmaRelay installed, the library also lists
  the card templates of the space in Herdr and applies one after asking.
- **Saved arrangements:** rename, duplicate, delete, deliberately update the
  saved layout, choose a destination workspace, or reopen missing apps through
  the same Hyprflip workflows.
- **Floating cards:** float or tile the whole arrangement, then move and resize
  all of its apps together.
- **Card fullscreen:** fill the screen with every app of a dwindle or floating
  card. Apps are not told they are fullscreen, so browsers keep their toolbars.
- **Settings:** Classic tabs or an experimental card frame, Desktop or Compact
  spacing, an optional accent ring in your theme's color, whether card keys
  also work from a window beside a card, whether movement keys move whole cards,
  motion, and editable keyboard shortcuts with conflict checks and per-action
  defaults.
- **Motion:** seven transitions, individual previews, speed presets and exact
  duration. Dissolve and Portal are experimental. Settings apply to all cards.
- **Keyboard:** arrows or h/j/k/l move between controls, Tab reaches every
  control, Enter or Space activates, and Escape clears a search, goes back or
  cancels. In the edit page, Ctrl+Up/Down moves the selected app and Delete
  removes it. The footer shows the current Edit and Saved-card shortcuts.

Hyprcards runs in Quickshell. It does not replace the compositor plugin,
maintain a second card database, or start a background Python daemon.

## Appearance, spacing and dragging

With the pinned Hyprflip core and helper below, Settings offers **Classic tabs**
or **Card frame** (experimental), plus **Desktop** or **Compact** app spacing
(12 logical pixels) between apps. Choices apply to existing cards and survive
configuration reloads and restarts.

Turn on **Accent ring** to draw a ring in your theme's accent color around every
card, so you can tell card windows from ordinary ones at a glance. The ring
follows theme changes (Hyprland's active border color or `config.json` in
standalone; Omarchy's live theme in OmaCards). The focused card's ring is fully
opaque and other cards' rings are quieter. The ring needs a Hyprflip build that
includes it; until then the choice stays hidden.

Select a card and choose **Fullscreen** to fill the screen with all of its
visible apps; **Leave fullscreen** or **Super+Ctrl+Alt+Return** returns it to
its tile or floating frame. While fullscreen you can still flip, unfold, change
layouts, and add, replace or remove apps; ungrouping and reopening missing apps
wait until you leave. **Settings → Fullscreen divider** sets the line between
the apps: **Off** lets them touch, or 1–4 px in your accent color. Both need a
Hyprflip build with card fullscreen; until then they stay hidden.

Cards support **five apps per side**, subject to the apps' minimum sizes. Hold
Super and drag an outside window onto the **Drop to add to Front/Back** target
to add it to that face. The highlighted slot previews the placement; Escape or
dropping elsewhere cancels the add. When unfolded, either face can receive the
app. Native one-app pairs need a multi-app container first.

These controls detect backend capabilities. Install the exact pinned revision
below, including its matching core and helper, to enable these features.
Updating the panel alone does not update the compositor library.

## Requirements

This is the **0.2.0-rc.39 preview**. It needs **Hyprflip 0.3.0-rc.23 or later**
and was tested with Hyprflip 0.3.0-rc.31.

- **Standalone Hyprland:** Hyprland (dwindle layout) + Quickshell (0.3+) + Python 3.
- **Omarchy (OmaCards plugin):** Omarchy 4's stock Quickshell bar; tested with 4.0.4.
- Hyprflip 0.3.0-rc.23 or later; the panel installs the tested commit
  **`3bc9b3cd083485d75561b22d5648ad5be85a787f`**,
  including its JSON helper (protocol 1), Python 3 and GLib.

### Install Hyprflip from the panel

Open Hyprcards (or Cards in the Omarchy bar). If Hyprflip is missing, outdated
or not loaded, the panel shows **Install Hyprflip** or **Update Hyprflip**. It
fetches the exact commit below into `~/.local/share/hyprcards/hyprflip`
(`~/.local/share/omacards/hyprflip` in OmaCards), verifies it, and runs
Hyprflip's `scripts/bootstrap.py`, which checks the prerequisites, builds,
self-tests and installs the core and helper. Each step appears in the panel.

A new setup also installs Hyprflip's movement shortcuts (Hyprflip 0.3.0-rc.23
or later): **Super+Shift+arrows** and **Super+Shift+1…0**
(**Super+Shift+Alt+1…0** without following) then move every app in a card
together, and windows in no card move as before. They take over your existing
bindings for those keys. Turn them off in **Settings → Move whole cards with
Hyprland's keys** (or **Omarchy's keys** in OmaCards); turning them off removes
them from your Hyprland configuration and keeps a copy you edited in a backup.
An install from before them asks once on the Cards page, from Hyprflip
0.3.0-rc.23 on. Updates never switch them on, so your choice stays.

When Hyprflip's bootstrap reports missing build packages, the panel shows the
exact command to copy and run. On Omarchy, OmaCards also offers **Install build
tools**, which opens Omarchy's floating terminal running `omarchy-pkg-add
<packages>` for Hyprflip's known build packages (`cmake`, `ninja`, `pkgconf`,
`gcc`, `binutils`, `git`, `python`, `lua`, `lua54`, `libglvnd`), watches with
`pacman -Q`, and finishes installing Hyprflip once they are in. Neither
Hyprcards nor OmaCards ever runs sudo itself. Open dwindle and floating cards
stay open through updates.
The panel offers an update only when the release an install recorded is older
than 0.3.0-rc.23, so a newer Hyprflip is never replaced by the tested one.
Installs from Hyprflip releases that record only a commit count as current
when that commit is the one below. The manual steps below remain available.

### Install the pinned Hyprflip dependency by hand

This Hyprcards revision was tested with Hyprflip commit
[`3bc9b3cd083485d75561b22d5648ad5be85a787f`](https://github.com/nocstah/hyprflip/tree/3bc9b3cd083485d75561b22d5648ad5be85a787f).
Use this exact revision for both the compositor components and the helper that
Hyprcards executes.

Create a separate checkout and verify its revision:

```sh
git clone --no-checkout https://github.com/nocstah/hyprflip.git hyprflip-cards &&
git -C hyprflip-cards checkout --detach 3bc9b3cd083485d75561b22d5648ad5be85a787f &&
test "$(git -C hyprflip-cards rev-parse HEAD)" = 3bc9b3cd083485d75561b22d5648ad5be85a787f
```

For a first installation on **dwindle**, run the block below from the directory
containing `hyprflip-cards`. It verifies the revision, builds and installs the
core, then installs the shared helper. Dependencies and alternative installation
methods are in [the installation guide at that same commit](https://github.com/nocstah/hyprflip/blob/3bc9b3cd083485d75561b22d5648ad5be85a787f/docs/INSTALL.md).

Open cards stay open through an update. Cards left from the retired hy3
provider need ungrouping first; the guide explains how.
Installing Hyprcards itself does not replace compositor libraries.

```sh
(
  set -eu
  cd hyprflip-cards
  test "$(git rev-parse HEAD)" = 3bc9b3cd083485d75561b22d5648ad5be85a787f
  test -z "$(git status --porcelain --untracked-files=all)"
  make test
  python3 scripts/install.py --dry-run
  python3 scripts/install.py
  python3 scripts/install-setup.py --dry-run
  python3 scripts/install-setup.py
)
```

For basic pairs without multi-app controls, add `--backend-only` to both
`install-setup.py` commands.
This installs the helper and persistent motion preferences without rebinding
container shortcuts. The installer backs up replaced files and checks that
existing cards survive the configuration reload. The installed entry point is
`~/.local/lib/hyprflip/control.py`; it comes from this verified checkout.

## Install

### Standalone Hyprland (no Omarchy required)

Clone this repository and run the standalone installer:

```sh
git clone https://github.com/nocstah/hyprcards.git
python3 hyprcards/scripts/install.py
```

This installs the `hyprcards/` module and `standalone/` Quickshell popup into
`~/.local/share/hyprcards` and links `~/.local/bin/hyprcards`. Use `--link` to
link directly to a development checkout, or `--uninstall` to remove it.

Run it from a terminal, keybind, or Waybar:

```sh
hyprcards daemon             # optional: start background popup host at login
hyprcards toggle             # toggle the popup (auto-starts daemon if needed)
hyprcards open cards
hyprcards open edit
hyprcards open library
hyprcards open settings
hyprcards open motion
hyprcards open shortcuts
hyprcards status
hyprcards waybar             # Waybar return-type:json output
```

Ready-to-paste snippets are included in [examples/hyprland.conf](examples/hyprland.conf),
[examples/waybar.jsonc](examples/waybar.jsonc), and [examples/config.json](examples/config.json).
Customize theme (`"auto"`, `"dark"`, `"light"`), accent (`"hyprland"` or `#RRGGBB`),
popup position (`"top-right"`, `"top-center"`, `"center"`, etc.), font, scale,
and corner radius in `~/.config/hyprcards/config.json` (live-reloaded on save).

### Omarchy (OmaCards bar plugin)

After installing the Hyprflip helper above (or install Hyprflip from the panel):

```sh
omarchy plugin add https://github.com/nocstah/hyprcards.git --enable --yes
```

`--yes` accepts Omarchy's plugin-installation prompt. The installer clones the
repository to `~/.config/omarchy/plugins/io.github.nocstah.omacards/` and adds
the bar icon. Existing `omacards.git` installations keep updating in place:

```sh
omarchy plugin update io.github.nocstah.omacards
```

Dependency updates are explicit: when a newer release changes the Hyprflip pin,
install its documented immutable revision before updating the panel. If an
update leaves old controls visible, close the panel and run
`omarchy restart shell` on an unlocked desktop to clear its cached QML.

With the updated helper on Omarchy, **Super+Ctrl+Alt+C** opens Edit and
**Super+Ctrl+Alt+L** opens the library. If OmaCards is disabled or unavailable,
those shortcuts use the original native menus. **O** keeps guided creation and
fold/unfold, **Tab** changes face (**F** up to Hyprflip 0.3.0-rc.19), and
**Space** keeps hold-to-peek. Super+J is unchanged.

You can also open the Omarchy panel from a terminal:

```sh
omarchy-shell omacards open cards
omarchy-shell omacards open edit
omarchy-shell omacards open library
omarchy-shell omacards open settings
omarchy-shell omacards open motion
omarchy-shell omacards open shortcuts
```

## Architecture

- **`hyprcards/`**: Host-agnostic Quickshell QML module (`CardsService`,
  `CardsContent`, `ShortcutsContent`, interaction wrappers, `DefaultTheme`,
  `install_hyprflip.py`). Zero imports of `qs.Ui`, `qs.Commons`, or Omarchy
  commands.
- **`standalone/` + `shell.qml` + `bin/hyprcards`**: Standalone Hyprland layer-shell popup
  (`StandalonePopup`, `StandaloneTheme`, `StandaloneKit`, `StandaloneService`,
  root `shell.qml`) and CLI / Waybar controller.
- **`omarchy/` + `manifest.json`**: Thin native Omarchy bar plugin adapter
  (`OmarchyTheme`, `OmarchyKit`, `Service`, `BarWidget`, `Panel`) keeping
  `io.github.nocstah.omacards` and the `omacards` IPC target intact.

## Use and recovery

Focus an app before opening the panel to select its card. If it is ungrouped,
**Create a new card** names that app as the front. Choose **Choose app for back…**
and select another open app. Floating apps are resized to fit automatically;
you do not need to arrange them first or confirm a separate tiling step.
Saved cards appear separately above creation; you can open them without creating
anything. If several cards share a workspace, choose one from the list. In Edit,
choosing an app on a hidden face shows that face and selects the app, and each
hidden face offers **Show** for itself. With a Hyprflip older than 0.3.0-rc.19,
a third or fourth face's apps wait for **Show and edit**, which turns the card
before offering edits.

In Edit, select a visible app to reveal its pane actions. **Manage saved** offers
Update when the running card can be saved. Ordinary live edits leave the saved
definition unchanged. Opening an already open card goes to it; it does not
launch a duplicate. Cancellation leaves launched apps open and uses Hyprflip's
existing partial-operation recovery.

A card another program keeps, such as OmaRelay's, says **Managed by OmaRelay**
in Cards and in Edit (Hyprflip 0.3.0-rc.27 or later marks it). Every action
still works. Before an edit that program would undo or keep, the panel says
what it does: Ungroup's confirmation says OmaRelay builds the card again on the
next visit to its space, and Remove and Fullscreen say what OmaRelay saves.

If a window closes or moves while choosing, the operation stops with a refresh
message. Keep the original native menu available explicitly:

```sh
python3 ~/.local/lib/hyprflip/setup.py --legacy --cards
hyprcards status
omarchy-shell omacards status
```

Motion, appearance, spacing, accent ring and fullscreen divider preferences are
stored with Hyprflip, in `$XDG_STATE_HOME/hyprflip` (normally
`~/.local/state/hyprflip`), alongside the existing saved-card library. Removing
or disabling Hyprcards / OmaCards leaves your apps, saved cards, shortcuts and
Hyprflip components intact:

```sh
# Standalone
python3 scripts/install.py --uninstall

# Omarchy
omarchy plugin disable io.github.nocstah.omacards
omarchy plugin remove io.github.nocstah.omacards
```

No compositor restart is needed for this QML interface.

## Development and checks

See [the protocol](https://github.com/nocstah/hyprflip/blob/3bc9b3cd083485d75561b22d5648ad5be85a787f/docs/PANEL_API.md).
The workflow backend belongs to Hyprflip; do not copy it into this project.

For local Omarchy development, pass the absolute path to this Git checkout to
`omarchy plugin add /absolute/path/to/hyprcards --enable --yes`. For standalone
development, run `python3 scripts/install.py --link` or invoke `bin/hyprcards`
directly from the checkout.

```sh
omarchy plugin validate .
python3 tests/pin_check.py
python3 tests/installer_test.py
python3 tests/cli_test.py
python3 tests/behavior_test.py
python3 tests/release_tool_test.py
python3 tests/render.py
python3 tests/render-standalone.py
python3 tests/run-native.py /tmp/oc-demo/session.json \
  --backend /path/to/hyprflip/scripts/control.py --dwindle
```

`tests/render-standalone.py` runs `quickshell` offscreen with **only**
`hyprcards/` and `standalone/` staged (zero Omarchy shell libraries present),
verifying full Omarchy independence. `tests/render.py` and `tests/behavior_test.py`
test the Omarchy adapter against `/usr/share/omarchy/shell/`.

The native check requires Hyprflip's disposable three-window session:
`python3 tests/nested_session.py --directory /tmp/oc-demo --native-cards` from its
checkout. On an NVIDIA GPU, also pass `--aquamarine` with a patched Aquamarine
build, as Hyprflip's `TESTING.md` explains under "Nested sessions on NVIDIA";
without it the headless test output stays 0×0 and the runner stops with that
message. The runner rejects a live desktop connection, creates a headless
test output, and tests popup focus, flip/unfold, structured save/edit, motion,
direct saved-card activation, choosing an app on a hidden face, reordering,
and Ungroup keeping the apps open. It leaves the session with the saved card
rebuilt, so it can run again. Rendering uses synthetic fixture data, and
`tests/fake-omarelay.py` answers its template captures from `tests/templates/`.
The test runners set `OMACARDS_OMARELAY` / `HYPRCARDS_OMARELAY` to a missing
path otherwise, so no check reaches this computer's OmaRelay.

`python3 tests/navigation-native.py <session.json> --hyprflip <checkout>`
checks the movement-shortcut offer and Settings switch in such a session.

### Pins and releases

`python3 tools/release.py pin v0.3.0-rc.31 --note "What it brings."` moves
every place that names the tested Hyprflip to that tag: the commit in
`hyprcards/CardsService.qml` and this README, the release it was tested with,
the installer fixtures, and a changelog entry under Unreleased. It looks the
tag's commit up on GitHub, or takes `--commit`. `--minimum <release>` also
raises the oldest Hyprflip the panel accepts. It runs `tests/pin_check.py`,
`tests/installer_test.py`, `tests/cli_test.py`, `tests/render.py`, and
`tests/render-standalone.py` (`--no-render` skips the last two), then commits.

`python3 tools/release.py release 0.2.0-rc.38` turns Unreleased into the
version's heading, names the version here and in `manifest.json`, checks the
pin, installer, CLI, behavioral tests and `omarchy plugin validate .`, then
commits. Both refuse while tracked files have changes, put every file back when
a check fails, and push nothing. `--dry-run` shows the changes, and
`--trailer "Co-Authored-By: …"` adds a trailer to the commit.

MIT licensed. Built on Hyprflip and Quickshell (with a native Omarchy shell adapter).

## Floating cards, shortcuts and destinations

**Float card** turns the whole arrangement into one movable, resizable card.
Drag or resize any visible app with your normal desktop mouse shortcuts.
**Tile card** returns it to the layout. Guided creation keeps a floating front
app floating and fits the selected back apps into its frame.

Choose **Settings → Keyboard shortcuts**, select an action, then Record shortcut.
Press a combination containing Super, Ctrl or Alt and choose Save shortcut.
Conflicts identify the existing action; they are never silently replaced.
Use default restores one action's default. Recording temporarily inhibits normal
desktop shortcuts, then releases them on completion or closing the panel.
Bindings and motion preferences survive configuration reloads and restarts.

Under a saved card, choose **Manage → Workspace… → Always use a workspace…**.
Enter `3` to make Comms always open on workspace 3. If that card is already open,
opening it moves it to 3. Current workspace removes the fixed destination.
No second card database is created; updating a saved arrangement preserves its
destination. Saved floating mode is restored, while exact screen coordinates
are chosen by the current desktop layout.

## Templates from OmaRelay

OmaRelay is optional. When it is installed, **Super+Ctrl+Alt+L** (Open saved
cards) lists, after your saved cards, the card templates of the space in focus
in Herdr, under **Templates for** the space's name. One search covers both. Each
template says whether the space uses it, whether it is built in or yours,
whether new spaces start from it, and the apps on each face. Choosing one asks
first, because it replaces the space's card and its edits and cannot be undone:
**Keep card** has the focus, so Enter twice keeps the card. **Replace** closes
the panel, and OmaRelay's own notification says how it went. If OmaRelay never
answers, the panel comes back and says to look at the card before trying again.
Edit templates in Inapse Spaces' settings: **Spaces → Templates**.

Hyprcards finds OmaRelay at `$HYPRCARDS_OMARELAY` or `$OMACARDS_OMARELAY` when
set, otherwise at `$XDG_DATA_HOME/omarelay/current/scripts/ovis.py`
(`~/.local/share/…` without `XDG_DATA_HOME`), and runs only these two command
lines, the list once each time the library opens and the apply after you choose
**Replace**:

```sh
python3 <ovis.py> workspace-browsers cards template list --space here --json
python3 <ovis.py> workspace-browsers cards template apply <template id> --space <space id> --token <token> --json --notify
```

The apply carries the ids and the token from that list, never a name. The
templates are OmaRelay's: Hyprcards keeps no copy and stores nothing, so there
is still no second card database, and it never logs what OmaRelay says, only an
exit status. Without OmaRelay, or with one that does not offer "library
contract 1", the section is absent and the panel is as before. Hyprflip's own
menu, which opens when no panel answers, has no templates.
OmaRelay documents the contract in its `docs/workspace-browsers.md`, under
"Templates in OmaCards".
