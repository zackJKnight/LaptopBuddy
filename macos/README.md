# LaptopBuddy for macOS — phase 1

An offline-first, dependency-free starting point for a freshly installed Mac.
The bootstrap can request Apple’s Command Line Developer Tools installer. It
does not install unapproved third-party software or copy arbitrary dotfiles. It
installs its command and adds a minimal managed startup hook and explicit alias
to zsh, preserving existing profile content. It automatically publishes approved intent to iCloud Drive
when accessible, keeping a local snapshot first. It records
the difference between what is installed and what you intend to restore.

## Start

On a new Mac, obtain the `macos/laptopbuddy` script from this repository
(prefer an immutable commit or reviewed release). Review the downloaded text.
Copy it to `~/.local/bin/laptopbuddy`, make it executable, and run:

```sh
mkdir -p ~/.local/bin
chmod 700 ~/.local/bin/laptopbuddy
~/.local/bin/laptopbuddy bootstrap
~/.local/bin/laptopbuddy status
```

This requires only native macOS utilities and Bash; it does not require Xcode,
Homebrew, MacPorts, PowerShell, or an iCloud permission grant. The script
automatically installs its executable if missing, adds ~/.local/bin to PATH,
and defines an explicit `laptopbuddy` alias in new interactive zsh sessions.
Open a new Terminal tab, then use `laptopbuddy`. For a one-time repair after
upgrading from an older version, run:

```sh
~/.local/bin/laptopbuddy setup && exec /bin/zsh -l
```

The shorter `setup` command is equivalent to `shell setup`: it repairs the
command alias and startup hook without installing packages. Bootstrap applies
the same repair automatically. No manual profile edits are
needed. The command runs in a child process and cannot modify an already-open
parent shell; the shell restart loads the new alias.

## Update LaptopBuddy

```sh
laptopbuddy update
```

This explicit command downloads only the program from the project's preview
branch while phase 1 is under review, checks its shell syntax, and atomically
replaces the installed executable. It requests an uncached copy and reports
the actual downloaded version. It does not run the downloaded script,
change private state, or automatically install anything. Use
`~/.local/bin/laptopbuddy update` in a Terminal session that has not yet loaded
the PATH hook.

## Bootstrap prerequisite: Apple developer tools

The explicitly invoked bootstrap command records Apple developer tools as
permanent when they have not already been classified. Existing non-permanent
decisions are respected and must be resolved by the user before bootstrapping.

```sh
~/.local/bin/laptopbuddy bootstrap --plan
~/.local/bin/laptopbuddy bootstrap
```

If the tools are usable, bootstrap prepares the managed zsh hook, refreshes the inventory, saves a local
recovery snapshot, and attempts to publish it to iCloud Drive. If
not, it requests Apple's installer using `xcode-select --install`, then pauses
with exit code 75 while installation is pending. Complete Apple's installation
and license dialog and rerun the same `bootstrap` command. It verifies the
selected developer directory and its real Git executable instead of invoking
the Apple Git shim on a fresh system. A full Xcode installation with a usable
selected Git executable also satisfies this prerequisite.

If you cancelled the dialog, rerun with `bootstrap --retry`. A pending request
is not success. Apple prerequisite setup does not use sudo or bypass installer
dialogs. After prerequisite setup, bootstrap shows the permanent restore plan
and offers supported package installations only if you confirm in Terminal.

See [Apple's official installation instructions](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/).

## Development environment

```sh
laptopbuddy develop
```

Choose MacPorts (default, especially on Intel) or Homebrew (existing Intel
installation or Apple Silicon). Choose Node.js 22, 24, or 26 LTS; 24 is the
initial default, and subsequent runs remember your saved choice. The command
shows the five intended permanent records before asking permission to save
them and separately offering installation:

| Item | Installation method |
|---|---|
| Package manager | Official MacPorts package for macOS 14, 15, 26 or 27; or official Homebrew installer on Apple Silicon |
| VS Code | Official architecture-specific Microsoft download, installed in your user Applications folder if absent |
| PowerShell | Microsoft PowerShell 7.6 LTS signed installer |
| fnm | Selected package manager |
| Node.js | Selected LTS major via fnm, set as the fnm default |

LaptopBuddy pins the reviewed MacPorts and PowerShell installer releases and
verifies SHA-256, expected publisher and macOS assessment before invoking the
installer. VS Code uses Microsoft's stable download and verifies its signed
app. New Homebrew may be installed only on Apple Silicon using the official
downloaded installer. The Intel Homebrew support sunset is documented in
[Homebrew's support tiers](https://docs.brew.sh/Support-Tiers).
MacPorts and PowerShell may need administrator approval; MacPorts may build
packages from source. Official installers can modify system files or shell
configuration according to their own behavior. No unsigned installer or
Gatekeeper override is used.

Sources: [MacPorts installation](https://www.macports.org/install.php),
[MacPorts checksums](https://distfiles.macports.org/MacPorts/MacPorts-2.12.7.chk.txt),
[PowerShell releases](https://github.com/PowerShell/PowerShell/releases/tag/v7.6.8),
[VS Code download endpoints](https://code.visualstudio.com/docs/supporting/faq),
[fnm](https://github.com/Schniz/fnm), [Node.js release status](https://nodejs.org/en/about/previous-releases).

The approved zsh file gains a small, backed-up block for the chosen manager,
the VS Code CLI, and fnm initialization. Open a fresh Terminal tab after
installation. Existing permanent choices are preserved; a conflicting
classification or active shell trial must be resolved explicitly. The
profile saves private permanent intent to the existing iCloud-backed
snapshot before installation, so interrupted installs can be resumed with
`laptopbuddy restore --apply`. A future bootstrap recovers that profile and
offers the missing approved installs in dependency order. The Node major is
restored, not a frozen patch release. VS Code extensions, settings,
PowerShell profiles and modules, and arbitrary dotfiles are separate future
work; this version does not collect them automatically.

## Record decisions

Start with the guided review instead of memorizing provider or package IDs:

```sh
laptopbuddy review
```

It refreshes the inventory, then asks how to classify each unclassified or
evaluating item. Enter 1 to keep it permanently, 2 to evaluate, 3 for a
one-off, 4 to ignore, Enter to decide later, or q to finish. Already classified
permanent, one-off, and ignored items are skipped. Permanent decisions are
published immediately; nothing is installed or removed. Review can also use
the last successful inventory with `review --last-scan`. To change an
existing record, use the explicit record command below.


A logical ID identifies your intent; provider and package identify its
current installation method. When migrating, update the provider/package
explicitly without changing the logical ID.

```sh
# Example of a candidate, not an installation command:
~/.local/bin/laptopbuddy record jq evaluating macports jq "Try JSON processing"

# If you decide to keep it, promote the same ID:
~/.local/bin/laptopbuddy record jq permanent macports jq "Useful for JSON processing"
```

The states are `permanent`, `evaluating`, `one-off`, and `ignored`.
Records are local and can be edited through the command. The register is
never automatically overwritten by a package manager inventory. A provider
can be `apple`, `command`, `brew-formula`, `brew-cask`, `macports`,
`application`, `manual`, `official`, or `fnm-node`. An application package is the top-level
.app filename without .app; a command package is the executable name.

Run `scan` again after changes and `status` to review. Unclassified
observations may include dependencies, duplicate observations of tools
(e.g. command and formula), and apps you did not choose. An item not observed
is not proof it is uninstalled; the current scan is deliberately limited.

## Make zsh your own

Bootstrap installs just one managed block in `~/.zshrc` (including the
explicit alias) and backs up any existing file first. Repeating bootstrap
does not append duplicate blocks. Known older managed blocks are upgraded
in place; other profile content is preserved.
It does not change your prompt, existing aliases, login shell, or other
dotfiles. Symlinked profiles, custom ZDOTDIR, and modified managed blocks
are refused rather than overwritten.

In a new Terminal tab:

```sh
laptopbuddy shell status
laptopbuddy shell try
laptopbuddy shell promote
# Or, to give up the experiment:
laptopbuddy shell discard
```

`try` opens a local working copy of the approved zsh configuration in the
editor selected by VISUAL, EDITOR, or nano (specify a single executable).
For example, add an alias or a function. After saving, a syntax-valid trial
becomes active in **new** Terminal tabs. Existing shells are not modified.
`shell status` shows the difference between the trial and approved file.
`promote` explicitly accepts the trial, backs up the previous approved
configuration locally, and publishes the new version. `discard` archives
the trial locally and reverts new shells to the approved configuration.

Do not put passwords, API tokens, or other secrets in shell configuration:
promotion copies the approved file to iCloud and retains historical versions.
Syntax checks are not a guarantee of safe or working shell code. If a trial
breaks startup, use a clean shell (`/bin/zsh -f`) and run
`~/.local/bin/laptopbuddy shell discard`. Ordinary edits outside the managed
block are preserved but not automatically captured.

## Restore approved software

```sh
laptopbuddy restore
laptopbuddy restore --apply
```

The first command refreshes inventory and previews only the **permanent**
records. It reports Present, Install, Blocked, and Manual, without installing
anything. The second command installs eligible missing approved packages
through the same provider recorded in your private configuration.

Bootstrap automatically shows this plan after restoring the approved zsh
configuration and checking developer tools. In an interactive Terminal it
offers to install the eligible packages; in noninteractive mode it previews
only. Existing installed items are skipped. Evaluating, one-off, ignored,
and unclassified items are never installation targets. Intent does not change
during restore. Failed or interrupted installations can be retried, and a
fresh inventory verifies successful installation.

| Recorded provider | Restore behavior |
|---|---|
| Apple command-line-tools | Resumable bootstrap prerequisite |
| Homebrew formula or cask | Install a concrete named package if Homebrew exists |
| MacPorts port | Install an exact indexed port if MacPorts exists; administrator authorization may be required |
| Official | Approved MacPorts, Homebrew (Apple Silicon for new installs), PowerShell, or VS Code installer |
| fnm-node | Approved LTS major, installed and set as fnm default |
| Application, command, manual | Report missing item; use the official installer or explicitly assign an approved package provider |

Package managers may install or change dependencies. LaptopBuddy installs a package manager only when explicitly approved by the
development profile or recorded as permanent using the official provider. It
does not add taps, switch providers, install arbitrary URLs,
upgrade all packages, or uninstall anything. Homebrew restoration is an
existing-provider option, not an Intel installation recommendation: its
[official support tiers](https://docs.brew.sh/Support-Tiers) describe the
planned removal of Intel support. MacPorts is optional; its package availability
varies by architecture, and source builds are possible.

Restore tracks approved package names and selected Node major, not exact package versions or variants;
application installers and settings beyond the managed zsh configuration
remain separate. For example, if an application's original provider was
recorded only as `application`, LaptopBuddy does not guess its installer.

## Privacy boundary

iCloud Drive is the preferred durable home of private, approved configuration.
The local copy is the working state and recovery cache, so bootstrap and
configuration edits can proceed without iCloud access. Approved changes are
published automatically when iCloud is accessible; pending local state is
retried by bootstrap or publish. Unclassified inventory, one-offs and trials
stay local until intentionally promoted. Secrets belong in a purpose-built
secret store, not in configuration snapshots.

GitHub is a distribution channel for LaptopBuddy code, generic documentation,
and synthetic test fixtures only. The program never commits, pushes, uploads
inventory, or uploads shell configuration to GitHub.

Private state lives outside Git working trees. LaptopBuddy rejects a Git-backed
local state directory, manual export destination, or iCloud publication
destination, including common symlink redirects and Git worktrees. The
repository also ignores standard runtime filenames and snapshot directories.
These are protections against accidental inclusion, not a guarantee against
deliberately copying or force-adding private data. Never paste real inventory,
private configuration, identifying paths, passwords, or tokens into issues,
pull requests, test fixtures, or commits.

## Local state and iCloud

```text
~/.laptopbuddy/
  desired/tools.tsv        # approved or classified intent, human-readable
  desired/zsh.zsh          # approved zsh customizations
  local/zsh.trial.zsh      # optional active experiment, not published
  local/backups/           # original profile and configuration backups
  inventory/observed.tsv   # latest observation; never promoted automatically
  inventory/system.txt     # platform and timestamp
  exports/                 # versioned export directories
  storage/latest-snapshot  # local pointer to the last publication
  bootstrap/devtools.pending # only when an Apple install request is pending
```

Do not put authentication tokens, SSH keys or passwords in the register.
The inventory is local by default. Bootstrap automatically creates the
`LaptopBuddy` folder in the conventional existing iCloud Drive root if
Terminal can access it. It never creates the iCloud Drive root itself, asks
for broad disk access, or attempts to bypass macOS privacy controls. If the
operating system asks for access, the user must approve it. If the conventional
root is unavailable or the write fails, the local snapshot is kept.

Permanent record changes (including demotion) and shell promotion automatically
publish a new version. Evaluations and one-offs are not published. Repeated publication
of unchanged approved intent reuses the same local version rather than
creating duplicates.

```sh
~/.local/bin/laptopbuddy storage   # See local and iCloud copy status
~/.local/bin/laptopbuddy publish   # Retry the newest approved snapshot as needed
```

A cloud-side file with different content is never silently overwritten.
Storage checks compare local copies only, including the iCloud Drive folder.
They do not query Apple's upload metadata, poll for sync, or wait for a cloud
upload. Before deleting a separate original, independently confirm the
private archive is recoverable.

Publication retries target the current approved snapshot; previous local
snapshots are kept, not all retroactively uploaded.

If Terminal has not been granted iCloud access, copy the local recovery
snapshot into iCloud Drive using Finder. No path needs to be entered for
normal bootstrap and publishing. `export [DIRECTORY]` remains available
for an explicit standalone export.

When bootstrapping a fresh local register, if iCloud already contains recovery
snapshots, interactive bootstrap presents numbered versions. Confirm the
version to import, or explicitly choose a separate new baseline. It does not
silently select or merge divergent configurations. New v2 snapshots include
checksums and approved zsh configuration; older TSV snapshots remain supported.
Recovered shell code is displayed and requires explicit confirmation before
being restored, since shell files are executable. Checksums detect incomplete
or changed copies but do not authenticate their origin. Import does not install
software; bootstrap installs only its implemented prerequisite.
When iCloud is unavailable, the existing explicit local-file import remains
available for Finder-assisted recovery into an empty register.

Do not put secrets in notes; previously approved snapshots are retained as
history even if items are subsequently demoted. LaptopBuddy never publishes personal data to GitHub.

## One-time migration of legacy Windows configuration

If migrating from the original Windows edition, run:

```sh
laptopbuddy archive-windows
```

This archives the specific pre-privacy-migration revision of the original
PowerShell profile and repository list as inert text in a private local
archive, then copies it to iCloud Drive under `LaptopBuddy/Legacy-Windows-v1-...`.
It does not run the old profile, clone any repositories, or send data to
GitHub. It can recover an existing matching iCloud archive without a network
download and retries a pending local archive on normal publication. The
archive retains the old configuration as found in GitHub, not unpublished
edits on another machine.

After the archive is independently recoverable in iCloud, the old tracked
configuration may be removed from the public repository. Historical Git commits are a separate
cleanup task; removing files in a new commit does not erase prior copies.
Never use the legacy GitHub publishing function or restore archived Windows
code as an executable profile without reviewing it.

## Scope and future milestones

- Read-only inspection, local intent recording, automatic local-first publication,
  guided iCloud recovery, and explicit export/import.
- Resumable Apple developer-tools prerequisite bootstrap.
- Manager-specific inventory for installed Homebrew formulae/casks and active
  MacPorts ports, limited commands, top-level apps, and Apple developer tools.
- Explicit preview and restoration of permanent named packages through an
  existing package manager; no complete app inventory or automatic provider migration.
- Managed zsh customizations, local trials, promotion, discard, and reviewed
  shell recovery. Other dotfiles and application settings are not restored yet.
- No Git history for personal data yet; versioned snapshots are separate from
  the public repository. Never commit personal records or secrets here.
- Intel Tahoe is the first runtime target; package managers are optional and
  subject to lifecycle/architecture checks.

Run the mock-based tests with `bash macos/tests/smoke.sh`,
`bash macos/tests/bootstrap.sh`, `bash macos/tests/storage.sh`, `bash macos/tests/shell.sh`, `bash macos/tests/privacy.sh`, `bash macos/tests/legacy.sh`, `bash macos/tests/review.sh`, `bash macos/tests/update.sh`, `bash macos/tests/restore.sh`, and `bash macos/tests/alias.sh`. These test intent
classification, scan, export exclusion, safe import, duplicate protection,
initialization idempotency, installer request/resume/verification behavior,
storage creation, fallback, retry, deduplication and conflict protection,
managed zsh behavior using real zsh in an isolated test home, and rejection of
Git-backed storage and export destinations, and migration of synthetic legacy
configuration without execution or overwriting a conflicting archive, guided
classification, atomic updates with a mocked code download, and restore
planning, explicit provider installs, idempotency, and verification using
mock package managers, and alias migration and invocation in a real zsh
login shell with an isolated home.
The inventory, developer-tools bootstrap, local iCloud Drive publication,
and managed zsh startup hook have been smoke-tested on macOS. Automated
privacy guard tests have run in an isolated environment.
