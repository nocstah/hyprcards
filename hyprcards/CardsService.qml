import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Host-agnostic Hyprcards service: owns snapshots, Hyprflip JSON protocol 1
// operations, Hyprland event refreshes, installer progress and optional
// OmaRelay template lookups. Host adapters (Omarchy, Standalone) extend this
// component to wire theme accent sync, package installation and IPC.
Scope {
    id: root
    property string appName: "Hyprcards"
    property string logTag: "hyprcards"
    property string desktopName: "Hyprland"
    property bool canInstallPackages: false
    property var packageInstaller: null
    // Optional override for tests or host adapters when a failure cannot reopen the panel.
    property var errorNotifier: null
    property string missingNoticeText: canInstallPackages
        ? "Hyprflip is not installed. Install it here; if build tools are missing, " + appName + " opens a terminal to install them."
        : "Hyprflip is not installed. Install it here; if build tools are missing, " + appName + " lists the packages to install."
    property string installingHintText: "You can close this panel. Installing continues in the background."

    readonly property string backend: Quickshell.env("HYPRCARDS_BACKEND")
        || Quickshell.env("OMACARDS_BACKEND")
        || (Quickshell.env("HOME") + "/.local/lib/hyprflip/control.py")
    // The Hyprflip commit Install and Update fetch: the one this Hyprcards
    // version is built and tested against. Keep it equal to the pin in README.md.
    readonly property string hyprflipPin: "e4882d69bdccf9e514c27c0131991af665989b3b"
    // The oldest Hyprflip release this panel works with. An install recording
    // this release or a later one is compatible; currency also checks the exact
    // pin or monotonic feature_revision + cover_only_guard capability so two
    // different builds of the same rc cannot mask missing host protection.
    readonly property string hyprflipMinimum: "0.3.0-rc.23"
    readonly property int hyprflipFeatureRevision: 2
    property string hyprflipSource: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/hyprcards/hyprflip"
    readonly property string installer: Quickshell.env("HYPRCARDS_INSTALLER")
        || Quickshell.env("OMACARDS_INSTALLER")
        || Qt.resolvedUrl("install_hyprflip.py").toString().replace(/^file:\/\//, "")
    // ready, missing (no helper answered), outdated (old protocol, or a
    // recorded install older than hyprflipMinimum) or unloaded (core not loaded).
    property string hyprflipState: "ready"
    property var installSteps: []
    property bool installOk: false
    property bool installRescueIncomplete: false
    property var installWarningCodes: []
    // A new setup also installs the movement shortcuts (install_hyprflip.py's
    // navigation event); the finished notice then says where to turn them off.
    property bool installNavigation: false
    // Build packages Hyprflip's bootstrap reported missing. Only these names
    // may be passed to a host package installer.
    readonly property var buildPackages: ["cmake", "ninja", "pkgconf", "gcc", "binutils", "git", "python", "lua", "lua54", "libglvnd"]
    property var missingPackages: []
    property bool awaitingPackages: false
    readonly property bool installing: installProcess.running
    // Preference saves change no window or focus, so the panel stays open with
    // its page in place while the helper writes them. Card operations hand off
    // focus: the panel closes and comes back when they finish.
    readonly property var quietActions: ["transition", "duration", "spacing", "accent", "nearby", "divider", "shortcut", "navigation"]
    property bool quiet: false
    property var snapshot: ({available: false, cards: [], saved: [], capabilities: {}})
    property var context: null
    property var owner: null
    property var pendingOwner: null
    property string pendingPage: "cards"
    property string requestedPage: "cards"
    property string page: "cards"
    property string selectedKey: ""
    property string notice: ""
    property bool failed: false
    property var question: null
    property var opening: null
    property var operation: null
    property bool completed: false
    property bool cancelled: false
    property bool returnToPanel: false
    property bool preserveContext: false
    property bool returning: false
    // An operation error awaiting the post-op snapshot: shown in the panel if
    // it can safely reopen, or delivered as a desktop notification otherwise.
    property string pendingErrorNotice: ""
    property var pendingNotifications: []
    property int notifyTimeout: 5000
    // The panel came back by itself after an edit, rather than being opened.
    property bool resumed: false
    // The last snapshot text, so an unchanged refresh leaves the rows (and focus) alone.
    property string snapshotText: ""
    property bool pendingFreshRefresh: false
    property int snapshotTimeout: 9000
    property bool snapshotTimedOut: false
    property int accentTimeout: 10000
    signal freshOpen()
    // OmaRelay's card templates: optional. With no OmaRelay, or one without library
    // contract 1, templates stays null and the page is as before.
    property string omarelay: Quickshell.env("HYPRCARDS_OMARELAY")
        || Quickshell.env("OMACARDS_OMARELAY")
        || ((Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/omarelay/current/scripts/ovis.py")
    property var templates: null          // the accepted list answer, or null
    property var templateApplying: null   // {name, label} while an apply runs
    property int templatesTimeout: 9000
    readonly property bool readingTemplates: templatesProcess.running
    readonly property bool applyingTemplate: templateApplyProcess.running
    property int templateApplyTimeout: 45000
    readonly property bool busy: operationProcess.running || installProcess.running
    readonly property bool refreshing: snapshotProcess.running
    readonly property var cardsHere: (snapshot.cards || []).filter(c => context && c.workspace === context.workspace)
    readonly property var currentCard: cardsHere.find(c => c.key === selectedKey) || null
    // Host adapters bind this to the active theme's accent (#RRGGBB) so Hyprflip's
    // accent ring follows theme changes. Empty disables automatic syncing.
    property string accentHex: ""
    onAccentHexChanged: if (accentHex) accentSync.restart()

    function colorToHex(color) {
        if (!color) return ""
        return "#" + [color.r, color.g, color.b]
            .map(c => Math.max(0, Math.min(255, Math.round((c || 0) * 255))).toString(16).padStart(2, "0")).join("").toUpperCase()
    }

    // Orders releases such as 0.3.0-rc.13 < 0.3.0-rc.16 < 0.3.0; null if malformed.
    function compareReleases(a, b) {
        const parse = v => { const m = /^(\d+)\.(\d+)\.(\d+)(?:-rc\.(\d+))?$/.exec(v || ""); return m ? [+m[1], +m[2], +m[3], m[4] === undefined ? Infinity : +m[4]] : null }
        const x = parse(a), y = parse(b)
        if (!x || !y) return null
        for (let i = 0; i < 4; i++) if (x[i] !== y[i]) return x[i] < y[i] ? -1 : 1
        return 0
    }
    // Separates compatibility from currency: exact pin or verified monotonic
    // feature_revision + cover_only_guard is current; older builds sharing the
    // same rc string (0.3.0-rc.34) without those capabilities offer an update,
    // while strictly newer releases or hand installs are never downgraded.
    function hyprflipCurrent(data) {
        if (data.installed_commit && data.installed_commit === hyprflipPin) return true
        const caps = data.capabilities || {}
        if (typeof caps.feature_revision === "number" && caps.feature_revision >= hyprflipFeatureRevision && caps.cover_only_guard === true) return true
        if (data.installed_release) {
            const minOrder = compareReleases(data.installed_release, hyprflipMinimum)
            if (minOrder === null || minOrder < 0) return false
            const rcOrder = compareReleases(data.installed_release, "0.3.0-rc.34")
            if (rcOrder !== null && rcOrder > 0) return true
            if (data.installed_commit && data.installed_commit !== hyprflipPin) return false
            return true
        }
        return !data.installed_commit || data.installed_commit === hyprflipPin
    }
    function detachOwner(widget) {
        if (pendingOwner === widget) {
            pendingOwner = null
            returning = false
            if (pendingErrorNotice) {
                const text = pendingErrorNotice
                pendingErrorNotice = ""
                notifyError(text)
            }
        }
        if (owner === widget) owner = null
    }
    function notifyError(message) {
        const text = String(message || "").trim()
        if (!text) return
        if (errorNotifier) {
            errorNotifier(text)
            return
        }
        if (pendingNotifications.length >= 4) return
        pendingNotifications = pendingNotifications.concat([text])
        if (!notifyProcess.running) dispatchNotification()
    }
    function dispatchNotification() {
        if (notifyProcess.running || pendingNotifications.length === 0) return
        const text = pendingNotifications[0]
        pendingNotifications = pendingNotifications.slice(1)
        notifyProcess.command = ["notify-send", "--app-name=" + root.appName, "--", root.appName, text]
        notifyProcess.running = true
        notifyDeadline.restart()
    }
    function prepareOpen(widget) {
        if (owner && owner !== widget) owner.dismiss()
        owner = widget
        if (busy) { requestedPage = "cards"; readTemplates(); widget.reveal(); return }
        pendingOwner = widget
        returning = false
        pendingErrorNotice = ""
        resumed = false
        pendingPage = requestedPage
        requestedPage = "cards"
        notice = ""
        failed = false
        freshOpen()
        readTemplates()
        refresh(false)
    }
    // OmaRelay's templates for the space in Herdr: read once per open, never on the poll. An apply in flight keeps
    // the answer it was picked from, so a panel opened meanwhile can say what is being applied.
    function readTemplates() {
        if (templateApplyProcess.running || templateApplying !== null) return
        templates = null
        if (templatesProcess.running) return
        templatesProcess.command = ["python3", omarelay, "workspace-browsers", "cards", "template", "list", "--space", "here", "--json"]
        templatesProcess.running = true
        templatesDeadline.restart()
    }
    // The last non-empty line of OmaRelay's output, when it is a protocol 1 object; otherwise null.
    function templateAnswer(text) {
        const lines = (text || "").split("\n").filter(line => line.trim() !== "")
        if (!lines.length) return null
        try {
            const answer = JSON.parse(lines[lines.length - 1])
            return answer && typeof answer === "object" && !Array.isArray(answer) && answer.protocol === 1 ? answer : null
        } catch (error) {
            return null
        }
    }
    // A protocol code for the one log line written: never anything else from OmaRelay's output.
    function templateCode(answer) {
        return answer && typeof answer.code === "string" && /^[a-z_]{1,40}$/.test(answer.code) ? " " + answer.code : ""
    }
    // Only ids and a token go on an apply's command line, and only in OmaRelay's own shapes.
    function templateArgsValid(id, token, spaceId) {
        return typeof id === "string" && /^(browser|terminals|editor|none|t[0-9a-f]{10})$/.test(id)
            && typeof token === "string" && /^[0-9a-f]{64}$/.test(token)
            && typeof spaceId === "string" && /^[A-Za-z0-9_-]{1,64}$/.test(spaceId)
    }
    // c: {id, token, name, spaceId, spaceLabel}, all from one list answer. The space is always the listed id, never
    // "here": Herdr's focus can move between the list and Replace.
    function applyTemplate(c) {
        if (templateApplyProcess.running || templateApplying !== null || !templates || !c || !templateArgsValid(c.id, c.token, c.spaceId)) return
        templateApplying = {name: c.name, label: c.spaceLabel}
        dismiss()
        // The popup releases its grab as soon as open becomes false, as for a handoff.
        Qt.callLater(function() {
            templateApplyProcess.command = ["python3", root.omarelay, "workspace-browsers", "cards", "template", "apply", c.id,
                                            "--space", c.spaceId, "--token", c.token, "--json", "--notify"]
            templateApplyProcess.running = true
            templateApplyDeadline.restart()
        })
    }
    function refresh(keepContext) {
        if (busy) return
        if (snapshotProcess.running) {
            // A fresh open or post-operation refresh must not reuse a stale background poll's context.
            if (keepContext !== true) { preserveContext = false; pendingFreshRefresh = true }
            return
        }
        preserveContext = keepContext === true
        snapshotTimedOut = false
        snapshotProcess.running = true
        snapshotDeadline.restart()
    }
    function acceptSnapshot(raw, exitCode, stderrText) {
        if (preserveContext && raw === snapshotText && !pendingOwner && snapshot.available) {
            if (snapshot.animating) settleRefresh.restart()
            return
        }
        // Keep a failed install's error notice intact across post-install and periodic refreshes,
        // and never overwrite an operation error awaiting return/notification.
        const keepError = (installSteps.length > 0 && !installOk && failed && !pendingOwner) || pendingErrorNotice !== ""
        snapshotText = ""
        if (!raw.trim()) {
            snapshot = {available: false, cards: [], saved: [], capabilities: {}}
            hyprflipState = "missing"
            if (exitCode && stderrText && stderrText.indexOf("No such file or directory") < 0)
                console.warn("[" + root.logTag + "] snapshot exit " + exitCode + ": " + stderrText.slice(0, 2000))
            if (!keepError) {
                // Expected on first use, so it is a next step rather than an error.
                failed = false
                notice = root.missingNoticeText
            }
            return revealPending(false)
        }
        try {
            const data = JSON.parse(raw)
            if (data.protocol !== 1) {
                snapshot = {available: false, cards: [], saved: [], capabilities: {}}
                hyprflipState = "outdated"
                if (!keepError) {
                    failed = false
                    notice = "This " + root.appName + " needs a newer Hyprflip. Update it here."
                }
                return revealPending(false)
            }
            snapshotText = raw
            if (data.animating) settleRefresh.restart()
            hyprflipState = !data.available ? "unloaded"
                : hyprflipCurrent(data) ? "ready" : "outdated"
            snapshot = data
            if (!preserveContext || !context) context = data.context
            const here = (data.cards || []).filter(c => context && c.workspace === context.workspace)
            if (!here.some(c => c.key === selectedKey) || pendingOwner) {
                const focused = here.find(c => c.faces.some(f => f.panes.some(p => p.address === (context || {}).anchor)))
                selectedKey = focused ? focused.key : ""
            }
            if (!pendingOwner && page === "edit" && (!currentCard || currentCard.kind !== "container")) page = "cards"
            if (!data.available && !keepError) { failed = true; notice = data.error || "Hyprflip is not loaded. Install or reinstall it here." }
            return revealPending(Boolean(data.context))
        } catch (error) {
            snapshot = {available: false, cards: [], saved: [], capabilities: {}}
            hyprflipState = "missing"
            if (!keepError) {
                failed = true
                notice = "The Hyprflip helper did not answer. Reinstall Hyprflip here."
            }
            console.warn("[" + root.logTag + "] " + error)
        }
        revealPending(false)
    }
    function revealPending(snapshotOk) {
        if (pendingOwner) {
            const widget = pendingOwner
            const fallbackError = pendingErrorNotice
            pendingOwner = null
            pendingErrorNotice = ""
            resumed = returning
            if (returning) {
                returning = false
                const expected = operation && operation.target
                const target = expected ? (snapshot.cards || []).find(c => c.id === expected.id && c.kind === expected.kind) : null
                const anchor = context ? context.anchor : null
                const sameWorkspace = !!(snapshotOk && context && operation && operation.context && context.workspace === operation.context.workspace)
                const allowed = sameWorkspace && (anchor === null
                    || (target && target.faces.some(f => f.panes.some(p => p.address === anchor)))
                    || (operation && anchor === operation.context.anchor))
                if (!allowed) {
                    if (fallbackError) notifyError(fallbackError)
                    return
                }
            }
            page = !snapshot.available ? "cards"
                : ["settings", "motion", "shortcuts"].indexOf(pendingPage) >= 0 ? pendingPage
                : pendingPage === "edit" && currentCard && currentCard.kind === "container" ? "edit" : "cards"
            widget.reveal()
        }
    }
    // returning brings the panel back afterwards, as edits do: for a flip
    // asked for from the edit page.
    function run(action, extra, returning) {
        if (busy || refreshing || !snapshot.available || !context) return
        const request = Object.assign({protocol: 1, action: action, context: context}, extra || {})
        operation = request
        root.returning = false
        pendingErrorNotice = ""
        resumed = false
        completed = false
        cancelled = false
        failed = false
        notice = ""
        question = null
        opening = null
        quiet = quietActions.indexOf(action) >= 0
        returnToPanel = !quiet && (returning === true || ["edit", "manage", "preview", "floating", "fullscreen"].indexOf(action) >= 0)
        operationProcess.command = ["python3", backend, "run", "--request", JSON.stringify(request)]
        operationProcess.running = true
    }
    // Fetch the pinned Hyprflip and run its bootstrap; progress arrives as
    // one JSON event per line and is kept in installSteps.
    function installHyprflip() {
        if (busy || refreshing) return
        installSteps = []
        installOk = false
        installRescueIncomplete = false
        installWarningCodes = []
        installNavigation = false
        missingPackages = []
        awaitingPackages = false
        failed = false
        notice = ""
        installProcess.command = ["python3", installer, hyprflipPin, hyprflipSource]
        installProcess.running = true
    }
    function receiveInstall(line) {
        if (!line.trim()) return
        try {
            const message = JSON.parse(line)
            if (message.event === "step") {
                const steps = installSteps.filter(s => s.id !== message.id)
                const index = installSteps.findIndex(s => s.id === message.id)
                steps.splice(index < 0 ? steps.length : index, 0, message)
                installSteps = steps
                if (message.status === "failed") missingPackages = packagesFrom(message.fix || "")
            } else if (message.event === "navigation") {
                installNavigation = message.enabled === true
            } else if (message.event === "done") {
                installOk = message.ok === true
                installRescueIncomplete = message.rescue_complete === false
                installWarningCodes = Array.isArray(message.warning_codes) ? message.warning_codes : []
            }
        } catch (error) {
            console.warn("[" + root.logTag + "] installer: " + error)
        }
    }
    function packagesFrom(fix) {
        const match = /^sudo pacman -S --needed ([a-z0-9 ]+)$/.exec(fix)
        const names = match ? match[1].split(" ") : []
        return names.length > 0 && names.every(n => buildPackages.indexOf(n) >= 0) ? names : []
    }
    function installPackages() {
        if (packageInstaller) packageInstaller()
    }
    function cardAction(action, extra, returning) {
        if (!currentCard) return
        run(action, Object.assign({target: {kind: currentCard.kind, id: currentCard.id, token: currentCard.token}}, extra || {}), returning)
    }
    function edit(intent, face, pane) {
        cardAction("edit", {intent: intent, face: face, pane: pane || null})
    }
    function savedAction(action, saved) {
        run(action, {name: saved.name, recipe_token: saved.token})
    }
    function reply(value) {
        if (!busy || !question) return
        const id = question.id
        question = null
        operationProcess.write(JSON.stringify({reply: id, value: value}) + "\n")
    }
    // Only card operations can be cancelled; an install runs to the end.
    function cancel() {
        if (!operationProcess.running || cancelled) return
        cancelled = true
        returnToPanel = false
        question = null
        operationProcess.write('{"cancel":true}\n')
        cancelTimer.restart()
    }
    function dismiss() {
        if (question) cancel()
        pendingOwner = null
        returning = false
        pendingErrorNotice = ""
        returnToPanel = false
        if (owner) owner.dismiss()
    }
    function receive(line) {
        if (!line.trim()) return
        try {
            const message = JSON.parse(line)
            if (message.type === "handoff") {
                if (quiet) { operationProcess.write(JSON.stringify({resume: message.id}) + "\n"); return }
                if (owner) owner.dismiss()
                // Popup releases its grab as soon as open becomes false.
                Qt.callLater(function() {
                    if (root.busy && !root.cancelled) operationProcess.write(JSON.stringify({resume: message.id}) + "\n")
                })
            } else if (message.type === "question") {
                question = message
                if (owner) owner.reveal()
            } else if (message.type === "opening") {
                opening = message
            } else if (["done", "error", "cancelled"].indexOf(message.type) >= 0) {
                completed = true
                question = null
                opening = null
                notice = message.message || ""
                failed = message.type === "error"
                if (failed) returnToPanel = true
                if (message.type === "cancelled") returnToPanel = owner && owner.opened
                // A quiet save never closed the panel, so there is nothing to bring back.
                if (quiet) returnToPanel = false
            } else throw new Error("Unknown helper response")
        } catch (error) {
            failed = true
            notice = "The card helper sent a reply " + root.appName + " cannot read. Try again; if it keeps happening, update Hyprflip."
            cancel()
            returnToPanel = !quiet
            console.warn("[" + root.logTag + "] " + error)
        }
    }
    function statusObject() {
        return {
            available: root.snapshot.available === true,
            opened: root.owner ? root.owner.opened : false,
            busy: root.busy,
            page: root.page,
            cards: (root.snapshot.cards || []).length,
            saved: (root.snapshot.saved || []).length,
            error: root.failed ? root.notice : "",
            templates: root.templates ? root.templates.templates.length : -1,
            applying: root.templateApplying !== null
        }
    }
    Process {
        id: installProcess
        stdout: SplitParser { onRead: data => root.receiveInstall(data) }
        stderr: StdioCollector { id: installErrors; waitForEnd: true }
        onExited: (exitCode, exitStatus) => {
            const ok = root.installOk && exitCode === 0
            root.installOk = ok
            if (!ok) {
                root.installSteps = root.installSteps.map(s => s.status === "running" ? Object.assign({}, s, {status: "failed"}) : s)
            }
            const failure = root.installSteps.find(s => s.status === "failed")
            root.failed = !ok
            root.notice = ok ? (root.installRescueIncomplete
                    ? "Hyprflip is installed, but protected-host rescue was incomplete. Press Super+Ctrl+Alt+O on Herdr to finish releasing."
                    : root.installNavigation
                    ? "Hyprflip is installed. Super+Shift+arrows and Super+Shift+1…0 now move a whole card; turn this off in Settings."
                    : "Hyprflip is installed.")
                : failure ? failure.title + " failed." : "Installing Hyprflip stopped unexpectedly."
            if (!ok) console.warn("[" + root.logTag + "] installer exit " + exitCode + ": " + installErrors.text.slice(0, 2000))
            Qt.callLater(function() { root.refresh(false) })
        }
    }
    Process {
        id: snapshotProcess
        command: ["python3", root.backend, "snapshot"]
        stdout: StdioCollector { id: snapshotOutput; waitForEnd: true }
        stderr: StdioCollector { id: snapshotErrors; waitForEnd: true }
        onExited: (exitCode, exitStatus) => {
            snapshotDeadline.stop()
            if (root.pendingFreshRefresh) {
                root.pendingFreshRefresh = false
                if (!root.busy) Qt.callLater(function() { root.refresh(false) })
                return
            }
            if (root.snapshotTimedOut) {
                root.snapshotTimedOut = false
                console.warn("[" + root.logTag + "] snapshot timed out")
                if (root.pendingOwner) {
                    if (!root.returning) {
                        root.failed = true
                        root.notice = "The Hyprflip helper did not answer in time. Try again."
                    }
                    root.revealPending(false)
                }
                return
            }
            root.acceptSnapshot(snapshotOutput.text, exitCode, snapshotErrors.text)
        }
    }
    Timer {
        id: snapshotDeadline
        interval: root.snapshotTimeout
        onTriggered: if (snapshotProcess.running) { root.snapshotTimedOut = true; snapshotProcess.signal(15) }
    }
    Process {
        id: operationProcess
        stdinEnabled: true
        stdout: SplitParser { onRead: data => root.receive(data) }
        stderr: StdioCollector { id: operationErrors; waitForEnd: true }
        onExited: (exitCode, exitStatus) => {
            cancelTimer.stop()
            const wasQuiet = root.quiet
            root.quiet = false
            if (!root.completed && !root.cancelled) {
                root.failed = true
                root.notice = "The card helper stopped before finishing. Try again."
                root.returnToPanel = !wasQuiet
                console.warn("[" + root.logTag + "] helper exit " + exitCode + ": " + operationErrors.text.slice(0, 2000))
            }
            root.question = null
            root.opening = null
            // Returning checks the fresh snapshot's workspace and focus in revealPending so
            // it never relies on stale Quickshell workspace state or steals focus elsewhere.
            // If a failed operation cannot reopen the panel, notify on the desktop instead.
            const errorNotice = root.failed && root.notice ? root.notice : ""
            const panelOpen = !!(root.owner && root.owner.opened)
            if (root.returnToPanel && root.owner && !panelOpen) {
                root.pendingOwner = root.owner
                root.pendingPage = root.page
                root.returning = true
                root.pendingErrorNotice = errorNotice
            } else if (errorNotice && !panelOpen) {
                root.notifyError(errorNotice)
            }
            Qt.callLater(function() { root.refresh(false) })
        }
    }
    // OmaRelay's output is read, never logged: one line with the exit status and a protocol code at most.
    Process {
        id: templatesProcess
        stdout: StdioCollector { id: templatesOutput; waitForEnd: true }
        onExited: (exitCode, exitStatus) => {
            templatesDeadline.stop()
            const answer = root.templateAnswer(templatesOutput.text)
            // An OmaRelay without library contract 1 answers without "library": the section stays absent, silently.
            if (answer && answer.ok === true && answer.library === 1 && Array.isArray(answer.templates)) root.templates = answer
            else if (exitCode !== 0 || !answer) console.warn("[" + root.logTag + "] templates: list exit " + exitCode + root.templateCode(answer))
        }
    }
    Timer { id: templatesDeadline; interval: root.templatesTimeout; onTriggered: if (templatesProcess.running) templatesProcess.signal(15) }
    Process {
        id: templateApplyProcess
        stdout: StdioCollector { id: templateApplyOutput; waitForEnd: true }
        onExited: (exitCode, exitStatus) => {
            templateApplyDeadline.stop()
            const answer = root.templateAnswer(templateApplyOutput.text)
            const applied = root.templateApplying || {name: "", label: ""}
            root.templateApplying = null
            if (answer) {
                // OmaRelay has put its own sentence on the desktop, for success or refusal.
                if (answer.ok !== true) console.warn("[" + root.logTag + "] templates: apply exit " + exitCode + root.templateCode(answer))
            } else {
                console.warn("[" + root.logTag + "] templates: apply exit " + exitCode)
                root.failed = true
                root.notice = "OmaRelay did not say whether “" + applied.name + "” was applied to " + applied.label + ". Look at its card before you try again."
                // Back to the Cards page with the notice, unless the person went elsewhere.
                const sameWorkspace = root.context && Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id === root.context.workspace
                if (sameWorkspace && root.owner && !root.owner.opened) {
                    root.pendingOwner = root.owner
                    root.pendingPage = "cards"
                    // Next tick: the process may still count as running while it reports its exit.
                    Qt.callLater(function() { root.readTemplates(); root.refresh(false) })
                    return
                }
                if (!root.owner || !root.owner.opened) root.notifyError(root.notice)
            }
            if (root.owner && root.owner.opened) Qt.callLater(root.readTemplates)
        }
    }
    Timer { id: templateApplyDeadline; interval: root.templateApplyTimeout; onTriggered: if (templateApplyProcess.running) templateApplyProcess.signal(15) }
    // Theme switches update several colors at once; send the settled accent.
    // The helper skips unchanged colors, and older Hyprflip builds just refuse.
    Timer {
        id: accentSync
        interval: 400
        onTriggered: {
            if (!root.accentHex) return
            if (accentProcess.running) { restart(); return }
            accentProcess.command = ["python3", root.backend, "accent-color", "--color", root.accentHex]
            accentProcess.running = true
            accentDeadline.restart()
        }
    }
    Process {
        id: accentProcess
        stdout: StdioCollector { waitForEnd: true }
        onExited: accentDeadline.stop()
    }
    Timer {
        id: accentDeadline
        interval: root.accentTimeout
        onTriggered: if (accentProcess.running) accentProcess.signal(15)
    }
    Process {
        id: notifyProcess
        onExited: {
            notifyDeadline.stop()
            if (root.pendingNotifications.length > 0) Qt.callLater(root.dispatchNotification)
        }
    }
    Timer {
        id: notifyDeadline
        interval: root.notifyTimeout
        onTriggered: if (notifyProcess.running) notifyProcess.signal(15)
    }
    Timer {
        id: cancelTimer
        interval: 9000
        onTriggered: if (operationProcess.running) operationProcess.signal(15)
    }
    // Refresh only while the panel is visible; never poll the desktop at idle.
    Timer {
        interval: 5000
        repeat: true
        running: root.owner !== null && root.owner.opened && !root.busy && !root.refreshing
        onTriggered: root.refresh(true)
    }
    Timer { id: eventRefresh; interval: 180; onTriggered: root.refresh(true) }
    // A card still turning reports the face it is leaving; look again once
    // the turn is over instead of showing the old face until the next refresh.
    Timer { id: settleRefresh; interval: 200; onTriggered: if (root.owner && root.owner.opened) root.refresh(true) }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!root.owner || !root.owner.opened || root.busy) return
            if (["openwindow", "closewindow", "movewindowv2", "workspacev2", "configreloaded"].indexOf(event.name) >= 0) eventRefresh.restart()
        }
    }
    Component.onCompleted: if (accentHex) accentSync.restart()
    // A template list or apply is left to finish: OmaRelay writes its profile atomically, under its own lock.
    Component.onDestruction: {
        if (operationProcess.running) {
            operationProcess.write('{"cancel":true}\n')
            operationProcess.signal(15)
        }
        if (snapshotProcess.running) snapshotProcess.signal(15)
        if (accentProcess.running) accentProcess.signal(15)
    }
}
