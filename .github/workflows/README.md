# CI/CD workflows

| Workflow | Trigger | Checks |
|---|---|---|
| `app-ci.yml` | PRs/main pushes touching `app/` or the workflow | Remote-data security tests and unsigned Debug build using the committed Swift lockfile, on the newest Xcode |
| `security.yml` | PRs/main pushes, weekly, manual | Full-history secret scanning and recurring dependency audits |
| `website-deploy.yml` | `website/` main pushes, manual | Clean install, Eleventy build and built-site verification, then GitHub Pages deploy |

Actions are pinned to commit SHAs. Dependabot proposes npm (website) and Actions updates.
Fork PR verification has read-only permissions and receives no deployment
identity. Original icon assets are GPL-3.0-only; no audio is bundled.

Outside pull requests are not accepted (see CONTRIBUTING.md), but forks can
still open them. Configure GitHub main protection with required app
and secret checks and no force pushes. Keep prod restricted to main, require a
deployment reviewer, and require approval before running workflows from
outside forks.
These account settings are separate from committed workflow files; verify the
check names against the current workflows when changing branch protection.

The macOS release is still archived/uploaded manually from Xcode; CI never
uploads to the App Store. The backend has its own private repository and CI.
