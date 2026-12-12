import Image from "next/image";
import { ArrowRightIcon, DownloadIcon } from "lucide-react";
import { buttonVariants } from "@/components/ui/button";
import { cn } from "@/lib/utils";
import { site } from "@/lib/site";
import today from "@/assets/today.jpg";
import todayDark from "@/assets/today-dark.jpg";
import { Container } from "./bits";

export function Hero({ latest }: { latest: { version: string; headline: string } }) {
  return (
    <section id="top">
      <Container className="flex flex-col items-center pt-10 text-center md:pt-[88px]">
        <a
          href="#changelog"
          className="inline-flex h-8 max-w-full items-center gap-2 rounded-full border bg-card px-3.5 text-[13px] whitespace-nowrap transition-colors hover:bg-accent"
        >
          <span className="shrink-0 font-semibold">New in {latest.version}</span>
          <span className="text-faint">·</span>
          <span className="min-w-0 truncate text-muted-foreground">{latest.headline}</span>
          <ArrowRightIcon className="size-3.5 shrink-0 text-faint" />
        </a>

        <h1 className="mt-6 font-heading text-[38px] leading-[43px] font-bold tracking-[-0.022em] md:text-[56px] md:leading-[62px]">
          A quiet, fast home for <br className="hidden md:block" />
          your tasks and notes
        </h1>
        <p className="mt-4 max-w-[620px] text-[17px] leading-[25px] text-muted-foreground md:mt-5 md:text-[19px] md:leading-7">
          {site.description}
        </p>

        <div className="mt-7 flex w-full flex-col gap-2.5 md:mt-8 md:w-auto md:flex-row md:gap-3">
          <a href={site.downloadUrl} className={cn(buttonVariants({ variant: "brand", size: "pill-lg" }), "font-semibold")}>
            <DownloadIcon className="size-4" />
            Download for Mac
          </a>
          <a href={site.repo} className={cn(buttonVariants({ variant: "outline", size: "pill-lg" }), "bg-card")}>
            View the source on GitHub
          </a>
        </div>
        <p className="mt-4 text-[13px] text-faint">
          Free · macOS 14 Sonoma or later · Installs with TestFlight · MIT License
        </p>
      </Container>

      {/* The real app with demo data. On phones it bleeds off the right edge. */}
      <Container className="mt-9 pr-0 md:mt-14 md:pr-5">
        <div className="overflow-hidden rounded-l-[14px] border border-r-0 shadow-[0_24px_64px_rgba(0,0,0,0.10)] md:rounded-2xl md:border-r">
          <div className="-ml-[200px] w-[760px] md:ml-0 md:w-full">
            <Image src={today} alt="Schema's Today page: the day's tasks grouped by page, with reminders and the week beside them" priority className="block w-full dark:hidden" />
            <Image src={todayDark} alt="" priority className="hidden w-full dark:block" />
          </div>
        </div>
      </Container>
    </section>
  );
}
