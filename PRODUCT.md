# Hyprcards (and the OmaCards plugin)

Hyprcards is the desktop card interface for Hyprflip on Hyprland. People use it
to find saved cards, switch between app arrangements, edit their panes, and
choose motion and keyboard shortcuts. Hyprflip owns windows and saved
definitions; Hyprcards is a host-agnostic Quickshell UI module and standalone
popup built on Hyprflip's shared Python workflows, and **OmaCards** is its
native Omarchy shell bar plugin adapter.

Two first-class surfaces share the `hyprcards/` module:
- **Standalone Hyprcards (`standalone/` + `bin/hyprcards`):** a floating
  Wayland layer-shell popup for any Hyprland desktop (Waybar, keybinds, or CLI),
  with zero dependency on Omarchy. It follows system dark/light preference and
  optional Hyprland accent color or `~/.config/hyprcards/config.json`.
- **OmaCards (`omarchy/` + root `manifest.json`):** a compact native Omarchy bar
  popup (`io.github.nocstah.omacards`) using Omarchy's live palette, fonts,
  controls and focus behavior. Native desktop consistency and completing the
  workflow matter more than decorative branding.

There are two faces by default (up to four when supported by Hyprflip), one to
five apps per face, tiled on dwindle or floating. Native pairs can be flipped;
multi-app editing and saved arrangements require containers. Live edits never
silently overwrite saved definitions. Removing an app from a card keeps the app
open. Open saved cards directly, asking only when an app or launcher is
ambiguous.

Hyprflip owns saved definitions. Card templates are OmaRelay's: the library
lists the ones for the space in Herdr after the saved cards, and applies one
through OmaRelay. Picking a template is the one exception to opening directly:
it asks once, because it replaces a space's card and its edits with no undo.
Without OmaRelay the library is as it was.

Card actions have explicit targets. Looking at a hidden face does not turn it;
Show and edit explicitly activates it. Cancel should leave opened apps usable.
Motion preferences apply to all cards and honor Hyprland's animation setting.

Settings groups Motion and Keyboard shortcuts. The shortcut list shows active
bindings; choosing an editable action opens and focuses its inline editor.
People can record a combination, review conflicts, or choose that action's
default, then save the change. Conflicting desktop actions are never silently
replaced. Recording temporarily captures desktop shortcuts and releases them
when recording ends or the panel closes. Failed saves keep the draft available
for correction or retry. The Cards footer reflects the current Edit and Saved
cards bindings.

When the backend supports floating cards, Float card makes the arrangement
movable and resizable as one card; Tile card returns it to the desktop layout.
A saved card's Manage workflow can keep opening on the current workspace or
always use a chosen workspace. These choices use Hyprflip's existing workflows
and saved library, alongside the existing card questions and feedback.

This version excludes arbitrary nested groups, automatic login restoration, live
thumbnails, cloud accounts and per-card animation rules.

Brand architecture: **Hyprcards** (shared module + standalone Hyprland UI) and
**OmaCards** (native Omarchy bar plugin built on Hyprcards), both powered by
**Hyprflip**. Neither name implies affiliation with Hyprland or Omarchy.
