import { ArrowRightIcon } from "lucide-react";
import { buttonVariants } from "@/components/ui/button";
import { cn } from "@/lib/utils";
import type { Release } from "@/lib/changelog";
import { site } from "@/lib/site";
import { Chip, Container, SectionHeading } from "./bits";

export function WhatsNew({ releases }: { releases: Release[] }) {
  const [latest, ...older] = releases;
  return (
    <section id="changelog" className="scroll-mt-16 pt-[72px] md:pt-[120px]">
      <Container className="grid items-start gap-5 md:grid-cols-[320px_minmax(0,1fr)] md:gap-10 lg:grid-cols-[400px_minmax(0,1fr)] lg:gap-16">
        <div>
          <SectionHeading eyebrow="Changelog" title="What’s new">
            <span className="hidden md:inline">A new version every week or two. The full history is in CHANGELOG.md.</span>
          </SectionHeading>
          <a
            href={site.links.changelog}
            className={cn(buttonVariants({ variant: "outline", size: "pill" }), "mt-6 hidden bg-card md:inline-flex")}
          >
            Read the full changelog <ArrowRightIcon className="size-4" />
          </a>
        </div>

        <div className="rounded-2xl border bg-card p-[18px] md:p-7">
          <div className="flex items-baseline gap-2.5 md:gap-3">
            <span className="text-lg font-bold md:text-xl">{latest.version}</span>
            <span className="text-[13px] text-faint md:text-sm">{latest.date}</span>
            <Chip className="ml-auto hidden h-6 px-2 text-xs md:inline-flex">Latest</Chip>
          </div>
          <ul className="mt-2.5 list-disc pl-5 text-sm leading-[21px] md:mt-3.5 md:text-[15px] md:leading-6">
            {latest.notes.slice(0, 3).map((n) => (
              <li key={n}>{n}.</li>
            ))}
          </ul>

          <div className="mt-6 hidden border-t md:block">
            {older.map((r) => (
              <div key={r.version} className="flex gap-4 border-b py-3.5 text-[15px]">
                <span className="w-14 shrink-0 font-semibold">{r.version}</span>
                <span className="w-[110px] shrink-0 text-faint">{r.shortDate}</span>
                <span className="truncate text-muted-foreground">{r.notes[0]}</span>
              </div>
            ))}
          </div>

          <a
            href={site.links.changelog}
            className={cn(buttonVariants({ variant: "outline", size: "pill" }), "mt-4 h-11 w-full bg-card md:hidden")}
          >
            Read the full changelog <ArrowRightIcon className="size-4" />
          </a>
        </div>
      </Container>
    </section>
  );
}
