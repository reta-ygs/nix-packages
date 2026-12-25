# Nix packages

Nix flake for CLI packages built from official upstream distributions.
This repository publishes Nix definitions, not binaries.

| Package | Systems | Upstream metadata |
| --- | --- | --- |
| `antigravity-cli` | Linux x86_64 | Google Antigravity updater manifest |
| `aperture-cli` | Linux x86_64 | Tailscale Aperture CLI GitHub releases (`tailscale/aperture-cli`) |
| `awscli2-macos` | macOS aarch64 | AWS CLI Git tags and Apple-signed AWS installer |
| `claude-code` | Linux x86_64/aarch64 and macOS aarch64 | Anthropic Claude Code release manifest |
| `codex` | Linux x86_64 and aarch64 | OpenAI Codex GitHub releases (`openai/codex`) |
| `gencode` | Linux x86_64 | npm `@genspark/gencode-linux-x64-baseline` |
| `genspark-cli` | Linux x86_64/aarch64 and macOS aarch64 | npm `@genspark/cli` |
| `genteam-computer` | Linux x86_64/aarch64 and macOS aarch64 | GenTeam Computer release manifest |
| `herdr-core` | Linux x86_64 and aarch64 | herdr-core release manifest |
| `linear-local-coding-worker` | Linux x86_64 and aarch64 | Linear signed `prod` channel manifest |
| `orca-server` | Linux x86_64 | Orca GitHub releases (`stablyai/orca`) |
| `pi-coding-agent` | Linux x86_64/aarch64 and macOS aarch64 | npm `@earendil-works/pi-coding-agent` |
| `pi-roam` | Linux x86_64/aarch64 | Pi Roam stable release manifest (server, Node with esbuild, and pi-env daemons) |
| `sakana-code` | Linux x86_64 | Sakana AI stable CLI feed and archive checksum |
| `supabase-cli` | Linux x86_64 | Supabase CLI GitHub releases |
| `surrealdb` | Linux x86_64 and aarch64 | SurrealDB GitHub releases (`surrealdb/surrealdb`) |

```sh
nix run github:reta-ygs/nix-packages#herdr-core -- --version
```

To use the packages in another flake and share its nixpkgs pin:

```nix
inputs.nix-packages = {
  url = "github:reta-ygs/nix-packages";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

Use `inputs.nix-packages.packages.${system}.herdr-core` or select another package from the table.
Update the `nix-packages` flake lock entry with `nix flake update nix-packages` or Renovate lock file maintenance.

## Updates

The **Update packages** workflow checks each upstream daily and can also be run for a single package.
For Linux packages, the workflow verifies the new download and runs a native build and install checks before opening a PR.
For `awscli2-macos`, Linux CI checks the pinned archive hash, extracts the installer without executing it, checks for arm64 executables, and inspects the bundled `GetScopedCredentials` command model.
Genspark CLI and Pi (`pi-coding-agent`) updates also regenerate their npm lockfile and Nix dependency hash without running npm install scripts.
The repository requires **Package checks** against the current `main` before merge; a failed update does not affect consumers until a new revision is merged and selected in their lockfile.
Package update PRs are merged manually.
The update workflow explicitly dispatches **Checks** on its branch because pushes and pull requests made with `GITHUB_TOKEN` do not trigger `push` or `pull_request` workflows.
Maintainers can rerun **Checks** on an update branch if its check run is missing.
If `main` has advanced, first update the branch with the latest `main`, then run **Checks** on the new head; rerunning checks on a stale head is not sufficient.

### Verify an AWS CLI candidate on macOS

Before merging any change to `awscli2-macos`, check out the candidate on an Apple Silicon Mac and run:

```sh
installer=$(nix build --no-update-lock-file --no-link --print-out-paths .#awscli2-macos.src)
bash scripts/verify-awscli2-macos "$installer" && nix build --no-update-lock-file --no-link .#awscli2-macos
```

The first check verifies the Apple Developer ID signature against the AWS team ID.
The Nix build runs `aws --version` and checks that the packaged CLI recognizes `GetScopedCredentials`, without using AWS credentials or calling the service.
Linux CI does not replace these checks.

## Repository security

This is a public, maintainer-operated repository, not an open contribution project.
Pull request creation is restricted to collaborators, and Issues, Discussions, Wiki, and Projects are disabled.
Public read access and forks remain available.

**Checks** runs on `pull_request` events, pushes to `main`, and authorized manual/API dispatches (`workflow_dispatch`), with read-only `contents: read` permissions.
Fork pull requests from outside contributors remain gated by the repository's pull request creation policy and GitHub's external-contributor approval policy.
Third-party Actions must be pinned to full commit SHAs.
The `main` branch protection applies to administrators, requires up-to-date **Package checks**, and forbids force pushes and branch deletion.

Human write/admin access is reserved for the repository owner; untrusted contributors must not receive write access.
Any GitHub App or workflow granted write permissions is also trusted automation.
The external-contributor approval policy applies to fork pull request workflows only, not same-repository pushes or manual dispatches.
A repository writer can change branch workflows and request additional token permissions; branch-local actor checks and read-only permission declarations do not isolate an untrusted writer.

Package update preparation has read-only repository access and runs separately from publication.
The publication job has write permissions to create an update branch and PR and dispatch checks, but does not execute the candidate package.
GitHub's combined Actions permission to create and approve PRs remains enabled because automatic PR creation requires it; the workflows do not approve or merge PRs.
Upstream checksums establish artifact integrity, not that an upstream release is harmless.

A collaborators-only interaction limit is also applied as a temporary additional restriction.
GitHub limits its duration to six months; it expires unless renewed.
The PR creation policy and external-contributor workflow approval policy do not depend on that temporary limit.
