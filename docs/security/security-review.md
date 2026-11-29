# Security review: Statusline public-release hardening

**Review date:** 4 September 2026

**Scope:** tracked source, complete Git history, GitHub Actions workflows and archived
workflow logs, dependency manifests, release credentials and public repository settings.

## Summary

- Critical: 0
- High: 0 open, 2 resolved
- Medium: 0 unresolved, 1 time-bounded exception, 1 resolved
- Low: 1 operational recommendation

The source tree and maintainer-account controls are suitable for public distribution.
Repository-native security controls are enabled, and the one accepted dependency risk
is documented below with explicit reachability evidence, ownership and exit criteria.

## 12 October addendum: Dependabot alert 16

Scope: PR #97, relay development-tooling manifests, native image-library
regressions and the exact Wrangler update. This is not a whole-application
audit, a production deployment or evidence of exploitation.

### [HIGH — corrected in candidate] Sharp/librsvg tooling dependency

- **Category:** OWASP A06 Vulnerable and Outdated Components; CWE-416.
- **Affected files:** `services/relay/package.json` and
  `services/relay/package-lock.json`, resolving Sharp `0.35.4`.
- **Advisory:** [GHSA-wq5f-xc86-pv6w](https://github.com/lovell/sharp/security/advisories/GHSA-wq5f-xc86-pv6w).
  Sharp below `0.35.5` includes affected librsvg. Under runtime-specific
  conditions, malicious SVG processing can cause memory corruption and possible
  code execution on glibc-based Linux.
- **Reachability:** The package belongs to Wrangler/Miniflare development
  tooling. Statusline's production Worker handles encrypted JSON, not image
  transformations. This limits application exposure but does not eliminate
  developer/CI supply-chain risk.
- **Correction:** Wrangler `4.149.0` resolves Miniflare
  `5.20261006.1-alpha`, which requests Sharp `0.35.5` upstream. Remove the
  temporary `miniflare.sharp = "0.35.4"` override and regenerate the lockfile;
  keeping it would defeat the upstream fix. No forced audit downgrade is used.
- **Regression policy:** Check all locked Sharp copies and the loaded native
  version against the `0.35.5` security floor, retaining the libheif
  `1.23.2` floor and adding librsvg `2.63.2`. Benign generated AVIF and SVG
  conversions exercise the real native library without untrusted input.
- **Local verification:** Clean Node `26.9.0` / npm `11.19.1` install and
  full audit report zero known npm vulnerabilities. All 75 relay tests and
  TypeScript pass. The loaded libraries are Sharp `0.35.5`, libheif
  `1.23.5` and librsvg `2.63.2`. All five migrations apply to a fresh
  local-only D1 database, and dry-run packaging succeeds. No exploit was run.
  Fresh PR CI remains the merge gate; confirm the GitHub alert is fixed after
  merge rather than manually dismissing it.
- **Compatibility boundary:** No relay routes, roles, encryption, pairing,
  migration source, production configuration or signing gates change. Remote
  Cloudflare provisioning and physical devices are outside this tooling review.
- **Owner:** `@arvivares`; maintain the regression floors when future advisories
  require a newer upstream version.

Primary sources: [Wrangler 4.149.0 release notes](https://github.com/cloudflare/workers-sdk/releases/tag/wrangler%404.149.0)
and the Sharp advisory linked above. The 10 September record below is historical;
its original Sharp `0.35.4` fix is superseded by this addendum.

## 10 September addendum: Dependabot alert 2

This targeted review identified a high-severity development-tooling dependency
finding and validated its fix in the 0.1.15 candidate. It is not a new full
security audit or evidence of exploitation. The tooling hold is lifted for
candidate validation; public tagging still requires the reviewed merge and
normal release preflight. GitHub's alert on main remains open until the fix is
merged and its dependency graph is rescanned; it has not been dismissed.

### [HIGH — fixed in candidate] Sharp/libheif in relay development tooling

- **Category:** OWASP A06 Vulnerable and Outdated Components; CWE-122.
- **Affected file at discovery:** `services/relay/package-lock.json` (`sharp 0.35.2`).
- **Original dependency path:** Wrangler `4.127.1` → Miniflare `5.20260828.0-alpha` →
  Sharp `0.35.2`, all in the development dependency graph.
- **Advisory:** [GHSA-rgj7-g3m4-5g8c](https://github.com/lovell/sharp/security/advisories/GHSA-rgj7-g3m4-5g8c),
  high severity (CVSS v4 8.9). Processing malicious image input through affected
  libheif code can lead to memory corruption and possible code execution under
  certain conditions on glibc-based Linux. Sharp versions below `0.35.4` are affected.
- **Reachability evidence:** Miniflare imports Sharp in its local image-transform
  implementation. Statusline configures D1 and rate-limit bindings, not Images,
  and the relay handles encrypted JSON snapshots rather than image processing.
  The generated Worker JavaScript contains no Sharp/Miniflare/libheif references.
  Sharp is not declared by the desktop, mobile or website apps. No current
  remotely reachable application path to the vulnerable decoder was identified.
  This does not prove that a developer/CI machine cannot be exposed by other
  tooling, future image transforms or untrusted code.
- **Scanner evidence before correction:** `npm audit` reported three high entries for the same
  dependency chain (Sharp, Miniflare, Wrangler), not three independent flaws.
  `npm audit --omit=dev` reports zero findings. No exploit was run.
- **Upgrade constraints:** PR #14 (`wrangler 4.129.0`) still resolves Sharp
  `0.35.2`. Registry metadata for Wrangler `4.130.0` / Miniflare
  `5.20260908.0-alpha` also pins `0.35.2`. Those updates alone do not fix this alert.
  Do not blindly use `npm audit fix --force`: its proposed Wrangler `4.15.2`
  downgrade is not an appropriate validated fix for the current configuration.
- **Approved correction:** A scoped `overrides.miniflare.sharp = "0.35.4"`
  keeps the patched native packages in the lockfile. The candidate also includes
  the Wrangler `4.129.0` update from PR #14, resolving Miniflare
  `5.20260903.0-alpha` and workerd `1.20260903.1`. Wrangler alone is not the fix.
- **Verification:** A clean `npm ci` and full `npm audit` complete with zero
  npm vulnerability findings. TypeScript and all 12 relay/tooling tests pass.
  The new regression tests check every locked Sharp copy and the scoped override,
  load Sharp `0.35.4` / libheif `1.23.2`, and encode/decode a benign generated AVIF
  entirely in memory. No untrusted image or exploit payload is used.
  Both migrations apply to a new temporary local D1. Wrangler dry-run packaging
  succeeds; a localhost workerd/D1 smoke test passes health, safe redirect,
  channel creation/claim, snapshot publication/read and channel deletion.
  These are local checks, not claims about a production deployment or incident.
- **Exit criteria/owner:** `@arvivares` should remove the override and its
  temporary exact-version guard once a validated upstream dependency resolves a
  patched Sharp, then rerun clean install, audit and relay compatibility checks.
  Check the GitHub alert after merge; do not dismiss it to suppress the finding.

### PR #14 compatibility review

- Reviewed head `aef2bd4f15e517fc778c9298270fe001e9ee4f33` in an isolated
  worktree. Its diff changes only the relay package manifest and lockfile.
  The original PR's relevant CI checks passed, but predate the Sharp advisory fix.
- Validated the **combined** candidate (Wrangler `4.129.0` plus patched Sharp)
  against the current relay source using the clean install and checks above.
  No dependency outside the Wrangler/workerd or Sharp/native-binary families
  changes version, and all resolved package URLs remain on registry.npmjs.org.
- No new compatibility blocker was identified in the paths Statusline uses.
  The worker's public API, migrations, bindings, credentials and production
  configuration are unchanged. Remote permission/provisioning behavior was not
  exercised by these local tests. The PR #14 update is included in PR #26 rather
  than merged independently without the security override.

## 7 September addendum: explicit Windows beta preview

### [MEDIUM — accepted] Windows previews lack Authenticode publisher trust

- **Category:** OWASP A08 Software and Data Integrity Failures.
- **Files:** `release.json`, `apps/desktop/scripts/windows-release-policy.mjs:5`,
  `apps/desktop/scripts/verify-windows-preview.ps1` and the release workflows.
- **Scope:** Targeted review of the changed artifact-policy code; this is not a new
  full dependency, authentication, relay or infrastructure audit.
- **Description and impact:** The maintainer explicitly requested public Windows
  previews while SignPath onboarding is pending. Windows cannot authenticate the
  publisher through Authenticode; SmartScreen or enterprise policy may block the files.
- **Controls:** An explicit beta-only policy rejects missing/unknown modes and stable
  publication. CI checks `NotSigned`, tests both installers and uploads only after smoke
  success. Public filenames and release notes disclose unsigned status. The signed tag,
  signed checksums and GitHub attestations bind the files to their source/run, but do not
  replace Authenticode. Linux, Apple and Android signing requirements are unchanged.
- **Recommendation and exit criteria:** Complete SignPath onboarding, select `signpath`
  in a reviewed version and verify both signing stages. Never silently fall back after
  signing failure, replace a published asset or advise users to disable protections.
- **Owner:** `@arvivares`; recheck at every release until the exception is retired.
- **Verification:** Regression tests cover policy validation, installer inventory,
  unsigned naming, recovery without relabeling and upload ordering. Native signature
  status and installer execution are additional Windows CI gates, not local macOS QA.

## Previously resolved findings

### [HIGH] The release-owner account lacked two-factor authentication

- **Category:** OWASP A07 Identification and Authentication Failures
- **Asset:** GitHub account `@arvivares`
- **Description:** The account owns the repository and can administer Actions secrets,
  signing workflows and public releases, but initially did not have 2FA enabled.
- **Impact:** A password or federated-sign-in compromise could become a source and
  software-supply-chain compromise.
- **Resolution:** On 4 September 2026, GitHub reported an authenticator app and passkey
  configured, recovery codes viewed and the active web sessions reviewed before the
  visibility change.
- **Ongoing control:** Keep recovery material offline, retain two independent methods and
  periodically review account sessions and security logs.

### [HIGH] Credential rotation bypassed the database protection limit

- **Category:** OWASP A04 Insecure Design
- **File:** `services/relay/src/app.ts`
- **Description:** Channel limits were keyed only by a bearer-token hash. An
  unauthenticated client could rotate syntactically valid tokens and force repeated D1
  authorization reads.
- **Impact:** A low-cost request stream could consume database operations and reduce
  relay availability.
- **Resolution:** A provider-level client limiter now runs before channel and bearer
  parsing. It keys on a SHA-256 digest of the Cloudflare source address and returns `429`
  with `Retry-After` before store access. Per-credential limits remain in place.
- **Verification:** Automated tests confirm that the credential limiter and store path
  are not reached when the client limiter rejects a request.

### [MEDIUM] Persistent invocation logging conflicted with the privacy posture

- **Category:** OWASP A09 Security Logging and Monitoring Failures
- **File:** `services/relay/wrangler.jsonc`
- **Description:** Worker observability enabled persistent invocation logs with request
  metadata while the product is designed to minimize operational data retention.
- **Impact:** Provider logs could retain more request metadata than the published privacy
  model intends.
- **Resolution:** Persistent invocation logging is explicitly disabled. Error responses
  remain generic, and application logging does not write tokens, payloads, channel IDs or
  source addresses.

## Accepted dependency risk

### [MEDIUM] Tauri's Linux GTK 3 stack resolves an affected `glib` release

- **Category:** Third-party dependency / memory safety
- **Advisory:**
  [RUSTSEC-2024-0429](https://rustsec.org/advisories/RUSTSEC-2024-0429.html) /
  [GHSA-wrw7-89jp-8q8g](https://github.com/advisories/GHSA-wrw7-89jp-8q8g)
- **Scope:** Linux only; the deployed Tauri 2.12.2 line resolves GTK 3 and `glib` 0.18.5. Windows and
  macOS builds do not compile this dependency.
- **Reachability:** The affected API is limited to `glib::VariantStrIter`. Neither
  Statusline nor its resolved runtime dependencies call `VariantStrIter` or
  `array_iter_str`; matches outside the API definition occur only in `glib`'s own tests
  and documentation.
- **Constraint:** The previous GTK 0.18 bindings require `glib ^0.18`, while the first
  patched release is 0.20.0. Tauri 2.13.0 now supplies GTK 0.19 bindings with
  `glib` 0.22.11, independently of the pending GTK 4 migration. The dialog plugin's
  default GTK backend must be replaced by its supported XDG Portal feature to
  avoid pulling the old GTK bindings back into the graph.
- **Decision:** Accept the currently unreachable crash risk rather than vendor the GTK
  stack, depend on an unmaintained fork or falsify package versions. Dependabot remains
  enabled and the alert is dismissed as tolerable risk with this evidence.
- **Owner and review:** `@arvivares`; review by 4 December 2026 or immediately after a
  stable Tauri GTK 4 release.
- **Exit criteria:** Upgrade to a Tauri release resolving `glib >=0.20.0`, rebuild and
  smoke-test all Linux packages, then remove this exception. Progress is tracked in
  [issue #7](https://github.com/arvivares/statusline/issues/7).

Candidate validation on 29 November 2026 resolves only `glib` 0.22.11 in the complete
Cargo lockfile and the Linux dependency tree, using Tauri 2.13.0, tauri-build 2.8.0
and the existing dialog plugin with `default-features = false` and `xdg-portal`.
The Linux packages declare the portal, GTK backend and Zenity dependencies. A
separate validation workflow builds unsigned Linux installers, checks their
frontend IPC on Ubuntu 22.04 and 24.04, and tests native file selection and
cancellation on the build runner. The advisory exception remains open until the
candidate's platform and installer checks are complete; dependency resolution
alone does not certify its rendering, signing or installation behavior.

## Operational recommendation

### [LOW] Worker-level limits do not protect the Workers invocation quota

- **Category:** Availability and cost control
- **Asset:** Cloudflare Workers deployment
- **Description:** Rate-limit bindings execute after a request invokes the Worker.
- **Impact:** They protect D1 and application work but cannot stop abusive traffic from
  counting against the Workers request quota.
- **Recommendation:** Use a stable custom domain with edge/WAF controls, provider quota
  alerts and capacity headroom before broad distribution.

## Passed checks

- Gitleaks 8.30.1 scanned the complete 46-commit pre-publication history with no secret
  findings. The tracked-tree scan found no OpenAI keys, private keys, pairing links,
  signing credentials or hardcoded production credentials.
- Archived logs from all 35 GitHub Actions runs that existed at audit time were scanned.
  Nine generic matches were manually confirmed as public certificate fingerprints or
  digests, not credentials.
- The only generic match in an ignored local build cache was compiler metadata inside a
  Rust `target` artifact; it is neither a credential nor tracked by Git.
- `npm audit --audit-level=low` reported zero known vulnerabilities for both
  `apps/desktop` and `services/relay`.
- Dependabot's Cargo graph was reviewed after publication. Its sole finding is the
  bounded, unreachable Linux exception recorded above; no unexplained dependency alerts
  remain open.
- D1 operations use bound parameters rather than interpolated user input.
- Publisher, pairing and reader credentials are random, role-separated and stored by the
  relay only as SHA-256 hashes.
- Pairing credentials expire after ten minutes; channels expire after thirty days
  without publication; monotonically increasing sequences reject stale replay.
- Request bodies, token formats, channel IDs and ciphertext sizes are bounded and
  validated. Public errors do not expose stack traces or database details.
- All third-party GitHub Actions are pinned to full commit SHAs. Workflows do not use
  `pull_request_target`, checkout credentials are not persisted, and default repository
  permissions are read-only.
- Write access is limited to the three desktop release jobs that create or attach release
  assets. Pull-request and ordinary branch workflows remain read-only.
- Public repository controls enable Dependabot alerts and security updates, secret
  scanning with push protection, and private vulnerability reporting. GitHub validity
  checks and non-provider secret patterns are not available on the current plan.
- Required pull-request checks always report a result: repository quality runs for every
  pull request, while Android compilation is skipped successfully unless Android or the
  shared protocol changed.
- Android signing material is excluded from Git and consumed only through GitHub Actions
  secrets. Signed APK/AAB outputs are verified and accompanied by SHA-256 checksums; the
  temporary keystore is removed in an `always()` step.
- Public Linux verification material contains only the OpenPGP public key. macOS and
  Android private signing material remains outside the repository.

## Publication gate

### Companion 0.1.23 follow-up — 15 September 2026

The focused discovery/display review found no open high or critical issue.
This is a scoped source review, not an independent audit or live Windows/Linux
account certification. Full findings and residual limitations are recorded in
the [Antigravity security review](antigravity-security-review.md).

- **Medium, mitigated — account/source substitution:** desktop
  `src-tauri/src/antigravity.rs:349` persists first discovery before collection;
  legacy manual selections and disabled services remain unchanged.
  **Recommendation:** retain source-pinning and migration regression tests.
- **Medium, mitigated — implicit executable lookup:** desktop
  `src-tauri/src/antigravity.rs:323` limits automatic lookup to conventional
  installation roots, not arbitrary project PATH entries.
  **Recommendation:** keep custom paths explicit and record Windows/Linux
  publisher-verification limitations.
- **Low, checked — display versus publisher boundary:** desktop
  `src/provider-focus.ts:24` and `src/main.ts` build rows with text content and
  change local focus without publishing Google data. The relay protocol,
  publisher implementation and encryption fixture have no diff.
  **Recommendation:** preserve this boundary when adding mobile providers.

The desktop npm audit reports zero known vulnerabilities; dependency lockfile
changes are limited to the application's version. Native release signing and
platform checks remain mandatory CI gates. Windows continues to be disclosed
as an unsigned preview, not a trusted Authenticode publisher.

The source-publication, account-security and repository-visibility gates are complete.
Applied GitHub controls and the remaining binary-release gates are maintained in the
[public repository launch checklist](../release/public-repository-checklist.md).

### SignPath action v3 review — 21 September 2026

Scope: Dependabot PR #68, the two signing-action references, their release
preflight and the exact upstream v2-to-v3 diff. This is a targeted source review,
not a new whole-application audit or a live signing certification.

- **Info, resolved — stale integrity guard** (`apps/desktop/scripts/check-release.mjs:758`,
  OWASP A08): Dependabot updated the workflow but left the guard requiring the old
  SHA. Update both to reviewed commit `f6d04783b4569d051e0c80105fe66e82819d0092`;
  retain the full-SHA requirement instead of accepting a mutable major tag.
- **Info, reviewed — connector endpoint change** (`.github/workflows/desktop-installers.yml:559`
  and `:610`, OWASP A02/A08): the official action changes its default from
  `githubactions.connectors.signpath.io` to
  `pipelineconnector.connectors.signpath.io/GitHubActions/GitHubCom`, both HTTPS.
  Inputs, artifact IDs, outputs, token handling and the Node 24 action runtime
  remain compatible in the inspected diff. No new repository permissions or
  custom endpoint/token overrides are introduced.
- **Info, remaining operational gate** (same signing stages): no approved live
  SignPath signing request was performed. Windows still uses the explicit
  `unsigned-preview` release profile. Before enabling Authenticode, validate the
  account/project/policy with the new connector, both signing stages, returned
  publisher identity and clean-machine installation. This update does not issue
  a certificate or make existing Windows installers trusted publishers.

No new critical or high finding was identified in this scoped diff. Regression
checks in `scripts/dependabot-policy.test.mjs` cover both exact action pins,
explicit Windows signing opt-in, artifact-ID inputs, bounded waits, temporary
output locations and the unchanged read-only default permissions. Existing
signature verification and release inventory gates remain in place. No agent
credentials, mobile pairing, encryption, API routes or database migrations change.

Reviewed primary sources: [v3.0 action manifest](https://github.com/SignPath/github-action-submit-signing-request/blob/f6d04783b4569d051e0c80105fe66e82819d0092/action.yml)
and [complete upstream comparison](https://github.com/SignPath/github-action-submit-signing-request/compare/c92b958760219087e01f8d67a1669ed57afe2627...f6d04783b4569d051e0c80105fe66e82819d0092).

### SignPath action v3.1 review — 29 November 2026

Scope: Dependabot PR #142, the upstream action manifest and bundled signing workflow,
HTTP client and artifact downloader. This targeted review does not certify every
bundled third-party module or replace a live signing test.

- **Info, resolved — stale integrity guard** (OWASP A08): update the release
  preflight and dependency-policy checks to the reviewed immutable commit
  `4a84eb4ad763290f059275786f2deed97c2c672b`. Both signing stages retain the
  explicit Windows signing opt-in, read-only permissions and artifact-ID inputs.
- **Info, reviewed — action compatibility:** v3.1 keeps Node 24, the HTTPS connector
  endpoint and the inputs used by Statusline. It switches its bundled client to
  fetch with bounded retries and timeouts and removes the `signpath-api-url`
  output, which Statusline does not consume. The workflow retains its one-hour
  wait limit, temporary output directories and independent signature checks.
- **Info, remaining operational gate:** Windows remains `unsigned-preview`.
  No signing request or production release was triggered by this update. Validate
  both live signing stages, returned publisher identity and clean-machine
  installation before enabling the SignPath profile.

No new critical or high finding was identified in the inspected signing paths.
The exact-pin policy checks remain enforced; agent credentials, mobile pairing
and relay contracts are outside this change.

Reviewed primary sources: [v3.1 action manifest](https://github.com/SignPath/github-action-submit-signing-request/blob/4a84eb4ad763290f059275786f2deed97c2c672b/action.yml),
[bundled action](https://github.com/SignPath/github-action-submit-signing-request/blob/4a84eb4ad763290f059275786f2deed97c2c672b/index.js)
and [upstream comparison](https://github.com/SignPath/github-action-submit-signing-request/compare/f6d04783b4569d051e0c80105fe66e82819d0092...4a84eb4ad763290f059275786f2deed97c2c672b).
