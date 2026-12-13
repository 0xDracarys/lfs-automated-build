"use client";

/**
 * Build page — REAL status only.
 * Data comes from /api/cloud-build/status/[buildId], which reads the
 * actual GitHub Actions run (status, jobs, steps, times) server-side.
 * No simulated phases, no dummy percentages, no fake logs. Full logs
 * live on GitHub; this page links straight to the run.
 */

import { use, useEffect, useState, useCallback } from "react";
import {
  ArrowLeft,
  RefreshCw,
  XCircle,
  Download,
  Clock,
  CheckCircle,
  AlertTriangle,
  ExternalLink,
  Circle,
  Loader2,
} from "lucide-react";
import Link from "next/link";
import { DottedSurface } from "@/components/ui/dotted-surface";
import { auth } from "@/lib/firebase";

interface Step {
  name: string;
  status: string; // queued | in_progress | completed
  conclusion: string | null; // success | failure | skipped | cancelled
  startedAt: string | null;
  completedAt: string | null;
}

interface Job {
  name: string;
  status: string;
  conclusion: string | null;
  startedAt: string | null;
  completedAt: string | null;
  htmlUrl: string;
  steps: Step[];
}

interface StatusData {
  id: string;
  pipelineId: string;
  backend: string | null;
  docStatus: string | null;
  launchError: string | null;
  features: { basicTools?: boolean; iso?: boolean; targets?: string[] } | null;
  createdAt: string | null;
  releaseUrl: string;
  matchedBy?: string | null;
  note?: string;
  run: {
    id: number;
    number: number;
    status: string;
    conclusion: string | null;
    createdAt: string;
    updatedAt: string;
    htmlUrl: string;
    displayTitle: string;
  } | null;
  jobs: Job[];
}

const fmtDuration = (secs: number) => {
  const h = Math.floor(secs / 3600);
  const m = String(Math.floor((secs % 3600) / 60)).padStart(2, "0");
  const s = String(secs % 60).padStart(2, "0");
  return h > 0 ? `${h}:${m}:${s}` : `${m}:${s}`;
};

const stepSecs = (s: Step, now: number) => {
  if (!s.startedAt) return null;
  const end = s.completedAt ? new Date(s.completedAt).getTime() : now;
  return Math.max(0, Math.floor((end - new Date(s.startedAt).getTime()) / 1000));
};

function StepIcon({ step }: { step: Step }) {
  if (step.status === "in_progress")
    return <Loader2 className="h-4 w-4 text-green-400 animate-spin shrink-0" />;
  if (step.conclusion === "success")
    return <CheckCircle className="h-4 w-4 text-green-400 shrink-0" />;
  if (step.conclusion === "failure")
    return <XCircle className="h-4 w-4 text-red-400 shrink-0" />;
  if (step.conclusion === "skipped" || step.conclusion === "cancelled")
    return <Circle className="h-4 w-4 text-gray-600 shrink-0" />;
  return <Circle className="h-4 w-4 text-gray-500 shrink-0" />;
}

export default function BuildProgressPage({
  params,
}: {
  params: Promise<{ buildId: string }>;
}) {
  const { buildId } = use(params);
  const [data, setData] = useState<StatusData | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [now, setNow] = useState(Date.now());

  const fetchStatus = useCallback(async (): Promise<StatusData | null> => {
    try {
      const user = auth.currentUser;
      const headers: Record<string, string> = user
        ? { Authorization: `Bearer ${await user.getIdToken()}` }
        : {};
      const res = await fetch(`/api/cloud-build/status/${buildId}`, {
        cache: "no-store",
        headers,
      });
      if (!res.ok) {
        const body = await res.json().catch(() => ({}));
        if (res.status === 401)
          throw new Error("Sign in to view this build — your session has expired.");
        throw new Error(body.message || body.error || `HTTP ${res.status}`);
      }
      const json: StatusData = await res.json();
      setData(json);
      setLoading(false);
      setError(null);
      return json;
    } catch (err: any) {
      setError(err.message || "Failed to load build status");
      setLoading(false);
      return null;
    }
  }, [buildId]);

  // Poll every 15s while the run is not finished (or not registered yet).
  useEffect(() => {
    let timer: NodeJS.Timeout;
    let stopped = false;
    const poll = async () => {
      const d = await fetchStatus();
      if (stopped) return;
      const done = d?.run?.status === "completed" || !!d?.launchError;
      if (!done) timer = setTimeout(poll, 15_000);
    };
    poll();
    return () => {
      stopped = true;
      clearTimeout(timer);
    };
  }, [fetchStatus]);

  // 1s ticker for elapsed times.
  useEffect(() => {
    const i = setInterval(() => setNow(Date.now()), 1000);
    return () => clearInterval(i);
  }, []);

  if (loading) {
    return (
      <main className="min-h-screen bg-black text-white flex items-center justify-center">
        <div className="text-center">
          <RefreshCw className="h-12 w-12 text-green-400 animate-spin mx-auto mb-4" />
          <p className="text-gray-400">Loading build status...</p>
        </div>
      </main>
    );
  }

  if (error || !data) {
    return (
      <main className="min-h-screen bg-black text-white flex items-center justify-center">
        <div className="text-center">
          <XCircle className="h-12 w-12 text-red-400 mx-auto mb-4" />
          <p className="text-red-400 mb-2">{error || "Build not found"}</p>
          <button
            onClick={() => {
              setLoading(true);
              setError(null);
              fetchStatus();
            }}
            className="text-green-400 hover:text-green-300 underline mr-4"
          >
            Retry
          </button>
          <Link href="/build" className="text-gray-400 hover:text-white underline">
            Back to builds
          </Link>
        </div>
      </main>
    );
  }

  const run = data.run;
  const runDone = run?.status === "completed";
  const succeeded = runDone && run?.conclusion === "success";
  const elapsed = run
    ? Math.max(
        0,
        Math.floor(
          ((runDone ? new Date(run.updatedAt).getTime() : now) -
            new Date(run.createdAt).getTime()) /
            1000
        )
      )
    : null;

  const badge = !run
    ? { text: data.launchError ? "LAUNCH FAILED" : "QUEUED", cls: "bg-yellow-500/20 text-yellow-300" }
    : run.status === "queued"
      ? { text: "QUEUED ON GITHUB", cls: "bg-yellow-500/20 text-yellow-300" }
      : run.status === "in_progress"
        ? { text: "BUILDING", cls: "bg-green-500/20 text-green-400" }
        : succeeded
          ? { text: "SUCCESS", cls: "bg-green-500/20 text-green-400" }
          : { text: (run.conclusion || "COMPLETED").toUpperCase(), cls: "bg-red-500/20 text-red-400" };

  return (
    <main className="min-h-screen bg-black text-white relative overflow-hidden">
      <DottedSurface className="opacity-20" />
      <div className="container mx-auto px-4 sm:px-6 py-8 sm:py-12 relative z-10">
        <Link
          href="/build"
          className="inline-flex items-center gap-2 text-gray-400 hover:text-white transition-colors mb-4"
        >
          <ArrowLeft className="h-4 w-4" />
          <span>Back to Build</span>
        </Link>

        <div className="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-4 mb-8">
          <div>
            <h1 className="text-3xl sm:text-4xl font-bold mb-1">
              {run ? `Build run #${run.number}` : "Build"}
            </h1>
            <p className="text-gray-400 text-sm font-mono">{data.pipelineId}</p>
            <p className="text-gray-400 text-sm">
              {run
                ? `Started on GitHub: ${new Date(run.createdAt).toLocaleString()}`
                : data.createdAt
                  ? `Submitted: ${new Date(data.createdAt).toLocaleString()}`
                  : "Start time unavailable"}
            </p>
            <div className="flex flex-wrap items-center gap-3 mt-3">
              <span className={`px-3 py-1 rounded-full text-xs font-bold ${badge.cls}`}>
                {badge.text}
              </span>
              {elapsed !== null && (
                <span className="font-mono text-sm bg-white/5 px-3 py-1 rounded-full text-gray-300 flex items-center gap-1">
                  <Clock className="h-3 w-3" />
                  {runDone ? "Duration" : "Elapsed"}: {fmtDuration(elapsed)}
                </span>
              )}
              {data.features && (
                <span className="text-xs bg-white/5 px-3 py-1 rounded-full text-gray-400">
                  {[
                    data.features.basicTools ? "basic tools" : null,
                    data.features.iso ? "ISO" : null,
                    ...(data.features.targets || []),
                  ]
                    .filter(Boolean)
                    .join(" · ") || "base system"}
                </span>
              )}
            </div>
          </div>

          <div className="flex flex-wrap gap-3">
            {run && (
              <a
                href={run.htmlUrl}
                target="_blank"
                rel="noreferrer"
                className="px-4 py-2 bg-white/5 hover:bg-white/10 border border-white/10 rounded-lg transition-colors flex items-center gap-2"
              >
                <ExternalLink className="h-4 w-4" />
                <span>View full logs on GitHub</span>
              </a>
            )}
            {succeeded && (
              <a
                href={data.releaseUrl}
                target="_blank"
                rel="noreferrer"
                className="px-4 py-2 bg-green-500/20 hover:bg-green-500/30 border border-green-500/30 text-green-400 rounded-lg transition-colors flex items-center gap-2"
              >
                <Download className="h-4 w-4" />
                <span>Download from Release</span>
              </a>
            )}
            <button
              onClick={fetchStatus}
              className="px-4 py-2 bg-white/5 hover:bg-white/10 border border-white/10 rounded-lg transition-colors flex items-center gap-2"
            >
              <RefreshCw className="h-4 w-4" />
              <span>Refresh</span>
            </button>
          </div>
        </div>

        {data.launchError && (
          <div className="bg-red-500/10 border border-red-500/30 rounded-2xl p-6 mb-6 flex gap-3">
            <AlertTriangle className="h-5 w-5 text-red-400 shrink-0" />
            <div>
              <p className="font-bold text-red-400">The build never launched</p>
              <p className="text-sm text-gray-300 mt-1">{data.launchError}</p>
            </div>
          </div>
        )}

        {!run && !data.launchError && (
          <div className="bg-gray-900/50 border border-white/10 rounded-2xl p-6 flex gap-3">
            <Loader2 className="h-5 w-5 text-green-400 animate-spin shrink-0" />
            <div>
              <p className="font-bold">Build queued — waiting for the build runner</p>
              <p className="text-sm text-gray-400 mt-1">
                {data.note ||
                  "GitHub has not registered the run yet. This page checks every 15 seconds and will show the real steps as soon as it appears."}
              </p>
            </div>
          </div>
        )}

        {data.jobs.map((job) => (
          <div
            key={job.name}
            className="bg-gray-900/50 border border-white/10 rounded-2xl p-6 mb-6"
          >
            <div className="flex items-center justify-between mb-4">
              <h3 className="text-xl font-bold">{job.name}</h3>
              <span className="text-xs font-mono text-gray-400">
                {job.status}
                {job.conclusion ? ` · ${job.conclusion}` : ""}
              </span>
            </div>
            <ol className="space-y-1">
              {job.steps.map((step) => {
                const secs = stepSecs(step, now);
                const active = step.status === "in_progress";
                return (
                  <li
                    key={step.name}
                    className={`flex items-center gap-3 px-3 py-2 rounded-lg text-sm ${
                      active
                        ? "bg-green-500/10 border border-green-500/30 text-white"
                        : step.conclusion === "skipped"
                          ? "text-gray-600"
                          : "text-gray-300"
                    }`}
                  >
                    <StepIcon step={step} />
                    <span className="flex-1">{step.name}</span>
                    {secs !== null && (
                      <span className="font-mono text-xs text-gray-500">
                        {fmtDuration(secs)}
                      </span>
                    )}
                  </li>
                );
              })}
            </ol>
          </div>
        ))}

        {runDone && !succeeded && (
          <p className="text-sm text-gray-400">
            The run finished with conclusion{" "}
            <span className="text-red-400 font-bold">{run?.conclusion}</span>.
            Open the GitHub run above to see the failing step's log.
          </p>
        )}
      </div>
    </main>
  );
}
