import { Container, Kbd, SectionHeading } from "./bits";

// From the app's shortcut list (Settings › Keyboard shortcuts).
const shortcuts: { action: string; keys: string[]; phone?: boolean }[] = [
  { action: "Search everything", keys: ["⌘K"], phone: true },
  { action: "New task", keys: ["N"], phone: true },
  { action: "Complete or reopen", keys: ["⇧", "↩"], phone: true },
  { action: "Open a task as a page", keys: ["⌘", "↩"] },
  { action: "New page", keys: ["⌘N"] },
  { action: "Back and forward", keys: ["⌘[", "⌘]"] },
  { action: "Find in the page", keys: ["⌘F"], phone: true },
  { action: "Quick note from any app", keys: ["⌃⌥N"], phone: true },
];

export function Keyboard() {
  return (
    <section className="pt-[72px] md:pt-[120px]">
      <Container className="grid items-start gap-5 md:grid-cols-[320px_minmax(0,1fr)] md:gap-10 lg:grid-cols-[400px_minmax(0,1fr)] lg:gap-16">
        <SectionHeading eyebrow="Keyboard" title="Your hands stay on the keys">
          Add tasks with dates in plain words, like “pay rent friday”, move through them with the arrows, and tick them off
          without the mouse. Every shortcut is listed in Settings.
        </SectionHeading>
        <div className="rounded-2xl border bg-card px-4 py-1 md:px-6 md:py-2">
          {shortcuts.map((s) => (
            <div
              key={s.action}
              className={`h-12 items-center justify-between border-b last:border-b-0 md:flex md:h-[52px] ${s.phone ? "flex" : "hidden"}`}
            >
              <span className="text-[15px]">{s.action}</span>
              <span className="flex gap-1.5">
                {s.keys.map((k) => (
                  <Kbd key={k}>{k}</Kbd>
                ))}
              </span>
            </div>
          ))}
        </div>
      </Container>
    </section>
  );
}
