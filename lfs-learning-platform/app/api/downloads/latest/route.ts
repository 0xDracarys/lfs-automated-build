import { NextResponse } from 'next/server';
import { adminStorage } from '@/lib/firebase-admin';

/**
 * GET /api/downloads/latest
 *
 * Primary source (since 2026-12-13): the newest GitHub Release of
 * 0xDracarys/lfs-automated-build (public repo, no token needed) — the
 * GitHub-hosted workflow publishes ISO / system / vuln-labs / toolchain
 * there (proven: build-github-auto-6, run #6, 1h02m, WSL-verified).
 * Fallback: the legacy GCS builds bucket with 7-day signed URLs, so the
 * page still works if GitHub is unreachable or has no Release yet.
 */

export const dynamic = 'force-dynamic';

// Builds live in the GCP project that hosts the Cloud Run pipeline.
const BUILD_PROJECT = process.env.LFS_BUILDS_PROJECT || 'linux-from-scratch-512419';
const BUCKET = `${BUILD_PROJECT}-builds`;
const SIGN_TTL_MS = 7 * 24 * 60 * 60 * 1000;

const MATCHERS: Array<{ rx: RegExp; key: string; label: string; hint: string }> = [
  { rx: /\/lfs-bootable-.*\.iso$/, key: 'iso', label: 'Bootable ISO', hint: 'boot in VirtualBox / QEMU / hardware' },
  { rx: /\/(vuln-labs|lfs-vuln-labs)-.*\.tar\.gz$/, key: 'labs', label: 'Vuln Labs tarball', hint: 'system + Juice Shop / DVWA / WebGoat' },
  { rx: /\/lfs-system-.*\.tar\.gz$/, key: 'system', label: 'LFS System tarball', hint: 'base system + minimum tools' },
  { rx: /\/lfs-toolchain-.*\.tar\.gz$/, key: 'toolchain', label: 'Toolchain tarball', hint: 'cross-compiler set' },
];

interface Art {
  key: string;
  label: string;
  hint: string;
  name: string;
  sizeMB: number;
  url: string;
}


const GH_REPO = process.env.LFS_GITHUB_REPO || '0xDracarys/lfs-automated-build';

async function latestGithubRelease(): Promise<NextResponse | null> {
  try {
    const res = await fetch(
      `https://api.github.com/repos/${GH_REPO}/releases?per_page=10`,
      { headers: { Accept: 'application/vnd.github+json' }, cache: 'no-store' }
    );
    if (!res.ok) return null;
    const releases = (await res.json()) as Array<{
      tag_name: string;
      published_at: string;
      html_url: string;
      assets: Array<{ name: string; size: number; browser_download_url: string }>;
    }>;
    // Headline build = newest Release carrying a bootable ISO.
    const pick =
      releases.find(r => r.assets?.some(a => /lfs-bootable-.*\.iso$/.test(a.name))) ||
      releases[0];
    if (!pick || !pick.assets?.length) return null;
    const arts: Art[] = [];
    for (const a of pick.assets) {
      const m = MATCHERS.find(m => m.rx.test('/' + a.name));
      if (!m) continue;
      arts.push({
        key: m.key,
        label: m.label,
        hint: m.hint,
        name: a.name,
        sizeMB: Math.round(a.size / 1048576),
        url: a.browser_download_url,
      });
    }
    if (!arts.length) return null;
    return NextResponse.json({
      buildId: pick.tag_name.replace(/^build-/, ''),
      updated: pick.published_at,
      complete: arts.some(a => a.key === 'iso'),
      source: 'github-release',
      releaseUrl: pick.html_url,
      artifacts: arts,
    });
  } catch {
    return null;
  }
}

export async function GET() {
  const gh = await latestGithubRelease();
  if (gh) return gh;
  try {
    const bucket = adminStorage.bucket(BUCKET);
    const [files] = await bucket.getFiles({ prefix: 'builds/' });

    // group objects by build folder
    const groups = new Map<string, { updated: number; files: typeof files }>();
    for (const f of files) {
      const parts = f.name.split('/'); // builds/<buildId>/<object>
      if (parts.length < 3) continue;
      const folder = `${parts[0]}/${parts[1]}`;
      const upd = Date.parse(f.metadata.updated || '') || 0;
      const g = groups.get(folder) || { updated: 0, files: [] as typeof files };
      g.updated = Math.max(g.updated, upd);
      g.files.push(f);
      groups.set(folder, g);
    }

    // newest first
    const folders = [...groups.entries()].sort((a, b) => b[1].updated - a[1].updated);

    // The headline build = newest folder carrying an ISO (fall back: newest folder at all).
    const pick =
      folders.find(([, g]) => g.files.some(f => /\/lfs-bootable-.*\.iso$/.test(f.name))) ||
      folders[0];

    if (!pick) {
      return NextResponse.json({ builds: [] });
    }

    const [folder, info] = pick;
    const buildId = folder.split('/')[1];
    const arts: Art[] = [];

    // If the newest build doesn't carry a labs tarball yet (vulnbox packaging is
    // optional), supplement with the newest labs tarball from any build so the
    // "everything" tarball stays visible.
    const needsLabs = !info.files.some(f => /\/vuln-labs-.*\.tar\.gz$/.test(f.name));
    const labsSource = needsLabs
      ? folders.find(([, g]) => g.files.some(f => /\/vuln-labs-.*\.tar\.gz$/.test(f.name)))
      : undefined;
    const sourceFiles = [
      ...info.files,
      ...(labsSource ? labsSource[1].files.filter(f => /\/vuln-labs-.*\.tar\.gz$/.test(f.name)) : []),
    ];

    for (const f of sourceFiles) {
      const m = MATCHERS.find(m => m.rx.test(f.name));
      if (!m) continue;
      try {
        const [url] = await f.getSignedUrl({ action: 'read', expires: Date.now() + SIGN_TTL_MS });
        arts.push({
          key: m.key,
          label: m.label,
          hint: m.hint,
          name: f.name.split('/').pop() || f.name,
          sizeMB: Math.round((Number(f.metadata.size) || 0) / 1048576),
          url,
        });
      } catch {
        // signing can fail if the SA lacks signBlob rights — skip that tile
      }
    }

    return NextResponse.json({
      buildId,
      updated: new Date(info.updated).toISOString(),
      complete: arts.some(a => a.key === 'iso') && arts.some(a => a.key === 'labs'),
      artifacts: arts,
    });
  } catch (err) {
    const msg = String((err as { message?: string })?.message || err).slice(0, 300);
    return NextResponse.json({ error: msg }, { status: 500 });
  }
}
