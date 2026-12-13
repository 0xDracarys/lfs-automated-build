# LFS GitHub-hosted build — proven path (13 Dec 2026)

Thesis site: https://lfs-learning-platform.vercel.app
Repo: https://github.com/0xDracarys/lfs-automated-build
Workflow: `.github/workflows/lfs-build-github.yml` (GitHub-hosted `ubuntu-latest`, free)

## Proven run

- Run #6, ID `49028470837`, BUILD_ID `github-auto-6`
- Started 2026-12-12 23:28 EET, finished 2026-12-13 00:30 EET — **1h02m18s measured**
  (Full build step 57m15s). This replaces all earlier estimates (45–90 min and
  2–4 h were both guesses; 1h02m is the measured clean full build).
- Release: https://github.com/0xDracarys/lfs-automated-build/releases/tag/build-github-auto-6
  - `lfs-bootable-github-auto-6.iso` — 601.1 MiB
  - `lfs-system-github-auto-6.tar.gz` — 1049.9 MiB
  - `lfs-toolchain-github-auto-6.tar.gz` — 1071.5 MiB
  - `install-lfs-windows.ps1`, `README.md`, metadata (stale installer: still
    points at Firebase — use direct WSL import instead, see below)

## Verification (13 Dec 2026)

- **WSL**: system tarball imported on Sam's PC as distro `LFS-GitHub6`,
  booted and confirmed by Sam in the shell. Caveat: Windows drives do not
  mount inside (no drvfs integration in the image); system itself works.
- **ISO** (structure-verified on VM, NOT boot-tested — no qemu available):
  ISO9660 + Joliet + Rock Ridge, volume `LFS-12.0-CloudBuilt`, El Torito
  boot catalog present, initial entry bootable (0x88, no-emulation),
  `isolinux/isolinux.bin` + `ldlinux.c32`, `isolinux.cfg` references
  `/boot/vmlinuz-6.4.12` + `/boot/initramfs.img` — both present under their
  Rock Ridge names. Kernel is a valid bzImage (HdrS), initramfs is gzip
  cpio (newc), 11,595 entries, 1.45 GB unpacked (needs ≥2 GB RAM to boot),
  `/init` present (mounts proc/sys/dev, banner, execs login bash),
  `usr/bin/bash` and `usr/bin/gcc` present. SHA-256 of the ISO:
  `eccb5bd71088e94fc22451f9fb72b2402fe917ab3203e9b17979e9f9561f43d5`.
  No security labs inside (VulnBox was off for run #6).
- **Security labs**: none in run #6 — targets default to `none`.

## How a build is triggered

1. **workflow_dispatch** (Actions UI or API): inputs `build_id` (required),
   `user_id`, `basic_tools` (default true), `iso` (default true),
   `targets` (default `none`; e.g. `juice-shop,dvwa,webgoat`),
   `mode` (`smoke`|`full`, default `smoke` — always pick `full` for a
   real build).
2. **Push trigger**: pushing `.github/build-trigger` starts a full build
   with defaults (basic tools + ISO on, targets none,
   BUILD_ID `github-auto-<run_number>`). Added 12 Dec for autonomous
   retry; only repo writers can trigger it.

Outputs land in a GitHub Release named `build-<build_id>`; files ≥2 GiB
are split into `<file>.part-*` automatically. Firestore status updates
(`builds/{docId}`) happen only if repo secret
`FIREBASE_SERVICE_ACCOUNT_KEY` is set; without it the Release is the
source of truth.

## VulnBox build — proven run #7 (13 Dec 2026)

- Run #7, ID `49037508321`, BUILD_ID `vulnbox-20261213`, dispatched
  ~01:00 EET with `basic_tools=true, iso=true,
  targets=juice-shop,dvwa,webgoat, mode=full` — **succeeded in ~55 min**.
  Faster than run #6's 1h02m despite the labs layer: caches were warm
  from run #6, so do not quote 55 min as the cold-build time. Honest
  figures: cold full build 1h02m (run #6, measured); warm-cache build
  with labs ~55 min (run #7, measured).
- Release: https://github.com/0xDracarys/lfs-automated-build/releases/tag/build-vulnbox-20261213
  - `lfs-bootable-vulnbox-20261213.iso` — 630,288,384 bytes
  - `lfs-system-vulnbox-20261213.tar.gz` — 1,100,901,581 bytes
  - `lfs-toolchain-vulnbox-20261213.tar.gz` — 1,989,411,206 bytes
  - `vuln-labs-vulnbox-20261213.tar.gz` — 1,965,812,170 bytes
  - `install-lfs-windows.ps1` (still the stale Firebase version in this
    release; corrected GitHub-Releases version prepared locally at
    `hidden_files/upload-20261213/install-lfs-windows.ps1`, not yet
    uploaded), README + metadata files
- **Labs verification**: tarball listing confirms `opt/juice-shop`
  (51,587 entries), `opt/dvwa`, `opt/webgoat/webgoat-8.2.2.jar`,
  `usr/bin/vulnbox-start`. Then proven end-to-end on Sam's PC: system +
  labs tarballs downloaded, imported as WSL distro `LFS-VulnBox`, labs
  extracted into the distro root; `/opt` listing inside the distro shows
  `dvwa`, `juice-shop`, `mariadb-11.4.5-linux-systemd-x86_64`, `mysql`,
  `webgoat`, and `/usr/bin/vulnbox-start` present and executable. Sam
  checking the labs in WSL himself from 02:42 EET.
- **ISO check** (structure-verified on VM 13 Dec, NOT boot-tested — no
  qemu available): exact size 630,288,384 bytes, SHA-256
  `a79c7a311a5c2d8f66b78f14b82d2312b8f312be37a63fd8d84a17d059677e54`.
  ISO9660 volume `LFS-12.0-CloudBuilt`, El Torito boot record + catalog,
  initial entry bootable (0x88, no-emulation), `isolinux/isolinux.bin` +
  `ldlinux.c32`; `isolinux.cfg` boots `/boot/vmlinuz-6.4.12` with
  `initrd=/boot/initramfs.img rdinit=/init`. Kernel is a valid bzImage
  (HdrS), version string `6.4.12 (runner@…) #1 SMP PREEMPT_DYNAMIC
  Sat Dec 12 23:41:50 UTC` — built inside run #7. Initramfs is gzip
  cpio (newc), 11,596 entries, 1.45 GB unpacked (needs ≥2 GB RAM),
  `/init`, `usr/bin/bash`, `usr/bin/gcc` present. **No labs inside the
  ISO** — by design the ISO is built from the clean system before the
  VulnBox layer; labs ship only in `vuln-labs-*.tar.gz` for WSL import.

## Website linkage (code uploaded 13 Dec 2026, awaiting env only)

The platform already had a GitHub dispatcher; it pointed at the old
self-hosted workflow in smoke mode. Changes uploaded to GitHub main
13 Dec 2026 (with the VulnBox `-j4` patch):

- `lfs-learning-platform/lib/github-dispatch.ts` — workflow
  `lfs-build-selfhosted.yml` → `lfs-build-github.yml`, default mode `full`.
- `lfs-learning-platform/app/api/cloud-build/route.ts` — dispatch mode
  `"smoke"` → `"full"` when `BUILD_BACKEND=github`.
- `lfs-learning-platform/app/api/downloads/latest/route.ts` — downloads
  now read the newest GitHub Release first (public API, no token),
  falling back to the legacy GCS bucket.

Still needed from Sam (single blocker for live linkage):
Vercel env vars `BUILD_BACKEND=github` and `GITHUB_ACTIONS_TOKEN`
(fine-grained PAT, Actions: write + Contents: read, scoped to
`0xDracarys/lfs-automated-build`). Never commit or paste the token in chat.
Until then the site keeps the Cloud Run backend default and nothing breaks.

## VulnBox (security research boxes)

Enable per build: dispatch input `targets=juice-shop,dvwa,webgoat`
(sets `ENABLE_VULNBOX=true`, `VULNBOX_PACKAGES=...`). The layer
(`lfs-vulnbox.sh`) is non-fatal by design and runs after the clean
system snapshot + ISO, producing a second archive
`vuln-labs-<build_id>.tar.gz` (clean system + labs). Targets:
OWASP Juice Shop :3000, DVWA :80 (MariaDB+PHP+lighttpd),
WebGoat :8080 / WebWolf :9090 (JDK 17). Launcher inside the image:
`vulnbox-start` / `vulnbox-stop`.
Pre-scan 13 Dec: all download URLs live (200); `make -j12/-j8` in the
vulnbox script lowered to `-j4` for the 4-core runner (patched and
uploaded). Run #7 then proved the layer end-to-end (see above): no
disk or PHP cross-compile failure, all three targets landed. A failed
target only logs a warning, so always verify the labs tarball contents
before calling a build good.

## FINAL STATUS — 13 Dec 2026, ~05:00 EET (run #9, website build proven)

The full chain is proven end to end: submit on
https://lfs-learning-platform.vercel.app → GitHub Actions builds →
GitHub Release download → imported into WSL and running.

- **Run #9 SUCCEEDED**: build_id `web-uPlmd2pb6oCssNhgE7N6`,
  Actions run 49051540847, Full build **1h13m39s**, Release
  `build-web-uPlmd2pb6oCssNhgE7N6` published 04:49 EET.
  Build page: https://lfs-learning-platform.vercel.app/build/uPlmd2pb6oCssNhgE7N6
  Release: https://github.com/0xDracarys/lfs-automated-build/releases/tag/build-web-uPlmd2pb6oCssNhgE7N6
- Assets: ISO 601 MB, system tar.gz 1.03 GB, vuln-labs 1.84 GB,
  toolchain split 1.86 GB + 9.31 MB, `install-lfs-windows.ps1`,
  README/metadata.
- **WSL verified on Sam's PC**: imported as distro `LFS-Website`,
  terminal popped up. Labs HTTP 200: Juice Shop localhost:3000,
  WebGoat localhost:8080/WebGoat, **DVWA login page renders — PHP
  fix CONFIRMED** (DVWA was broken in run #7). Old `LFS-VulnBox`
  distro removed per Sam; only `LFS-Website` remains
  (Ubuntu/docker-desktop untouched).
- Path here: run #6 clean build 1h02m18s; run #7 VulnBox ~55m;
  run #8 failed on cache poisoning (libstdc++ `tzdb.cc` mutex —
  cached extracted trees mutated by run #7); cache fix (tarballs
  only, keys bumped, sanity check) applied; run #9 passed.
- Live flip done: fine-grained GitHub token, repo-scoped, no
  expiry, stored in Vercel only. Security check: no leaked secrets
  in repo/site/releases. Hardening uploaded: targets allowlist
  (blocks shell injection), build rate limit 3/hr/user, old
  self-hosted workflows + temporary build-trigger deleted.
  Build page shows real GitHub steps/logs — no dummy filler.
- Marketing Short: `~/workspace/shorts/lfs-marketing/out/lfs-marketing-short-vo.mp4`
  (45.2 s, 1080×1920, 60 fps, animated presenter, Jarvis voiceover).
- Known limits: ISO structure-verified, not boot-tested; labs ship
  in the WSL tarball, not the ISO; Windows drives don't mount
  inside the WSL distro (no drvfs).
