<div align="center">

<img src="https://img.shields.io/badge/LFS-12.0-22c55e?style=for-the-badge&logo=linux&logoColor=white" alt="LFS 12.0"/>
<img src="https://img.shields.io/badge/Kernel-6.4.12-22c55e?style=for-the-badge&logo=linux&logoColor=white" alt="Kernel 6.4.12"/>
<img src="https://img.shields.io/badge/Next.js-16-black?style=for-the-badge&logo=next.js&logoColor=white" alt="Next.js 16"/>
<img src="https://img.shields.io/badge/Firebase-Admin-orange?style=for-the-badge&logo=firebase&logoColor=white" alt="Firebase"/>
<img src="https://img.shields.io/badge/Deployed-Vercel-black?style=for-the-badge&logo=vercel&logoColor=white" alt="Vercel"/>
<img src="https://img.shields.io/badge/a11y-100-22c55e?style=for-the-badge&logo=lighthouse&logoColor=white" alt="Accessibility 100"/>

<br/><br/>

```
██╗     ███████╗███████╗    ██████╗ ██╗   ██╗██╗██╗     ██████╗ ███████╗██████╗
██║     ██╔════╝██╔════╝    ██╔══██╗██║   ██║██║██║     ██╔══██╗██╔════╝██╔══██╗
██║     █████╗  ███████╗    ██████╔╝██║   ██║██║██║     ██║  ██║█████╗  ██████╔╝
██║     ██╔══╝  ╚════██║    ██╔══██╗██║   ██║██║██║     ██║  ██║██╔══╝  ██╔══██╗
███████╗██║     ███████║    ██████╔╝╚██████╔╝██║███████╗██████╔╝███████╗██║  ██║
╚══════╝╚═╝     ╚══════╝    ╚═════╝  ╚═════╝ ╚═╝╚══════╝╚═════╝ ╚══════╝╚═╝  ╚═╝
```

### **Build Your Own Linux System — From Zero to Bootable**

*Interactive learning platform · GitHub Actions build pipeline · Practice lab targets · Multiple download formats*

**[🌐 Live Site](https://lfs-learning-platform.vercel.app)** · **[📖 Docs](https://lfs-learning-platform.vercel.app/docs)** · **[⬇️ Downloads](https://lfs-learning-platform.vercel.app/downloads)** · **[🏗️ Build](https://lfs-learning-platform.vercel.app/build)** · **[🎯 Vuln Hub](https://lfs-learning-platform.vercel.app/vuln-hub)** · **[🧭 Architecture](https://lfs-learning-platform.vercel.app/architecture)**

</div>

---

## 📌 What Is This?

**Linux From Scratch Builder** is a full-stack platform that teaches you how to compile a custom Linux operating system from source code — exactly as described in the LFS Book 12.0. It combines:

- 🎓 A **structured learning platform** with interactive lessons and progress tracking
- ⚙️ An **automated GitHub Actions pipeline** that compiles the full LFS system on a GitHub-hosted runner (measured ~55 minutes to 1h 14m depending on options; you don't have to compile locally)
- 📦 **Ready-to-use artifacts**: WSL tarball, bootable ISO, full toolchain, practice-labs image, and Windows installer
- 🎯 **Practice lab targets** — OWASP Juice Shop, DVWA and WebGoat/WebWolf, pre-installed in the labs image with written walkthroughs
- ✅ **Verified end to end (2026-12-13)** — a build submitted on the website compiled on GitHub Actions, published to a GitHub Release, downloaded, imported into WSL, and all three lab targets answered HTTP 200
- 🔐 **Firebase authentication** with per-user progress saved to Firestore

> Built by [Shubham Bhasker](https://github.com/0xDracarys) as a capstone systems project — blending OS-level engineering with modern full-stack development.

### ✅ Proven build chain (verified 2026-12-13)

```
Submit on the website → GitHub Actions compiles the system
  → artifacts published to a GitHub Release → download
  → import into WSL → run the labs
```

| Run | What it proved | Measured time |
|---|---|---|
| #6 | Clean full build, no labs | **1h 02m 18s** total |
| #7 | VulnBox build (Juice Shop + DVWA + WebGoat) | **~55 minutes** total |
| #9 | **Submitted from the live website**, labs included | **Full build step 1h 13m 39s**; Release published 04:49 EET |

Run #9 (`build_id=web-uPlmd2pb6oCssNhgE7N6`) was downloaded from the Release, imported into WSL, and verified running: Juice Shop, WebGoat and DVWA all answered HTTP 200 (DVWA login page renders — the earlier missing-PHP issue is fixed).

Full record: [FINAL-STATUS-2026-12-13.md](FINAL-STATUS-2026-12-13.md) · [docs/lfs-github-build-2026-12-13.md](docs/lfs-github-build-2026-12-13.md)

---

## 📸 Screenshots

### 🏠 Homepage — Interactive Hero
![Homepage](lfs-learning-platform/.github/screenshots/homepage.png)
> The full-screen interactive block wall background with real-time mouse parallax. The "LINUX FROM SCRATCH" heading uses fluid `clamp()` typography.

### ⬇️ Downloads — Artifact Selector
![Downloads](lfs-learning-platform/.github/screenshots/downloads.png)
> Animated card selector lets users choose between WSL tarball, bootable ISO, full toolchain, and Windows installer. The detail panel updates live with install steps.

### 📖 Documentation
![Docs](lfs-learning-platform/.github/screenshots/docs.png)
> Dynamic Markdown renderer powered by a Next.js API route. Docs are stored as `.md` files in `/public/docs/` and served with syntax highlighting.

### 👤 Authentication
![Login](lfs-learning-platform/.github/screenshots/login.png)
> Firebase Auth-backed login page. Supports Google OAuth and email/password. The same dark glassmorphism aesthetic runs throughout the auth flow.

### ℹ️ About — Creator Profile
![About](lfs-learning-platform/.github/screenshots/about.png)
> Full creator profile with technical skills, project goals, GitHub links, and the platform's mission statement.

---

## 🎯 Practice Labs (Vuln Hub)

The labs image ships three deliberately vulnerable applications, already configured and wired to a local database. `/vuln-hub` is the entry point; every card links to its own walkthrough.

| Target | Version | Port | Access |
|---|---|---|---|
| **OWASP Juice Shop** | 20.3.0 (Node 22.14.0) | `3000` | open the app, register a user |
| **DVWA** | master (PHP 8.2.13 + mysqli/pdo · MariaDB 11.4.5) | `80` | `admin` / `password` (DB pre-seeded; set Security → low) |
| **WebGoat + WebWolf** | 8.2.2 (Java 17.0.21) | `8080` / `9090` | register a new user |

MariaDB listens on `127.0.0.1:3307` (database `dvwa`, user `dvwa`) — deliberately not 3306, because Windows' own MySQL frequently owns that port inside WSL2.

```bash
vulnbox-start     # start every installed target, then print a status table
vulnbox-stop      # stop them
vulnbox-tunnel 3000   # expose one through a throwaway public HTTPS URL (cloudflared)
```

`vulnbox-start` probes each target after launching it and reports `up` or `no response`, then prints every problem in a single **Warnings** block — it does not print a green line for a service that never came up.

All targets answer identically from inside the guest and from Windows browsers at the same `127.0.0.1` URLs (verified 2026-11-05; WebGoat/WebWolf need `-Djava.net.preferIPv4Stack=true`, otherwise Java binds IPv6-mapped localhost which the WSL relay ignores).

Demo helpers (inside the guest): `demo-up` cold-starts sshd plus all targets, `demo-status` shows ports and processes, `howto` prints the one-screen guide. From Windows, `.\Check-DemoHealth.ps1 -Guest <name>` runs automated health checks against an import.

### Walkthroughs

`/vuln-hub/walkthroughs` covers **19 exercises** in total — Juice Shop (6), DVWA (7), WebGoat (6). Each one gives the goal, numbered steps, the expected result, and the bug class it demonstrates. They are written against the versions listed above, and carry no point values.

---

## 🖥️ UI / UX Design

### Design Philosophy

The platform is built around a **dark, terminal-inspired aesthetic** that mirrors the environment developers actually use when working with Linux. Every design decision reinforces the "raw systems" identity of LFS.

| Principle | Implementation |
|---|---|
| **Premium Dark Theme** | `#141414` background with carefully tuned HSL color tokens |
| **Signature Green Accent** | `hsl(119, 99%, 46%)` — a vivid, electric green referencing the Linux terminal cursor |
| **Interactive Background** | Full-canvas WebGL-style block wall with real-time mouse parallax effect |
| **Typography** | [Sora](https://fonts.google.com/specimen/Sora) (UI) + Geist Mono (code) — clean, geometric, modern |
| **Motion** | Framer Motion for page transitions, scroll-triggered reveals, and micro-animations |

### Motion Rules

Motion is deliberately narrow, so it never fights the content:

- Only `transform` and `opacity` are animated — never layout properties.
- Ease-out only. No bounce, spring or elastic curves.
- Micro-interactions 150–250 ms; card reveals ~300 ms.
- Never animated over readable text.
- Every auto-playing animation has a visible **Pause** control (`/architecture`).
- `prefers-reduced-motion` gives instant states: no stagger, no autoplay, no canvas animation.

### Accessibility

Lighthouse accessibility is **100** on `/`, `/build`, `/architecture`, `/vuln-hub`, `/downloads` and all three walkthrough routes (best-practices 93–96). Heading order, focus states and colour contrast were fixed rather than suppressed.

### Page-by-Page UI Breakdown

```
/                        →  Hero (interactive block wall + floating CTAs)
/learn                   →  Protected module list with progress cards
/learn/[id]/[lesson]     →  Lesson viewer with HTML/Markdown renderer
/build                   →  Build form + live status (real GitHub Actions steps)
/build/[buildId]         →  Per-build status page
/downloads               →  Artifact selector + detail panel
/architecture            →  Defence-ready system diagram, source→service call map,
                            package sync, and the build-pipeline explanation
/vuln-hub                →  The three practice targets + credentials + commands
/vuln-hub/walkthroughs    →  Index of 19 lab exercises
/vuln-hub/walkthroughs/[slug] → Juice Shop / DVWA / WebGoat walkthrough
/vulnbox                 →  Practice-lab image request
/commands                →  Searchable LFS command reference (410+)
/docs/[...slug]          →  Dynamic Markdown renderer with syntax highlight
/dashboard               →  User progress overview
/research                →  Thesis/research showcase
/setup  /install         →  Local setup and installer guides
/legal/**                →  Acceptable use, ethics, security policy
/privacy  /terms  /cookies → Legal surface
/terminal                →  Terminal interface
/auth/login|signup       →  Firebase Auth flows
```

### Component Architecture

```
components/
├── ui/
│   ├── navigation.tsx          # Responsive nav — desktop links + mobile drawer
│   ├── landing-page.tsx        # Full homepage with all sections
│   ├── interactive-block-wall.tsx  # Canvas background (static under reduced motion)
│   ├── latest-build-band.tsx   # Live build band — fades once on resolve
│   ├── dotted-surface.tsx      # Reusable dot-grid surface overlay
│   ├── penguin-3d.tsx          # Three.js animated Linux penguin (hero)
│   ├── hero-odyssey.tsx        # Alternative hero component
│   └── vapour-text-effect.tsx  # Animated vapor/glitch text effect
│
├── cloud-build/CloudBuildForm.tsx  # Target chips, build form
├── downloads/LatestPlatformBuilds.tsx  # Live artifacts, honest pending states
│
├── auth/
│   ├── ProtectedRoute.tsx      # HOC — redirects unauthenticated users
│   └── AdminRoute.tsx          # HOC — admin-only route guard
│
├── providers/
│   └── Providers.tsx           # Auth context + theme provider wrapper
│
├── module-list-enhanced.tsx    # Module card grid with progress
└── lesson-viewer-enhanced.tsx  # Rich lesson viewer with HTML rendering
```

### Mobile Responsiveness

- **Hamburger menu** with slide-in drawer on `< lg` screens
- All typography uses **fluid `clamp()`** sizing — never clips or overflows
- Grids collapse: `1 col → 2 col → 4 col` at `sm / lg` breakpoints
- `overflow-x: hidden` + `-webkit-tap-highlight-color: transparent` for iOS
- Touch targets minimum `44px` for accessibility compliance

---

## 🏗️ Architecture

### System Overview

```
┌─────────────────────────────────────────────────────────────────────┐
│                         USER BROWSER                                │
│                                                                     │
│   ┌─────────────┐     ┌──────────────────┐     ┌───────────────┐  │
│   │  Next.js 16 │────▶│  Firebase Auth   │────▶│  Firestore DB │  │
│   │  (App Router│     │  (Google Sign-In)│     │  (Progress)   │  │
│   │   + RSC)    │     └──────────────────┘     └───────────────┘  │
│   └──────┬──────┘                                                   │
│          │ API Routes                                               │
└──────────┼──────────────────────────────────────────────────────────┘
           │
           ▼
┌─────────────────────────────────────────────────────────────────────┐
│                      NEXT.JS API ROUTES                             │
│                                                                     │
│  /api/lfs/trigger     →  Dispatches GitHub Actions workflow         │
│  /api/lfs/status      →  Polls build progress from Firestore        │
│  /api/lfs/cancel      →  Cancels the running workflow run           │
│  /api/downloads/latest→  Newest GitHub Release artifacts            │
│  /api/architecture/packages → cloud manifest vs local build config  │
│  /api/ai/chat         →  Vertex AI Gemini chat endpoint             │
│  /api/docs/[slug]     →  Serves Markdown docs from /public/docs/    │
│  /api/build           →  Firebase Admin build record management     │
│  /api/cloud-build     →  Build status / webhook handler             │
└─────────────────────────────────────────────────────────────────────┘
           │
           ▼
┌─────────────────────────────────────────────────────────────────────┐
│                         GITHUB ACTIONS                              │
│                                                                     │
│  ┌────────────────────┐      ┌──────────────────────────────────┐  │
│  │  GitHub-hosted     │      │  GitHub Releases                 │  │
│  │  runner            │─────▶│  ├── lfs-system-*.tar.gz (~1.0 GB)│  │
│  │  lfs-build-github  │      │  ├── lfs-bootable-*.iso  (601 MB) │  │
│  │  .yml workflow     │      │  └── vuln-labs-*.tar.gz (~1.8 GB) │  │
│  └────────────────────┘      └──────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────┘
```

### Build backend — GitHub Actions

Builds run on a **GitHub-hosted runner** via `.github/workflows/lfs-build-github.yml`. The website dispatches the workflow, build status is written to **Firestore**, and the per-build page shows the **real GitHub Actions steps and log link** — no simulated progress. Finished artifacts are published to a **GitHub Release** (`build-<build_id>`), which is what the download buttons serve.

An earlier Google Cloud Run backend was retired after a live build failed with `CONTAINER_PERMISSION_DENIED`; it is no longer used.

### Source → Service Call Map

`/architecture` also carries a static map of every outbound call this app actually makes — Auth, Firestore, GitHub Actions, GitHub Releases, Functions — with each row pointing at a real call site in this repository. No invented entries.

### Package Sync

The architecture page compares the **build** side (newest Release manifest) against the **local** side (generated `lib/local-build-config.json`) and shows the differences. Both columns are real data fetched at request time, not placeholders.

### Frontend Stack

| Layer | Technology | Purpose |
|---|---|---|
| Framework | Next.js 16 (App Router) | SSR + static pages + API routes |
| Language | TypeScript 5 | Type safety throughout |
| Styling | Tailwind CSS 4 | Utility-first with custom design tokens |
| Animation | Framer Motion 12 | Page transitions, scroll reveals |
| 3D / Canvas | Three.js + @react-three/fiber | Penguin 3D model, interactive canvas |
| Auth | Firebase Auth | Google OAuth + email/password |
| Database | Firestore | Build records, user progress |
| AI | Google Vertex AI (Gemini) | In-platform AI assistant |
| Forms | Formspree | Contact form without backend |

### Backend / Build Pipeline

| Layer | Technology | Purpose |
|---|---|---|
| Build Compute | GitHub Actions (GitHub-hosted runner) | LFS compilation environment |
| Workflow | `.github/workflows/lfs-build-github.yml` | Build, package, publish Release |
| Build Script | Bash (`lfs-build.sh`) | Chapter 5–8 automation |
| Labs Layer | Bash (`lfs-vulnbox.sh`) | Installs Juice Shop, DVWA, WebGoat, MariaDB |
| Storage | GitHub Releases | Artifact hosting (`build-<build_id>` tags) |
| Admin SDK | Firebase Admin | Server-side Firestore writes |
| Deployment | Vercel | Frontend hosting (global CDN) |

### Data Flow — Website Build

```
User clicks "Start Build"
        │
        ▼
POST /api/lfs/trigger
        │
        ├── Creates build record in Firestore  { status: "queued" }
        │
        ├── Dispatches GitHub Actions workflow
        │        ↓ (runs the LFS build scripts on the runner)
        │        ├── Phase 1: Download LFS sources
        │        ├── Phase 2: Build cross-toolchain (Binutils, GCC Pass 1)
        │        ├── Phase 3: Build Glibc + Libstdc++
        │        ├── Phase 4: Build minimal system (17 packages)
        │        ├── Phase 5: Package → tar.gz + ISO
        │        └── Publish artifacts to a GitHub Release
        │
GET /api/lfs/status  ← (frontend polls every 5s)
        │
        ▼
Firestore { status: "building" | "complete" | "failed" } + real Actions steps
        │
        ▼
Download links (GitHub Release assets) appear when status === "complete"
```

### LFS Build Phases

```
Phase 1  ─ Environment Setup
           ├── Create $LFS directory structure
           └── Set cross-compilation environment variables

Phase 2  ─ Cross-Toolchain (Chapter 5)
           ├── Binutils 2.41 (Pass 1)  — assembler & linker
           ├── GCC 13.2.0 (Pass 1)     — cross-compiler
           ├── Linux 6.4.12 Headers    — kernel API headers
           ├── Glibc 2.38              — GNU C library
           └── Libstdc++ (Pass 1)      — C++ standard library

Phase 3  ─ Cross-Compiled Tools (Chapter 6)
           ├── M4, Ncurses, Bash, Coreutils
           ├── Diffutils, File, Findutils, Gawk
           ├── Grep, Gzip, Make, Patch
           └── Sed, Tar, Xz, Binutils (Pass 2), GCC (Pass 2)

Phase 4  ─ Building the LFS System (Chapter 8)
           ├── Man-pages, Iana-Etc, Glibc (final)
           ├── Zlib, Bzip2, Xz, Lz4, Zstd
           ├── File, Readline, M4, Bc, Flex
           ├── Tcl, Expect, DejaGNU, Pkgconf
           ├── Binutils, GMP, MPFR, MPC
           ├── Attr, Acl, Libcap, Shadow
           ├── GCC (final), Ncurses, Sed, Psmisc
           ├── Gettext, Bison, Grep, Bash
           ├── Libtool, GDBM, Gperf, Expat
           ├── Inetutils, Less, Perl, XML::Parser
           ├── Intltool, Autoconf, Automake
           ├── OpenSSL, Kmod, Elfutils, Libffi
           ├── Python 3, Flit-Core, Wheel, Setuptools
           ├── Ninja, Meson, Coreutils, Check
           ├── Diffutils, Gawk, Findutils, Groff
           ├── GRUB, Gzip, IPRoute2, Kbd
           ├── Libpipeline, Make, Patch, Tar
           ├── Texinfo, Vim, MarkupSafe, Jinja2
           ├── Udev, Man-DB, Procps-ng, Util-linux
           └── E2fsprogs, Sysklogd, Sysvinit

Phase 5  ─ System Configuration
           ├── /etc/fstab, hostname, network
           ├── Bootscripts, GRUB bootloader
           └── Package → lfs-system.tar.gz + lfs-bootable.iso
```

---

## 📁 Project Structure

```
lfs-automated/
│
├── lfs-learning-platform/          # ← Next.js 16 frontend
│   ├── app/                        # App Router pages
│   │   ├── page.tsx                # Root → renders LFSLandingPage
│   │   ├── layout.tsx              # Global layout (nav, providers, bg)
│   │   ├── globals.css             # Design tokens + unlayered input styles
│   │   ├── architecture/           # System diagram, call map, package sync
│   │   ├── vuln-hub/               # Lab targets + walkthroughs
│   │   │   ├── page.tsx            #   metadata shell
│   │   │   ├── vuln-hub-view.tsx   #   client view (motion only)
│   │   │   └── walkthroughs/       #   index + [slug] detail
│   │   ├── learn/                  # Learning module pages
│   │   │   ├── page.tsx            # Module list
│   │   │   └── [moduleId]/[lessonId]/page.tsx
│   │   ├── build/                  # Build UI (+ [buildId])
│   │   ├── downloads/              # Download selection UI
│   │   ├── docs/[...slug]/         # Dynamic Markdown docs
│   │   ├── commands/               # LFS command reference
│   │   ├── dashboard/              # User progress dashboard
│   │   ├── auth/                   # Login / signup pages
│   │   ├── admin/                  # Admin panel (protected)
│   │   ├── legal/  privacy/  terms/  cookies/
│   │   ├── research/  terminal/  contact/  setup/  install/
│   │   └── api/                    # Next.js API routes
│   │       ├── lfs/trigger|status|cancel/  # dispatch + status API
│   │       ├── downloads/latest/
│   │       ├── architecture/packages/
│   │       ├── ai/chat/
│   │       ├── docs/[...slug]/
│   │       ├── build/  cloud-build/
│   │       └── gdpr/export|delete/
│   │
│   ├── components/
│   │   ├── ui/                     # Design system components
│   │   ├── cloud-build/            # Build form
│   │   ├── downloads/              # Live artifact cards
│   │   ├── auth/                   # ProtectedRoute, AdminRoute
│   │   ├── providers/              # Providers.tsx (Auth + Theme)
│   │   ├── module-list-enhanced.tsx
│   │   └── lesson-viewer-enhanced.tsx
│   │
│   ├── lib/
│   │   ├── firebase.ts             # Firebase client init
│   │   ├── firebase-admin.ts       # Firebase Admin SDK init
│   │   ├── walkthroughs.ts         # Typed lab walkthrough data
│   │   ├── auth-errors.ts          # Firebase error → plain language
│   │   ├── local-build-config.json # Generated local build facts
│   │   ├── data/modules.ts         # LFS lesson content
│   │   ├── types/learning.ts       # TypeScript types
│   │   └── services/progressService.ts
│   │
│   ├── contexts/
│   │   └── AuthContext.tsx         # Firebase Auth context
│   │
│   ├── public/
│   │   └── docs/                   # Markdown documentation files
│   │
│   ├── next.config.js              # Next.js config + CSP allow-list
│   ├── package.json
│   └── .vercel/project.json        # Vercel project link
│
├── Dockerfile                      # Legacy container definition
├── deploy-vercel.ps1               # CLI deploy (clean copy, no .git)
├── docker-entrypoint.sh            # Container entrypoint
├── lfs-build.sh                    # Main LFS automation script
├── lfs-basic-tools.sh              # Chapter 6.5 daily-driver tools
├── lfs-vulnbox.sh                  # Practice-lab layer (targets + launcher)
├── lfs-bootable-iso.sh             # initramfs + ISO assembly
├── lfs-chapter5-real.sh            # Chapter 5: cross-toolchain
├── build-minimal-bootable.sh       # Minimal 17-package system
├── cloudbuild.yaml                 # Legacy Google Cloud Build config (unused)
├── Check-DemoHealth.ps1            # 20 automated demo health checks (Windows side)
├── harden-committee-box.sh         # Post-import guest config (run `config`)
├── fix-guest-bash.sh               # Rebuild guest bash with readline, keep triplet
├── fix-guest-git.sh                # Rebuild guest git with https support
├── fix-guest-php.sh                # Rebuild guest PHP with mysqli + pdo
├── thesis-demo-runsheet.md         # The 5-minute demo script, verbatim outputs
└── README.md                       # This file
```

---

## ⚡ Quick Start

### Run the Frontend Locally

```bash
# Clone the repo
git clone https://github.com/0xDracarys/lfs-automated-build.git
cd lfs-automated-build/lfs-learning-platform

# Install dependencies
npm install

# Set up environment variables
cp .env.local.example .env.local
# Fill in your Firebase config in .env.local

# Start dev server
npm run dev
# → http://localhost:3000
```

### Required Environment Variables

```env
# Firebase (client-side)
NEXT_PUBLIC_FIREBASE_API_KEY=
NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN=
NEXT_PUBLIC_FIREBASE_PROJECT_ID=
NEXT_PUBLIC_FIREBASE_STORAGE_BUCKET=
NEXT_PUBLIC_FIREBASE_MESSAGING_SENDER_ID=
NEXT_PUBLIC_FIREBASE_APP_ID=
NEXT_PUBLIC_FIREBASE_MEASUREMENT_ID=

# Firebase Admin (server-side, JSON string)
FIREBASE_SERVICE_ACCOUNT_KEY=
```

> The service-account JSON stays out of git (`.gitignore`). Never commit it.

### Deploy to Vercel

Two paths, both supported. The Vercel project's **Root Directory is `lfs-learning-platform`**, so both paths build from that folder.

**1. From the repo** — just push:

```bash
git push origin main
```

Vercel's Git integration picks up the commit and builds it. (Before the Root Directory was set, this failed with `NEXT_NO_VERSION`: Vercel built the repo root, where `package.json` has no `next` dependency.)

**2. From the CLI** — run the script from the repo root:

```powershell
.\deploy-vercel.ps1          # or: npm run deploy  (from lfs-learning-platform/)
```

It stages a clean copy with **no `.git`**, keeps the nested `lfs-learning-platform/` path that the Root Directory expects, excludes `node_modules`, `.next`, `.netlify`, `.vercel` and any `.env*.local`, then runs `vercel --prod --yes` and prints the deployment URL and the production alias. The staged copy is deleted afterwards unless you pass `-KeepStaging`.

> **Why the clean copy matters.** This project is linked to a Git repo, so a deployment carrying git metadata is only accepted when its commit author is a member of the Vercel team. Commits here are authored by a GitHub account that isn't on the team, so a direct `vercel --prod` from the working tree returns `BLOCKED` / `TEAM_ACCESS_REQUIRED` before any build starts. Uploading a tree with no `.git` removes the commit author, so the deployment is attributed to the account that owns the token.

Verify against the **alias** (`https://lfs-learning-platform.vercel.app`), not the raw deployment hostname: Vercel injects its own CSP on `*.vercel.app` deployment URLs, so the app's policy only shows on the alias.

---

## 📦 Download Artifacts

Every finished build publishes its artifacts to a **GitHub Release** tagged `build-<build_id>`; the website's download buttons serve those Release assets. Sizes below are from the verified website-submitted build of 2026-12-13 (run #9):

| Artifact | Size | Format | Use Case |
|---|---|---|---|
| **Bootable ISO** | 601 MB | `.iso` | Boot in a VM or from USB (structure-verified; see Known Limitations) |
| **Base System (WSL)** | 1.03 GB | `.tar.gz` | Import into WSL2 — the LFS system |
| **Practice Labs** | 1.84 GB | `.tar.gz` | Juice Shop, DVWA, WebGoat layer for the WSL system |
| **Full Toolchain** | 1.86 GB + 9.31 MB | `.tar.gz` (split parts) | Continue building more packages |
| **Windows Installer** | ~2.5 KB | `.ps1` | `install-lfs-windows.ps1` — pulls the Release and imports into WSL |

### Run it in WSL (Windows)

```powershell
# 1. Download lfs-system-<build_id>.tar.gz and vuln-labs-<build_id>.tar.gz
#    from the Release (or run install-lfs-windows.ps1).
# 2. Import the system as a WSL distro:
wsl --import LFS-Website C:\WSL\LFS-Website .\lfs-system-<build_id>.tar.gz
# 3. Enter it and unpack the labs layer if your build included targets:
wsl -d LFS-Website
#    (inside) tar -xzf /path/to/vuln-labs-<build_id>.tar.gz -C /
# 4. Start the labs:
vulnbox-start
```

Then open, from Windows or inside the distro:

- **OWASP Juice Shop** — http://localhost:3000
- **WebGoat** — http://localhost:8080/WebGoat (WebWolf on :9090)
- **DVWA** — http://localhost/ (login page; PHP runtime included and verified 2026-12-13)

---

## 🛡️ Build Security

- **Target allowlist** — build targets are validated against a strict allowlist before dispatch; user input is never interpolated into shell commands.
- **Rate limiting** — build submission is limited to **3 builds/hour per user**.
- **Scoped token** — the site dispatches workflows with a fine-grained GitHub token scoped to this repository only (Actions read/write, Contents read-only), held in Vercel environment variables, never in the repo.
- **No secrets in the repo** — the repository, live site bundles and Release files were scanned (2026-12-13); no leaked credentials. The only key-like value is Firebase's public web config, which is designed to be public.
- Old self-hosted workflows and temporary build triggers were removed so the dispatch token cannot run code on a personal machine.

---

## 🔐 Authentication & Authorization

```
Public routes:      /  /architecture  /about  /docs  /commands  /downloads
                    /research  /contact  /vuln-hub  /vuln-hub/walkthroughs
                    /legal/**  /privacy  /terms  /cookies
Protected routes:   /learn  /learn/**  /dashboard  /build  /terminal
Admin routes:       /admin  (requires isAdmin: true in Firestore user doc)
```

Auth is handled via **Firebase Auth** (Google OAuth + email/password). A React context (`AuthContext`) makes the user object available throughout the app. Route protection is implemented via `ProtectedRoute` and `AdminRoute` HOCs.

The Content-Security-Policy in `next.config.js` is an explicit allow-list, including the origins Firebase's Google popup needs (`apis.google.com` for the loader, plus a `frame-src` list for the auth iframes). Missing either of those breaks Google sign-in with a silent CSP violation.

---

## 🎨 Design Tokens

```css
/* Core Palette */
--primary:          hsl(119, 99%, 46%)   /* Electric green — brand accent */
--background:       hsl(0, 0%, 10%)      /* Deep charcoal */
--hero-bg:          hsl(0, 0%, 8%)       /* Slightly darker hero */
--foreground:       hsl(0, 0%, 96%)      /* Near-white text */
--muted-foreground: hsl(0, 0%, 60%)      /* Subdued text */
--nav-button:       hsl(0, 0%, 18%)      /* Card/button background */
--border:           hsl(0, 0%, 20%)      /* Subtle borders */

/* Typography */
--font-sora:        'Sora', sans-serif   /* UI font */
--font-mono:        'Geist Mono'         /* Code / terminal font */
```

---

## 🧱 LFS Build Info

| Component | Version |
|---|---|
| LFS Book | 12.0 |
| Linux Kernel | 6.4.12 |
| GCC | 13.2.0 |
| Glibc | 2.38 |
| Binutils | 2.41 |
| Bash | 5.2 |
| Coreutils | 9.3 |
| Build Host | GitHub Actions (GitHub-hosted runner) |
| Build Time | ~55m–1h 14m measured (run #6 1h 02m 18s · run #7 ~55m · run #9 Full build 1h 13m 39s) |

The ISO is structure-verified (El Torito boot image, kernel `6.4.12` bzImage, initramfs `/init`); it has not yet been boot-tested in an emulator.

The current WSL build is verified by use: run #9 was imported into WSL on 2026-12-13 and Juice Shop (:3000), WebGoat (:8080) and DVWA (login page renders) all answered HTTP 200.

---

## ⚠️ Known Limitations

Honest status as of the verified build of 2026-12-13:

- **ISO not boot-tested** — the ISO is structure-verified only (El Torito, kernel 6.4.12, initramfs). A real VM/bare-metal boot test is still future work.
- **Labs ship in the WSL tarball, not the ISO** — the ISO contains the clean system; Juice Shop/DVWA/WebGoat come in the separate `vuln-labs` tarball for WSL. By design.
- **No Windows drive mounting inside the distro** — `/mnt/c` (drvfs) is not available in the imported LFS system.
- **Builds take about an hour** — measured 55m–1h 14m on GitHub-hosted runners depending on options; there is no instant build.
- Single root user, no passwords (WSL logs in as root directly) — by design for the lab system.
- No package manager — no LFS system has one; software is compiled from source.
- DVWA opens at security level *impossible* (upstream default); switch to *low* for the classic demos.

---

## 🤝 Contributing

Contributions, issues, and feature requests are welcome!

1. Fork the repo
2. Create your branch: `git checkout -b feat/your-feature`
3. Commit: `git commit -m "feat: add your feature"`
4. Push: `git push origin feat/your-feature`
5. Open a Pull Request

---

## 👤 Author

**Shubham Bhasker**  
Linux Systems Developer · India 🇮🇳

- GitHub: [@0xDracarys](https://github.com/0xDracarys)
- Live: [lfs-learning-platform.vercel.app](https://lfs-learning-platform.vercel.app)

---

## 📄 License

MIT © 2026 Shubham Bhasker

---

<div align="center">

*Built from source. Every line. Every package. Every bit.*

**[⭐ Star this repo](https://github.com/0xDracarys/lfs-automated-build)** if it helped you understand Linux better!

</div>
