> 📚 [MeoArch 主文档 / Master Doc](https://github.com/QwQdoge/MeoArch-os-workspace/blob/main/docs/MEOARCH_MASTER.md)：全部仓库地图、操作手册、Cloudflare 清单、全部文档链接。<!-- meoarch-master -->

## Workflow rules from the owner (override anything below)

- Commit directly on the repository's current/default branch (`main` unless the repo is deliberately on another working branch). Do not create feature branches or PR branches unless asked.
- After committing, push immediately. Do not ask for permission to commit or push, and do not leave finished work uncommitted or unpushed.
- Keep verification minimal: run only the quick check for the touched code (typecheck or the one relevant test). Do not run full suites or write extra tests unless asked.
- Do the whole task in one pass; do not stop to ask routine questions that have an obvious default.
- Never put secrets, tokens or credentials in code, logs or commits.
- **Repository-first testing & local zero-wait pacman dev sync (never patch VM/local installed files directly, and do NOT trigger GitHub Actions CI for routine dev testing):** Always make fixes in the owning Git repository, commit, and push to `main` first. Then verify on the VM/device by running `curl -fsSL https://raw.githubusercontent.com/QwQdoge/meo-repo/main/tools/meo-dev-local.sh | bash -s -- <component>` (pulls `main` directly on the machine, compiles locally with `makepkg`, updates the local `[meo-dev-local]` pacman repo, and installs via `pacman` with zero cloud wait). Do NOT trigger GitHub Actions (`dev-publish.yml` or `release.yml`) unless the user explicitly asks to publish a remote package or beta/stable release. Never hand-edit installed system files or local VM configs as a shortcut, because local-only edits hide unpushed or packaging bugs.

## MeoUI specification (read before UI work)

- People: https://meoarch.org/docs/ . Agents: https://meoarch.org/llms.txt , then the Markdown pages it lists; start with https://meoarch.org/docs/meoui/for-agents.md (decision tables and checklists).
- Window chrome and toolbar, where app settings live and their categories, About, and open-source credits: https://meoarch.org/docs/meoui/app-shell.md .
- The canonical source is this repository's `docs/design/` (plus `docs/api-lifecycle.md`, `docs/localization.md`). The site is generated from it: after changing these files, run `python3 scripts/build_docs.py` in meoarch-site and publish the site.

# MeoUI agent rules

## Start here

MeoUI is the shared, platform-neutral UI library. Before editing, inspect `git status`, the affected component/token, its nearest tests, and one comparable implementation when useful. Read only the docs/contracts needed for the change; do not perform a repository-wide audit by default.

Read `docs/api-lifecycle.md` before adding a replacement for an existing public control, reviving a legacy pattern, marking something experimental, or deleting/renaming public QML.

## Ownership

MeoUI owns reusable MD3 tokens, QML controls, patterns/layouts, motion primitives, accessibility/adaptive behavior, runtime tokens, and the Showcase.

Keep Plasma/KWin/DBus/system/package-manager behavior in meo-kde or the owning app. Consumers must import `MeoUI 1.0`; do not create private copies of shared controls.

Use `MeoTheme` semantic tokens, `MeoTheme.globalScale`, `MeoWindowMetrics`, existing motion primitives, and the established icon system. Do not hard-code a visual value when a suitable semantic token or shared primitive already exists.

Public components have a lifecycle classification. Deprecated compatibility APIs remain available for maintained consumers but are not preferred targets for new product work. Use `MeoDockedToolbar` for docked action-toolbar work (`MeoBottomAppBar` was removed; see the removal record in `docs/api-lifecycle.md`). Follow `docs/api-lifecycle.md` rather than deleting compatibility types opportunistically.

## Validation matrix

Run the narrowest relevant checks, then expand only when the public surface changed.

- Design-system/static usage:
  `python3 tools/verify-design-system-usage.py --mode library MeoTheme.qml MeoMotion.qml components widgets patterns`
- Normal Qt/QML change:
  `cmake --fresh -S . -B build -DCMAKE_BUILD_TYPE=RelWithDebInfo -DBUILD_TESTING=ON -DMEOUI_BUILD_SHOWCASE=OFF`
  `cmake --build build --parallel 2`
  `QT_QPA_PLATFORM=offscreen ctest --test-dir build --output-on-failure --timeout 60`
- Public QML export/catalog change: also run `python3 tools/verify-showcase-coverage.py`.
- Visible component/token/motion/layout behavior change: update the relevant Showcase sample and build/run the Showcase for visual inspection.
- Pure docs, test-only, packaging-only, or non-visible internal refactors do **not** require a full Showcase run unless they change a public/visible contract.

The Showcase coverage script proves catalog/sample coverage for public QML exports; it does not prove visual quality, C++ runtime behavior, assets, or real interaction.

## Cross-repository rule

If a requested change is generic and reusable, implement it here first. If it depends on Plasma, KWin, DBus, hardware, package management, or OS policy, keep that integration outside MeoUI and expose only the minimal generic UI/API needed here.

## Evidence and files

Distinguish static, offscreen, runtime, and manual visual acceptance. Never claim a level that was not run.

Keep maintained code contracts in `docs/`; project records belong under `$MEO_DOCS_ROOT/Projects/meo-ui/`. CI or direct CMake commands may use an ephemeral local build tree; retained build/install/validation/package output belongs under `$MEO_OUTPUT_ROOT/meo-ui/{build,install,validation,packages,tmp}/`. MeoUI's maintained tools may use their documented XDG-state fallback when `$MEO_OUTPUT_ROOT` is unset; otherwise do not invent machine-specific paths.

Preserve unrelated dirty work and avoid destructive cleanup.

## Quality standards (concise)

- **Code & resource reliability**: Compilation does not prove correctness. Check C++/Qt/QML object lifetimes, binding loops, invisible-item update leaks, duplicate signal/slot connections, timers, and repeated create -> use -> destroy -> recreate lifecycles. Use ASan/UBSan (`-fsanitize=address,undefined`) in debug/test builds only, never in Release.
- **UI/UX & accessibility**: Follow MeoUI / Material Design 3; prioritize intuitive interaction over decoration. Enforce consistency, state visibility, action feedback, clear affordance/navigation, error prevention/recovery, keyboard focus/navigation, screen-reader semantics, and contrast; support loading, empty, success, and error states.
- **Verification & reporting**: Run relevant static checks (`qmllint`, `clang-tidy`, design-system scripts), CTest, and visual/Showcase checks when public visuals change—never hiding warnings or failures. Report changes, checks executed (pass/fail), resource/a11y risks, and remaining gaps.

## MeoArch documentation map

- Docs site: https://meoarch.org/docs/ (MeoUI specification: app shell, settings pattern, page types, dynamic color, API lifecycle, localization). Agent entry points: https://meoarch.org/llms.txt and https://meoarch.org/docs/meoui/for-agents.md. The canonical source is the MeoUI repository `docs/`; if they disagree, the repository wins.
- Packaging and releases: https://github.com/QwQdoge/meo-repo - read its `AGENTS.md`, `docs/MEOARCH_IMPLEMENTATION_RUNBOOK.md`, `manifests/{beta,stable}/` and the "MeoArch repository release" workflow (https://github.com/QwQdoge/meo-repo/actions/workflows/release.yml).
- Release approval: the `sign-and-publish` and AUR jobs wait on the protected `release` Environment. After the owner confirms in chat, agents approve with `gh api -X POST repos/QwQdoge/meo-repo/actions/runs/<run>/pending_deployments -F environment_ids[]=<id> -f state=approved` (details in meo-repo `AGENTS.md`); the owner can also use Actions -> "Review deployments" -> `release`.
- Before tagging a component for release: its source archive must extract cleanly (no tracked build output such as `target/`, no absolute symlinks) and its CI must be green; tag the newest green commit.
- Other repositories: MeoUI (design system), meo-kde (Plasma shell), meo-ai (Meo AI), meo-api (cloud API), MeoArch-account (account app), MeoSettings, MeoArch-os-workspace (ISO/installer/repair), OmniStore, meo-login-manager, meo-repo (packages), meoarch-site (meoarch.org).

## Shared workspace rules (owner)

Source: the owner's local `projects/agent.md`, repeated here on purpose. These rules apply to every repository and win over generic caution in the rest of this file.

- "All repositories" means: the `projects` folder inside WSL Arch (`~/projects`), the Windows `projects` folder, and whatever `gh repo list QwQdoge` shows; confirm with `gh`.
- Reading a repository: `git pull` and `git push` first so it matches the cloud. If there are open PRs/branches, merge all of them. If a branch is large or needs a decision, ask once, then merge everything without asking again before each merge; after merging, ask whether to run tests. Exceptions: old dependency-bump branches and branches that are clearly unneeded.
- Work: update dependencies to the newest versions dynamically; only if a bug survives a real fix attempt, roll back and tell the user. Never create working branches: one shared workspace on the default branch, kept tidy. Push every piece of work to the cloud right away; always `git pull` then `git push`, no delay.
- Ask the user as little as possible: anything solvable by a simple attempt, or that matches the user's stated wishes, is done without asking. Ask only after repeated real attempts show the goal cannot be reached.
- Read every relevant document before working: local ones and https://meoarch.org/docs/ (agent entry: https://meoarch.org/llms.txt).
- Releases the owner asks for are authorized end to end (tag, manifest, dispatch, approve via `gh api .../pending_deployments`); do not stop for extra approvals.
- Never write personal or machine-specific details (usernames, absolute local paths, emails, VM or machine layout, secrets, resource ids) into repositories or published docs; keep them in local-only files (`~/.claude/CLAUDE.md`, the owner's local `projects/agent.md`).
