import Image, { type StaticImageData } from "next/image";
import { KeyboardIcon, LockIcon, PanelsTopLeftIcon } from "lucide-react";
import search from "@/assets/search.jpg";
import tags from "@/assets/tags.jpg";
import task from "@/assets/task.jpg";
import pomodoro from "@/assets/pomodoro.jpg";
import habits from "@/assets/habits.jpg";
import { cn } from "@/lib/utils";
import { Chip, Container, Kbd, SectionHeading } from "./bits";

const promises = [
  {
    icon: KeyboardIcon,
    title: "Keyboard first",
    text: "Every action has a shortcut. ⌘K finds any page, task or line, and runs commands.",
  },
  {
    icon: PanelsTopLeftIcon,
    title: "Pages, not folders",
    text: "To-do lists and scratchpads side by side, tied together with #tags and @ mentions.",
  },
  {
    icon: LockIcon,
    title: "Yours, on your Mac",
    text: "No account, no analytics, no servers. Your data is a file on your Mac.",
  },
];

type Feature = {
  title: string;
  shortcut: string;
  text: string;
  image: StaticImageData;
  alt: string;
  /** How far down the screenshot the crop starts, as a share of its height. */
  y: number;
  /** Spans both columns on wider screens, showing the page and the panel beside it. */
  wide?: { y: number };
};

const features: Feature[] = [
  {
    title: "Search everything",
    shortcut: "⌘K",
    text: "Pages, tags, tasks and lines inside pages in one field, plus commands like New page.",
    image: search,
    alt: "Search open over Today, listing pages and commands",
    y: 0.06,
  },
  {
    title: "#tags and synced blocks",
    shortcut: "#",
    text: "Tag a line anywhere and it shows on the tag’s page, editable in both places.",
    image: tags,
    alt: "The #chores tag page, gathering tagged to-dos from two pages",
    y: 0.06,
  },
  {
    title: "Tasks as pages",
    shortcut: "⌘↩",
    text: "Open any task to write notes, set a reminder or build a routine.",
    image: task,
    alt: "A task opened as a page, with notes, a checklist and its properties",
    y: 0.06,
  },
  {
    title: "Pomodoro",
    shortcut: "⌘T",
    text: "Focus timers with a week and a year of the time you put in.",
    image: pomodoro,
    alt: "Pomodoro with two timers running and one paused",
    y: 0.12,
  },
  {
    title: "Habits",
    shortcut: "⌘T",
    text: "A square per day for each habit. Click a name to see its year.",
    image: habits,
    alt: "Habits with one habit's year open under its row",
    y: 0.2,
    wide: { y: 0.12 },
  },
];

const more = ["Quick note", "@ mentions", "Snippets", "Replace as you type", "Reminders", "Routines", "Back and forward", "Dark mode"];

export function Promises() {
  return (
    <Container className="grid gap-7 pt-14 md:grid-cols-3 md:gap-10 md:pt-[88px]">
      {promises.map(({ icon: Icon, title, text }) => (
        <div key={title}>
          <div className="hidden size-9 items-center justify-center rounded-lg bg-muted md:flex">
            <Icon className="size-[18px]" strokeWidth={1.6} />
          </div>
          <h3 className="text-[17px] leading-6 font-semibold md:mt-4">{title}</h3>
          <p className="mt-1 text-[15px] leading-[23px] text-muted-foreground md:mt-1.5">{text}</p>
        </div>
      ))}
    </Container>
  );
}

export function Features() {
  return (
    <section id="features" className="scroll-mt-16 pt-[72px] md:pt-[120px]">
      <Container>
        <SectionHeading eyebrow="Features" title="Everything in one window">
          Plan the day, write things down and keep track of habits without switching apps.
        </SectionHeading>

        <div className="mt-6 grid gap-4 md:mt-10 md:grid-cols-2 md:gap-6">
          {features.map((f) => (
            <div key={f.title} className={cn("overflow-hidden rounded-2xl border bg-card", f.wide && "md:col-span-2")}>
              <div className="px-[18px] pt-[18px] pb-3.5 md:px-6 md:pt-6 md:pb-5">
                <div className="flex items-center gap-2.5">
                  <h3 className="text-base font-semibold md:text-[17px] md:leading-6">{f.title}</h3>
                  <Kbd>{f.shortcut}</Kbd>
                </div>
                <p className="mt-1 text-sm leading-[21px] text-muted-foreground md:mt-1.5 md:text-[15px] md:leading-[23px]">
                  {f.text}
                </p>
              </div>
              {/* Zoomed into the page column of a full-window screenshot. */}
              <div className={cn("relative mx-4 mb-4 h-[190px] overflow-hidden rounded-[10px] bg-muted md:mx-5 md:mb-5 md:h-[300px] md:rounded-xl", f.wide && "md:h-[400px]")}>
                <Image
                  src={f.image}
                  alt={f.alt}
                  sizes="(min-width: 768px) 900px, 640px"
                  className={cn(
                    "absolute -left-[48%] w-[190%] max-w-none translate-y-(--y)",
                    f.wide ? "md:-left-[20%] md:w-[118%] md:translate-y-(--y-wide)" : "md:-left-[40%] md:w-[172%]",
                  )}
                  style={{ "--y": `-${f.y * 100}%`, "--y-wide": `-${(f.wide?.y ?? f.y) * 100}%` } as React.CSSProperties}
                />
              </div>
            </div>
          ))}
        </div>

        <div className="mt-5 flex flex-wrap items-center gap-1.5 md:mt-7 md:gap-2">
          <span className="mr-1 hidden text-sm text-muted-foreground md:inline">And also</span>
          {more.map((m) => (
            <Chip key={m}>{m}</Chip>
          ))}
        </div>
      </Container>
    </section>
  );
}
