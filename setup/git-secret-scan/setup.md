# git-secret-scan setup

Scan git history and block pushes that contain likely API keys or credentials.

## Repo

Local skill at `~/.agents/skills/git-secret-scan/` (installed by agent or copied from this bootstrap).

## Install

```bash
./setup/git-secret-scan/setup.sh           # verify skill is present
./setup/git-secret-scan/setup.sh --hooks   # + pre-push hook in this repo
```

## Usage

```bash
# Full history audit
~/.agents/skills/git-secret-scan/scripts/scan-secrets.sh --history

# Commits not yet on origin/main
~/.agents/skills/git-secret-scan/scripts/scan-secrets.sh --range origin/main..HEAD

# Staged changes
~/.agents/skills/git-secret-scan/scripts/scan-secrets.sh --staged
```

## Optional

Install [gitleaks](https://github.com/gitleaks/gitleaks) for stronger detection:

```bash
brew install gitleaks
```

## If a real secret was committed

1. Revoke/rotate at the provider immediately.
2. Purge from history (`git filter-repo` or BFG Repo-Cleaner).
3. Force-push rewritten history after coordinating with collaborators.
4. Keep the pre-push hook enabled on all clones.

Skip hook once (emergency only): `GIT_SECRET_SCAN_SKIP=1 git push`
