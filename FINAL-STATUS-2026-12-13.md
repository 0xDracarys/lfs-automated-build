# LFS Learning Platform — Final Status (13 Dec 2026)

**Live site:** https://lfs-learning-platform.vercel.app
**Repo:** https://github.com/0xDracarys/lfs-automated-build

Build your own Linux From Scratch system from the browser: pick
packages, trigger a real build, download a bootable ISO or a
ready-to-run WSL system, optionally with VulnBox security labs
(OWASP Juice Shop, DVWA, WebGoat) baked in.

## Architecture

- **Frontend/API:** Next.js on Vercel (`lfs-learning-platform`).
- **Build backend:** GitHub Actions (free, GitHub-hosted runners),
  workflow `.github/workflows/lfs-build-github.yml`. The site
  dispatches the workflow with a fine-grained, repo-scoped token
  stored only in Vercel env (`BUILD_BACKEND=github`,
  `GITHUB_ACTIONS_TOKEN`).
- **Artifacts:** GitHub Releases — ISO, system tarball, vuln-labs
  tarball, toolchain (split if >2 GB), Windows installer script.
- **Status/logs:** build page reads real GitHub Actions steps and
  logs. No dummy progress or placeholder data anywhere.
- Google Cloud Run is retired (builds failed there; moved off
  Google entirely on 9 Dec 2026).

## Proven end to end (13 Dec 2026)

Submit on the website → GitHub Actions builds → Release download →
import into WSL → labs running.

- **Run #9** (website-submitted): build_id
  `web-uPlmd2pb6oCssNhgE7N6`, Full build **1h13m39s**, Release
  `build-web-uPlmd2pb6oCssNhgE7N6` published 04:49 EET.
  https://github.com/0xDracarys/lfs-automated-build/releases/tag/build-web-uPlmd2pb6oCssNhgE7N6
- Imported on Windows/WSL as distro `LFS-Website`; labs verified
  HTTP 200: Juice Shop `localhost:3000`, WebGoat
  `localhost:8080/WebGoat`, DVWA login page renders (PHP fix
  confirmed; DVWA was broken in the earlier VulnBox run).
- Measured builds: run #6 clean system **1h02m18s**, run #7
  VulnBox ~55m, run #9 website build with labs **1h13m39s**
  (Full build step).

## How to build, download, run

1. Open https://lfs-learning-platform.vercel.app, configure
   packages (and VulnBox targets if wanted), submit the build.
2. Watch real steps/logs on the build page (~1–1.25 h).
3. Download from the build page / GitHub Release:
   `lfs-system-<build_id>.tar.gz` (+ `vuln-labs-<build_id>.tar.gz`
   for labs), or the bootable ISO.
4. WSL: `wsl --import LFS-Website C:\LFS-Website <system.tar.gz>`,
   unpack labs inside, run `vulnbox-start`, open the lab URLs.
   `install-lfs-windows.ps1` in each Release automates this.

## Security

- No leaked secrets (repo, live site bundles, releases scanned
  13 Dec 2026). Firebase web config is public by design.
- Build targets field is allowlist-validated (no shell injection);
  build submissions rate-limited to 3/hour/user; old self-hosted
  workflows and the temporary build trigger were deleted.
- Cache fix after run #8: cache tarballs only (never extracted
  trees), keys bumped, post-restore sanity check.

## Known limits

- ISO is structure-verified (El Torito, kernel 6.4.12, initramfs)
  but not boot-tested in an emulator/VM yet.
- Labs ship in the WSL vuln-labs tarball, not inside the ISO
  (ISO is the clean system, by design).
- Windows drives do not mount inside the WSL distro (no drvfs).
- Build time is ~1 hour; GitHub-hosted runner variance applies.

Built as a bachelor's thesis: "A Linux Operating System Generation
System Based on Linux From Scratch Principles" (Vilnius University
Kaunas Faculty).
