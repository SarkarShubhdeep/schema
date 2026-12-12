import { cn } from "@/lib/utils";

/** The page's centred column: 1120 wide, with side margins on small screens. */
export function Container({ className, ...props }: React.ComponentProps<"div">) {
  return <div className={cn("mx-auto w-full max-w-[1160px] px-5", className)} {...props} />;
}

/** Small uppercase label above a section heading. */
export function Eyebrow({ children }: { children: React.ReactNode }) {
  return (
    <div className="text-[11px] leading-4 font-semibold tracking-[0.08em] text-muted-foreground uppercase">
      {children}
    </div>
  );
}

export function SectionHeading({
  eyebrow,
  title,
  children,
}: {
  eyebrow: string;
  title: string;
  children?: React.ReactNode;
}) {
  return (
    <div>
      <Eyebrow>{eyebrow}</Eyebrow>
      <h2 className="mt-2 font-heading text-[28px] leading-[34px] font-bold tracking-[-0.02em] md:text-4xl md:leading-[42px]">
        {title}
      </h2>
      {children && (
        <p className="mt-3 max-w-[640px] text-base leading-6 text-muted-foreground md:text-[17px] md:leading-[26px]">
          {children}
        </p>
      )}
    </div>
  );
}

/** A keycap, in the shade the app uses for shortcut hints. */
export function Kbd({ children, className }: { children: React.ReactNode; className?: string }) {
  return (
    <kbd
      className={cn(
        "inline-flex h-[26px] min-w-7 items-center justify-center rounded-md bg-muted px-[7px] font-sans text-[13px] font-medium whitespace-nowrap text-foreground",
        className,
      )}
    >
      {children}
    </kbd>
  );
}

/** A small static label with 8px corners (not a pill: it isn't pressable). */
export function Chip({ children, className }: { children: React.ReactNode; className?: string }) {
  return (
    <span
      className={cn(
        "inline-flex h-[30px] items-center rounded-lg bg-muted px-3 text-[13px] whitespace-nowrap text-foreground",
        className,
      )}
    >
      {children}
    </span>
  );
}

export function GitHubMark({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 16 16" fill="currentColor" aria-hidden className={className}>
      <path d="M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15-.68-.52-.01-.53.63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82.64-.18 1.32-.27 2-.27.68 0 1.36.09 2 .27 1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54.73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.01 8.01 0 0016 8c0-4.42-3.58-8-8-8z" />
    </svg>
  );
}
