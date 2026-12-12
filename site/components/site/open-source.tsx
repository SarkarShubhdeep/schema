import { ArrowRightIcon, StarIcon } from "lucide-react";
import { buttonVariants } from "@/components/ui/button";
import { cn } from "@/lib/utils";
import { site } from "@/lib/site";
import { Chip, Container, GitHubMark, SectionHeading } from "./bits";

const madeWith = [
  { title: "SwiftUI and SwiftData", text: "Native on macOS 14, no Electron." },
  { title: "TipTap editor", text: "Pages are written in a small web view." },
  { title: "No third-party SDKs", text: "Nothing phones home." },
];

const help = [
  { label: "Good first issues", href: site.links.goodFirstIssues },
  { label: "All open issues", href: site.links.issues },
  { label: "Pull requests", href: site.links.pulls },
];

export function OpenSource({ version }: { version: string }) {
  return (
    <section id="open-source" className="scroll-mt-16 pt-[72px] md:pt-[120px]">
      <Container>
        <SectionHeading eyebrow="Open source" title="Built in the open">
          Schema is free and MIT licensed. Every change starts as a GitHub issue and lands as a pull request with
          screenshots, so you can see how the app is made and help make it.
        </SectionHeading>

        <div className="mt-5 grid grid-cols-[minmax(0,1fr)] gap-3 md:mt-10 md:grid-cols-3 md:gap-6">
          <div className="flex flex-col gap-4 rounded-2xl border bg-card p-[18px] md:col-span-3 md:flex-row md:items-center md:justify-between md:p-6">
            <div className="flex items-center gap-4">
              <GitHubMark className="hidden size-8 md:block" />
              <div>
                <a href={site.repo} className="text-base font-semibold hover:underline md:text-[17px]">
                  {site.repoName}
                </a>
                <div className="mt-0.5 hidden text-sm text-muted-foreground md:block">
                  A quiet, keyboard-first Mac app for tasks and notes
                </div>
              </div>
            </div>
            <div className="flex flex-col gap-4 md:flex-row md:items-center md:gap-2">
              <div className="flex gap-1.5 md:gap-2">
                <Chip>Swift</Chip>
                <Chip>MIT License</Chip>
                <Chip>v{version}</Chip>
              </div>
              <a href={site.repo} className={cn(buttonVariants({ variant: "outline", size: "pill" }), "h-11 bg-card md:ml-2 md:h-10")}>
                <StarIcon className="size-4" />
                Star on GitHub
              </a>
            </div>
          </div>

          <div className="rounded-2xl border bg-card p-[18px] md:p-6">
            <h3 className="text-base font-semibold md:text-[17px]">Build it yourself</h3>
            <p className="mt-1 mb-3 text-sm text-muted-foreground md:mt-1.5 md:mb-4 md:text-[15px] md:leading-[23px]">
              You need Xcode 15 or later on macOS 14.
            </p>
            <pre className="overflow-x-auto rounded-xl bg-[#151515] px-4 py-3.5 font-mono text-[12px] leading-5 text-[#f2f2ef] md:text-[13px] md:leading-[22px] dark:bg-black">
              {`git clone ${site.repo}\ncd schema\nopen Schema.xcodeproj`}
            </pre>
          </div>

          <div className="rounded-2xl border bg-card p-[18px] md:p-6">
            <h3 className="text-base font-semibold md:text-[17px]">Help out</h3>
            <p className="mt-1 text-sm text-muted-foreground md:mt-1.5 md:text-[15px] md:leading-[23px]">
              Report a bug or ask for something on{" "}
              <a href={site.links.issues} className="text-foreground underline underline-offset-3">
                GitHub Issues
              </a>
              . Issues marked <Chip className="h-6 px-2 text-xs">good first issue</Chip> are a good place to start a pull
              request.
            </p>
            <div className="mt-4 flex flex-col gap-2.5 text-[15px] font-medium md:mt-5">
              {help.map((h) => (
                <a key={h.label} href={h.href} className="inline-flex items-center gap-1.5 hover:underline">
                  {h.label} <ArrowRightIcon className="size-4" />
                </a>
              ))}
            </div>
          </div>

          <div className="rounded-2xl border bg-card p-[18px] md:p-6">
            <h3 className="text-base font-semibold md:text-[17px]">How it’s made</h3>
            <div className="mt-4 flex flex-col gap-3 text-[15px] leading-[22px]">
              {madeWith.map((m) => (
                <div key={m.title}>
                  <div className="font-medium">{m.title}</div>
                  <div className="text-muted-foreground">{m.text}</div>
                </div>
              ))}
            </div>
          </div>
        </div>
      </Container>
    </section>
  );
}
