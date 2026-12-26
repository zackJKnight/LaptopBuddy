# LaptopBuddy for macOS — phase 1

An offline-first, dependency-free starting point for a freshly installed Mac.
The bootstrap can request Apple’s Command Line Developer Tools installer. It
does **not** install third-party software, change shell profiles, access iCloud
automatically, or copy arbitrary dotfiles. It records
the difference between what is installed and what you intend to restore.

## Start

On a new Mac, obtain the `macos/laptopbuddy` script from this repository
(prefer an immutable commit or reviewed release). Review the downloaded text.
Copy it to `~/.local/bin/laptopbuddy`, make it executable, and run:

```sh
mkdir -p ~/.local/bin
chmod 700 ~/.local/bin/laptopbuddy
~/.local/bin/laptopbuddy init
~/.local/bin/laptopbuddy scan
~/.local/bin/laptopbuddy status
```

This requires only native macOS utilities and Bash; it does not require Xcode,
Homebrew, MacPorts, PowerShell, or an iCloud permission grant. The script
doesn't edit your PATH. Use the full path until you decide how to manage zsh.

## Bootstrap prerequisite: Apple developer tools

The explicitly invoked bootstrap command records Apple developer tools as
permanent when they have not already been classified. Existing non-permanent
decisions are respected and must be resolved by the user before bootstrapping.

```sh
~/.local/bin/laptopbuddy bootstrap --plan
~/.local/bin/laptopbuddy bootstrap
```

If the tools are usable, bootstrap refreshes the inventory and completes. If
not, it requests Apple's installer using `xcode-select --install`, then pauses
with exit code 75 while installation is pending. Complete Apple's installation
and license dialog and rerun the same `bootstrap` command. It verifies the
selected developer directory and its real Git executable instead of invoking
the Apple Git shim on a fresh system. A full Xcode installation with a usable
selected Git executable also satisfies this prerequisite.

If you cancelled the dialog, rerun with `bootstrap --retry`. A pending request
is not success. No sudo, installer-dialog bypass, or shell profile changes
are performed. There are no other automatic installation steps yet.

See [Apple's official installation instructions](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/).

## Record decisions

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
`application`, or `manual`. An application package is the top-level
.app filename without .app; a command package is the executable name.

Run `scan` again after changes and `status` to review. Unclassified
observations may include dependencies, duplicate observations of tools
(e.g. command and formula), and apps you did not choose. An item not observed
is not proof it is uninstalled; the current scan is deliberately limited.

## Local state and iCloud

```text
~/.laptopbuddy/
  desired/tools.tsv        # approved or classified intent, human-readable
  inventory/observed.tsv   # latest observation; never promoted automatically
  inventory/system.txt     # platform and timestamp
  exports/                 # versioned export directories
  bootstrap/devtools.pending # only when an Apple install request is pending
```

Do not put authentication tokens, SSH keys or passwords in the register.
The inventory is local by default. To publish approved intent, run:

```sh
~/.local/bin/laptopbuddy export
```

Copy the printed snapshot directory from the local exports folder into an
iCloud Drive folder named LaptopBuddy using Finder (copy, not move, to retain
the local snapshot). This is also the fallback when Terminal has not been
authorized for iCloud. If you explicitly authorize Terminal and have a
downloaded destination, `export "/path/to/your/iCloud Drive/LaptopBuddy"`
writes there instead; it does not verify completion of cloud sync.

Each export has a unique name and excludes the evaluating, one-off, ignored
and unclassified entries. Evaluation notes remain local in the live register.
To import, copy the permanent.tsv file locally using Finder, review it, run
`init` and then `import /path/to/permanent.tsv`. Import only succeeds on
an empty register, reads data only and does not install anything. No merge
or concurrent-writer coordination is implemented yet.

## Scope and future milestones

- Read-only inspection, local intent recording, explicit export/import.
- Resumable Apple developer-tools prerequisite bootstrap.
- Manager-specific inventory for installed Homebrew formulae/casks and active
  MacPorts ports, limited commands, top-level apps, and Apple developer tools.
- No complete app inventory, dependency graph or automatic migration mapping.
- No automatic restore of software, dotfiles, application settings, or shell
  customization yet. Those require separately reviewed changes and tests on a
  real Mac.
- No Git history for personal data yet; versioned snapshots are separate from
  the public repository. Never commit personal records or secrets here.
- Intel Tahoe is the first runtime target; package managers are optional and
  subject to lifecycle/architecture checks.

Run the mock-based tests with `bash macos/tests/smoke.sh` and
`bash macos/tests/bootstrap.sh`. These test intent
classification, scan, export exclusion, safe import, duplicate protection,
initialization idempotency, and installer request/resume/verification behavior.
The initial inventory was smoke-tested on a real Intel Tahoe Mac; the new
installer path still requires real macOS validation.
