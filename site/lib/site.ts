const repo = "https://github.com/SarkarShubhdeep/schema";

// The public TestFlight link from App Store Connect (TestFlight › External
// Testing › Public Link). Until it is set, Download for Mac opens the repo.
const testFlightUrl = "";

export const site = {
  name: "Schema",
  description:
    "To-do lists, scratchpad pages and your day in one keyboard-first Mac app. Free and open source, and everything stays on your Mac.",
  repo,
  repoName: "SarkarShubhdeep/schema",
  downloadUrl: testFlightUrl || repo,
  links: {
    issues: `${repo}/issues`,
    goodFirstIssues: `${repo}/issues?q=is%3Aissue%20is%3Aopen%20label%3A%22good%20first%20issue%22`,
    pulls: `${repo}/pulls`,
    newIssue: `${repo}/issues/new`,
    changelog: `${repo}/blob/main/CHANGELOG.md`,
    privacy: `${repo}/blob/main/docs/PRIVACY.md`,
    license: `${repo}/blob/main/LICENSE`,
  },
} as const;
