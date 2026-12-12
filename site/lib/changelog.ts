import { readFileSync } from "node:fs";
import path from "node:path";

export type Release = {
  version: string;
  date: string; // "December 6, 2026"
  shortDate: string; // "Dec 6, 2026"
  notes: string[]; // first sentence of each entry, in order
  added: string[]; // the same, for the entries under "### Added" only
};

// The repo's CHANGELOG.md, read at build time so What's new is never out of date.
const changelogPath = path.join(process.cwd(), "..", "CHANGELOG.md");

// "Habits, a new tool in the sidebar under Pomodoro (#193). Every habit…"
// → "Habits, a new tool in the sidebar under Pomodoro"
function firstSentence(entry: string): string {
  const plain = entry
    .replace(/`([^`]*)`/g, "$1")
    .replace(/\*\*([^*]*)\*\*/g, "$1")
    .replace(/\s*\(#\d+\)/g, "");
  const end = plain.search(/\.(\s|$)/);
  return (end === -1 ? plain : plain.slice(0, end)).trim();
}

function formatDate(iso: string, month: "long" | "short"): string {
  const [y, m, d] = iso.split("-").map(Number);
  return new Date(Date.UTC(y, m - 1, d)).toLocaleDateString("en-US", {
    month,
    day: "numeric",
    year: "numeric",
    timeZone: "UTC",
  });
}

export function readReleases(limit: number): Release[] {
  const text = readFileSync(changelogPath, "utf8");
  const releases: Release[] = [];
  for (const section of text.split(/^## /m).slice(1)) {
    const heading = section.match(/^\[(\d[^\]]*)\]\s*[—-]\s*(\d{4}-\d{2}-\d{2})/);
    if (!heading) continue; // [Unreleased]
    const notes = [...section.matchAll(/^- (.+)$/gm)].map((m) => firstSentence(m[1]));
    const addedBlock = section.split(/^### /m).find((part) => part.startsWith("Added")) ?? "";
    const added = [...addedBlock.matchAll(/^- (.+)$/gm)].map((m) => firstSentence(m[1]));
    releases.push({
      version: heading[1],
      date: formatDate(heading[2], "long"),
      shortDate: formatDate(heading[2], "short"),
      notes,
      added,
    });
    if (releases.length === limit) break;
  }
  return releases;
}
