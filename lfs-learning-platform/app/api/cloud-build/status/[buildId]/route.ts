import { NextRequest, NextResponse } from "next/server";
import { adminDb } from "@/lib/firebase-admin";
import { requireUid } from "@/lib/api-auth";
import { rateLimit } from "@/lib/rate-limit";

/**
 * GET /api/cloud-build/status/[buildId]
 *
 * REAL build status from GitHub Actions — no simulated progress.
 * The build page polls this; everything returned is read live from the
 * Actions API with the server-side GITHUB_ACTIONS_TOKEN (never sent to
 * the client).
 *
 * Run matching: workflow_dispatch returns no run id, so the workflow
 * sets `run-name: LFS build ${{ inputs.build_id }}` and we match the
 * run whose display_title contains this build's id (web-<docId>).
 * Fallback for runs dispatched before run-name existed: nearest run
 * created at/after the Firestore dispatchedAt/createdAt anchor.
 * If nothing matches yet we say so plainly (run: null) — the UI shows
 * "waiting for GitHub to register the run", never fake phases.
 */

const REPO = "0xDracarys/lfs-automated-build";
const WORKFLOW = "lfs-build-github.yml";

async function gh(path: string): Promise<any | null> {
  const token = process.env.GITHUB_ACTIONS_TOKEN;
  if (!token) return null;
  const res = await fetch(`https://api.github.com/repos/${REPO}${path}`, {
    headers: {
      Accept: "application/vnd.github+json",
      Authorization: `Bearer ${token}`,
      "X-GitHub-Api-Version": "2022-11-28",
    },
    cache: "no-store",
  });
  if (!res.ok) return null;
  return res.json();
}

function tsToIso(v: any): string | null {
  if (!v) return null;
  if (typeof v === "string") return v;
  if (typeof v.toDate === "function") return v.toDate().toISOString();
  if (typeof v._seconds === "number")
    return new Date(v._seconds * 1000).toISOString();
  return null;
}

export async function GET(
  request: NextRequest,
  { params }: { params: Promise<{ buildId: string }> }
) {
  try {
    const { buildId } = await params;

    const caller = await requireUid(request);
    if (!caller) {
      return NextResponse.json({ error: "Sign in required" }, { status: 401 });
    }
    // Page polls ~every 15s; 240/hour allows that with headroom.
    if (!rateLimit(`build-status:${caller.uid}`, 240, 60 * 60 * 1000)) {
      return NextResponse.json({ error: "Too many status checks" }, { status: 429 });
    }

    const snap = await adminDb.collection("builds").doc(buildId).get();
    if (!snap.exists) {
      return NextResponse.json({ error: "Build not found" }, { status: 404 });
    }
    const data = snap.data() || {};
    if (data.userId && data.userId !== caller.uid) {
      return NextResponse.json({ error: "Not your build" }, { status: 403 });
    }

    const pipelineId: string = data.buildId || `web-${buildId}`;
    const createdAt = tsToIso(data.createdAt) || tsToIso(data.submittedAt);
    const anchorIso = tsToIso(data.dispatchedAt) || createdAt;
    const anchorMs = anchorIso ? new Date(anchorIso).getTime() : 0;

    const base = {
      id: buildId,
      pipelineId,
      backend: data.backend || null,
      docStatus: data.status || null,
      launchError: data.launchError || null,
      features: data.features || null,
      createdAt,
      releaseUrl:
        data.releaseUrl ||
        `https://github.com/${REPO}/releases/tag/build-${pipelineId}`,
    };

    if (!process.env.GITHUB_ACTIONS_TOKEN) {
      return NextResponse.json({
        ...base,
        run: null,
        jobs: [],
        note: "GITHUB_ACTIONS_TOKEN is not set on the server, so live run status is unavailable.",
      });
    }

    const list = await gh(
      `/actions/workflows/${WORKFLOW}/runs?per_page=30&event=workflow_dispatch`
    );
    const runs: any[] = list?.workflow_runs || [];

    // Exact match first: run-name carries the pipeline build id.
    const idCandidates = [pipelineId, `web-${buildId}`];
    let run = runs.find(
      (r) =>
        typeof r.display_title === "string" &&
        idCandidates.some((id) => r.display_title.includes(id))
    );
    let matchedBy: "run-name" | "time-window" | null = run ? "run-name" : null;

    if (!run && anchorMs) {
      // Fallback: earliest run created within [anchor-2min, anchor+15min].
      const candidates = runs
        .filter((r) => {
          const t = new Date(r.created_at).getTime();
          return t >= anchorMs - 120_000 && t <= anchorMs + 15 * 60_000;
        })
        .sort(
          (a, b) =>
            Math.abs(new Date(a.created_at).getTime() - anchorMs) -
            Math.abs(new Date(b.created_at).getTime() - anchorMs)
        );
      if (candidates.length > 0) {
        run = candidates[0];
        matchedBy = "time-window";
      }
    }

    if (!run) {
      return NextResponse.json({
        ...base,
        run: null,
        jobs: [],
        note: "Waiting for GitHub to register the run.",
      });
    }

    const jobsBody = await gh(`/actions/runs/${run.id}/jobs?per_page=20`);
    const jobs = (jobsBody?.jobs || []).map((j: any) => ({
      name: j.name,
      status: j.status,
      conclusion: j.conclusion,
      startedAt: j.started_at,
      completedAt: j.completed_at,
      htmlUrl: j.html_url,
      steps: (j.steps || []).map((s: any) => ({
        name: s.name,
        status: s.status,
        conclusion: s.conclusion,
        startedAt: s.started_at,
        completedAt: s.completed_at,
      })),
    }));

    return NextResponse.json({
      ...base,
      matchedBy,
      run: {
        id: run.id,
        number: run.run_number,
        status: run.status, // queued | in_progress | completed
        conclusion: run.conclusion, // success | failure | cancelled | null
        createdAt: run.created_at,
        updatedAt: run.updated_at,
        htmlUrl: run.html_url,
        displayTitle: run.display_title,
      },
      jobs,
    });
  } catch (error: any) {
    console.error("Build status (GitHub) API error:", error.message);
    return NextResponse.json(
      { error: "Service temporarily unavailable", message: error.message },
      { status: 503 }
    );
  }
}
