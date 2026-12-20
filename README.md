# Eric's Nix configuration

This flake manages one macOS host, one NixOS host, and standalone Home Manager configurations.

## Supported outputs

| Output | Use |
| --- | --- |
| `rhodium@aarch64-darwin` | Full nix-darwin system for Rhodium |
| `indium@x86_64-linux` | Full NixOS system for Indium |
| `edattore@aarch64-darwin` | Standalone Home Manager on macOS |
| `edattore@x86_64-linux` | Standalone Home Manager on Linux |
| `edattore-editable@aarch64-darwin` | Standalone Home Manager with editable links on macOS |
| `edattore-editable@x86_64-linux` | Standalone Home Manager with editable links on Linux |

The full host outputs include Home Manager. Use a standalone output when only the user environment is managed on a host outside this flake. The default outputs use store-backed files; the `-editable` outputs require the checkout at `~/.nixos-config`. Host-qualified standalone outputs such as `edattore@rhodium-aarch64-darwin` are generated from the inventory; the shorter names above remain aliases for the existing machines.

## Hosts and profiles

`hosts/inventory.toml` declares each machine's platform, system, username, hostname, home directory, state version, and profiles. `[users.<name>]` contains shared user data. The flake generates host outputs, host-qualified Home Manager outputs, apps, and checks from these records. `hosts/darwin/default.nix` contains minimal macOS defaults; `hosts/darwin/rhodium.nix` holds Rhodium's caches and preferences, while `hosts/nixos/indium.nix` holds Indium's disk, boot, SSH, desktop, and service policy. Register a new machine-specific module in `hostModules` in `flake.nix` when needed; every NixOS host requires one. Profile names map to Nix modules there too. `personal` enables Rhodium's Homebrew apps, MAS apps, Dock, personal tools, and optional sops declarations; `desktop` keeps Indium's personal tools; `work` adds only the known Python/TypeScript/Go toolchain. `development` adds that same stack and `just` to Home Manager. Rhodium and Indium select `development` to retain their previous language tools.

To create a profile, add a module such as `modules/profiles/home/work.nix`:

```nix
{ pkgs, ... }: {
  home.packages = [ pkgs.k9s ];
}
```

Extend `modules/profiles/home/work.nix` as requirements become known. For a *new* profile name, add another entry to `profileModules` with `darwin`, `nixos`, and `home` module lists. System settings go in the corresponding `darwin` or `nixos` list. Select profiles with `profiles = ["work"]` on a host in `hosts/inventory.toml`. Unknown profile names fail evaluation. Shared Home Manager shell and general utilities still apply on all hosts; review them against work device policy.

For a new **Apple Silicon work MacBook**, add a record like this to `hosts/inventory.toml` (the `edattore` user already exists):

```toml
[hosts.work-mbp]
platform = "darwin"
system = "aarch64-darwin"
username = "edattore"
hostname = "WorkMBP"
homeDirectory = "/Users/edattore"
stateVersion = 7  # Set this to the version used when this Mac first joins nix-darwin.
email = "eric@company.example"  # Optional override of [users.edattore].email.
profiles = ["work"]
```

Set a real work `email` before evaluating: work hosts must not inherit the personal Git identity. Without `personal`, the work host does not get Rhodium's Homebrew casks, MAS apps, Dock, personal tools, personal Git signing key, caches, or personal secret declarations. It still inherits shared Home Manager utilities and a minimal Darwin baseline. Review those, the Python/TypeScript/Go versions, and your employer's device policy before switching. Confirm the account home directory, host name, and state version too. For another macOS user, first add `[users.<username>]` with `name`, `email`, and `homeStateVersion`. The work output is not present until you add a host record.

After adding the record, stage `hosts/inventory.toml` and any new profile modules so the Git flake can see them. Run `nix flake check --all-systems --no-build`, then build and switch with:

```sh
nix build '.#checks.aarch64-darwin.work-mbp' --no-link
nix build '.#checks.aarch64-darwin.edattore-work-mbp-home' --no-link
sudo darwin-rebuild switch --flake '.#work-mbp@aarch64-darwin'
# Standalone Home Manager instead of a full system switch:
home-manager switch --flake '.#edattore@work-mbp-aarch64-darwin'
```

The flake checks include each new host under its inventory key. Work host outputs were evaluated with a temporary sample record, but no work machine is configured or built in the committed inventory.

## Optional, separate secrets repositories

The tracked `personal-secrets` and `work-secrets` flake inputs both point to `secrets/empty` (no SSH fetch). No host opts in by default. To enable one for a host, add its own inventory table, for example:

```toml
[hosts.rhodium.secrets]
repo = "personal"
file = "hosts/rhodium.yaml"
```

Then supply **only** that input when evaluating/building, e.g. `nix flake check --no-build --no-write-lock-file --override-input personal-secrets 'git+ssh://git@github.com/ELD/nix-secrets.git'`. Use `work-secrets` and `repo = "work"` for a work host, with its own repository, ciphertext file, key policy, and SOPS declarations. The work profile defaults to a separate `/var/lib/sops-nix/work-key.txt`; confirm its location and recipients with your employer before enabling secrets. The configured profile must match the repo; a missing file is an evaluation error. Rhodium's `modules/darwin/secrets.nix` declares its existing personal keys when opted in; the work module only provides a SOPS default file, **not** invented employer secret names. Do not commit override URLs or private revisions to `flake.lock` (use `--no-write-lock-file`); never put plaintext credentials in this flake.

These slots separate input contents and prevent an unconditional personal fetch, but are not a hard security boundary if you override both in one invocation. For strict isolation use separate wrapper flakes/accounts and distinct decryption keys. The legacy SigmaVim submodule still has a separate SSH dependency until it is retired; it no longer supplies the Neovim configuration.

On Rhodium, the local Darwin apps `nix run .#build -- rhodium`, `nix run .#build-switch -- rhodium`, `nix run .#build-hm`, and `nix run .#check` automatically override only `personal-secrets`. They use `$HOME/workspace/nix/nix-secrets` by default; set `PERSONAL_SECRETS_PATH` to use a different local checkout. The Home Manager app activates after building, and `build-switch` performs a system switch. The wrappers preserve explicit `--override-input personal-secrets ...` arguments and add `--no-write-lock-file`, so the local path is not written to `flake.lock`. The path is resolved from the invoking user's `HOME` before `sudo` is run for a system switch; no `sudo`-preserved `HOME` is needed. The local checkout must be readable by the Nix daemon/root for a switch. These are local opt-in conveniences: raw Nix commands, CI, Indium, and work profiles are unchanged and do not get the personal override.

`nix run` evaluates the outer app before its script can add an input override to the inner build. This flake keeps app discovery independent of secrets, but on an older checkout that still reports the Rhodium secrets assertion before the app starts, pass the override to the outer command as an immediate workaround (the app script may also add the same local override to its build):

```sh
nix run --no-write-lock-file \
  --override-input personal-secrets "path:$HOME/workspace/nix/nix-secrets" \
  .#build -- rhodium
```

## Use Attic in CI

Pushes and manual runs on `main` read from the private `system` cache when the `attic-main` environment has an `ATTIC_READ_TOKEN` secret. Give this token only `--pull system` access. Pull requests, other branches and runs without the token use public caches only. To test reads without publishing, manually run Check Nix Flake on `main` with profiling enabled.

The native check jobs can publish Indium and Rhodium system and Home Manager closures to the private `system` cache. Publication runs after the native checks pass, only on a push to `main` with the repository variable `ATTIC_PUBLISH=true`. A failed upload fails that job. PRs and manual runs do not publish. Rhodium CI uses the public SOPS fixture: matching dependencies are reusable, but its top-level output can differ from your real host. Do not activate the CI fixture build.

Before enabling uploads:

1. Verify the cache's upstream signing-key filter includes `cache.nixos.org-1` and the other public caches you use, so the first closure upload does not mirror public packages into R2. Review R2 usage after the first run.
2. In GitHub, create the `attic-main` environment and restrict its deployment branches to `main` only (no tags). Protect changes to `main` and the workflow. Keep the writer out of repository-wide secrets and the `checks` environment.
3. From the producer checkout with the Fly Machine running, install a scoped writer as an environment secret. In Bash, with tracing off:

   ```bash
   set +x
   token=$(./scripts/attic-admin token-ci github-actions '30 days' system) &&
     test -n "$token" &&
     printf '%s' "$token" | gh secret set ATTIC_TOKEN --repo ELD/nixos-config --env attic-main
   unset token
   ```

4. Set the **repository** Actions variable `ATTIC_PUBLISH` to `true` and push the workflow to `main`. Renew the secret before expiry. Set the variable to `false` to pause uploads without disabling checks.
5. On Rhodium, choose a path in the macOS job's publication summary that is absent locally. Run `nix-store --store daemon --realise "$p"` with `p` set to that full path. Confirm Nix reports copying it from the Attic URL. Realising a path does not activate it.

## Build, check, and switch

The flake advertises the Numtide cache through `nixConfig`. On local commands, allow these settings with `--accept-flake-config` (or accept Nix's prompt); host configuration also persists the cache after activation. Run the commands from the checkout (only the optional `-editable` outputs require it at `~/.nixos-config`):

```sh
nix develop                         # development tools
nix run .#check                     # local Rhodium check with personal-secrets override
nix run .#build -- rhodium          # Rhodium system build with personal-secrets override
nix run .#build-hm                  # Rhodium Home Manager build and activation
nix build '.#nixosConfigurations."indium@x86_64-linux".config.system.build.toplevel'
nix build '.#homeConfigurations."edattore@aarch64-darwin".activationPackage'
nix build '.#homeConfigurations."edattore@x86_64-linux".activationPackage'
```

Switch a full host with its native tool:

```sh
nix run .#build-switch -- rhodium  # Rhodium build and system switch with personal-secrets override
sudo nixos-rebuild switch --flake '.#indium@x86_64-linux'
```

For standalone Home Manager, install/use the Home Manager CLI and run the output for your platform:

```sh
home-manager switch --flake '.#edattore@aarch64-darwin' # store-backed
home-manager switch --flake '.#edattore@x86_64-linux'   # store-backed
# For live-editable Neovim/Ghostty files, prepare the checkouts below and use:
home-manager switch --flake '.#edattore-editable@aarch64-darwin'
home-manager switch --flake '.#edattore-editable@x86_64-linux'
```

CI runs `nix flake check` on Linux and macOS. Since Rhodium opts into a private input, CI supplies `tests/fixtures/personal-secrets`, which contains encrypted placeholders for the keys Rhodium declares. The macOS build validates those keys without fetching personal secrets, decrypting the fixture, or activating it. The flake also exposes a `formatter` (`nix fmt flake.nix`) and checks for nixfmt, deadnix, statix, Actionlint, and ShellCheck. ShellCheck currently treats errors as failures; warnings in older scripts remain to be cleaned up. The update workflow uses `nix flake check --all-systems --no-build --no-write-lock-file` with that same CI-only path as an evaluation-only lock-file preflight.

## Editable and immutable files

By default, Home Manager files come from the flake source in the Nix store. Edit this repository and activate a new generation; do not edit generated files in `~/.config`.

The `-editable` outputs set `local.editableConfigRoot` to `~/.nixos-config` for Ghostty's config/themes. Neovim is independent: `programs.azithro.editableConfigPath` points to `~/.nixos-config/checkouts/azithro`. Both paths are derived from the host home directory, not a Darwin/Linux-specific prefix. Override either option separately for another layout; changing Ghostty's root does not move Azithro. Full host configurations use the store-backed defaults unless their Home Manager user sets these options too.

Azithro is an independent Git repository, not a new submodule. The nested editable checkout is ignored by this repository. On another machine, prepare it before using an editable output:

```sh
mkdir -p ~/.nixos-config/checkouts
git clone https://github.com/ELD/azithro.git ~/.nixos-config/checkouts/azithro
# Alternatively, if that destination is absent, link an existing Azithro checkout:
# ln -s /absolute/path/to/azithro ~/.nixos-config/checkouts/azithro
```

Store-backed outputs use the `azithro` non-flake input pinned by `flake.lock`; editable outputs use the local runtime files but still import the Home Manager module from that pinned input. Local edits to the Nix module therefore need an explicit input override or publication/lock update to take effect. Commit/push Azithro changes separately, then update this flake's input. Ghostty shaders remain pinned in both modes.

### Updating Azithro

`flake.lock` pins Azithro to `e28756de7e391f59740f19934d2a30eb93571e91`; the old SigmaVim input has been removed. To upgrade to the latest published Azithro revision:

```sh
cd ~/.nixos-config
nix flake update azithro
# Review/commit flake.lock; then evaluate/build the intended host/Home Manager outputs.
```

The developer-tools update workflow now includes `azithro`. It updates the config input, not the plugin manifest itself. Neovim must provide `packlockfile` (compatible Neovim 0.13+ nightly); the existing nightly overlay/package selection is preserved.

Nix owns the config and external tools; ZPack/native `vim.pack` owns plugins. Editable mode writes the checkout's tracked `nvim-pack-lock.json`. Store-backed mode seeds a writable lock under `~/.local/state/nvim` once and preserves subsequent updates. The managed wrapper uses `NVIM_APPNAME=nvim`. Use `:AzithroLockExport[!]` to export changes to a writable checkout; use `:AzithroLockRefresh[!]`, **restart**, then `:ZPack restore` to adopt the deployed manifest. A Nix rollback alone does not roll back mutable plugins. See Azithro's `NIX-READINESS.md` and `nix/README.md` for validation and activation gates; no activation has been performed by this wiring change.

### Retiring SigmaVim

The old `modules/shared/config/sigmavim` submodule, `.gitmodules` entry and checkout SSH credentials are intentionally retained while its working tree contains uncommitted work. It is no longer imported or deployed. After recovering/committing that work and validating Azithro, retire the gitlink and `.gitmodules` registration in a separate reviewed change. Then remove recursive submodule checkout and the `GHA_DK` dependency from CI if no other submodules need them. Do not delete or deinitialize the dirty checkout during cutover preparation.

SSH agent forwarding is off by default. For a host that needs it, use `ssh -A host` for that connection or add a named `Host` entry with `ForwardAgent yes` in `~/.ssh/config_external`. Do not enable it for `Host *`.

## Bootstrap and recovery

There is no supported one-command installer. The old `apply` scripts were removed because they rewrote files indiscriminately and expected an obsolete flake layout. For a new or recovered machine:

1. Install Nix with flakes enabled, then clone this repository with its submodules, for example:
   `git clone git@github.com:ELD/nixos-config.git ~/.nixos-config`. Initialize the legacy SigmaVim submodule only if you need it. Choose any location for store-backed Home Manager outputs; the `-editable` outputs use `~/.nixos-config` and require the separate Azithro checkout described above.
2. For Rhodium's opted-in secrets, confirm SSH access to the personal secrets repository and initialize the YubiKey/GPG and sops setup. App discovery and other hosts do not need that repository, but evaluating/building Rhodium's full system requires its configured ciphertext file. The local Darwin apps above supply the local input path without writing it to `flake.lock`.
3. Only when opting into personal secrets, restore `/var/lib/sops-nix/key.txt` before activating the host; work defaults to a different key file (see above). Indium currently declares no sops secrets.
4. Run `nix run .#check` on Rhodium (or pass the secrets input explicitly to a raw `nix flake check`), build the target, and then use the native switch command above. For a raw check, use `nix flake check --no-write-lock-file --override-input personal-secrets "path:$HOME/workspace/nix/nix-secrets"` when checking Rhodium.

For a fresh NixOS install, `modules/nixos/disk-config.nix` still contains `/dev/%DISK%`. Replace that placeholder with the intended device (prefer `/dev/disk/by-id/...`) and review the partition layout before building or using disko. Disko **erases the selected disk**. The host configuration is specific to Indium; do not run it against another machine without reviewing its hardware and boot settings. A repeatable `nixos-anywhere` installer is a future task, not a working command yet. For a bad generation, keep the previous generation and use `darwin-rebuild switch --rollback`, `nixos-rebuild switch --rollback`, or the Home Manager generation list/rollback commands. Restore SSH and sops access before attempting another switch.

## CI credentials and updates

- `GHA_DK` is an SSH private key still used by Actions checkout for the legacy SigmaVim submodule; remove that requirement as part of the separate retirement change. Default flake checks do not access a secrets repository. Grant it read-only access; GitHub deploy keys cannot be shared between repositories. Eric alone rotates this key by adding a replacement public key, updating the Actions secret, verifying CI, and revoking the old key. Never commit the private key.
- `REPO_ACCESS_TOKEN` is a fine-grained token for the update workflow to push its branch and open/label a PR. Grant repository Contents, Pull requests, and Issues read/write access. It is separate from `GITHUB_TOKEN` so the resulting PR can run checks.

Checks run for pushes to `main` and pull requests on Linux and macOS. Detailed profiling is off by default. For a manual check run, select **Enable detailed Nix check profiling and diagnostics** in Actions, or run:

```sh
gh workflow run check.yml -f enable_profiling=true
```

The input sets the job environment variable `NIX_CI_PROFILE`. For push/PR runs, set the repository Actions variable `NIX_CI_PROFILE` to `true` to opt in; unset it or set it to `false` to disable profiling. Manual runs always honor their checkbox, even when that repository variable is enabled. Profiling includes the native-check dry run, timestamped event artifact, and timing summary; the full event stream is not echoed to the console.

Both Nix workflows configure Numtide's public cache independently of profiling. Local flake commands can opt into the same cache with `--accept-flake-config`, and switching either host persists its cache settings.

Scheduled input updates run Monday (core), Wednesday (Homebrew), and Friday (developer tools); the same groups can be selected with `workflow_dispatch`. The updater tests each new lock file before opening an independent PR. If two PRs change `flake.lock`, re-run or rebase the second after the first merges.
