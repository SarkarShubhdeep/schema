import { site } from "@/lib/site";
import { Container, Eyebrow } from "./bits";
import { Wordmark } from "./header";

const columns = [
  {
    title: "Product",
    links: [
      { label: "Download", href: site.downloadUrl },
      { label: "Features", href: "#features" },
      { label: "Changelog", href: site.links.changelog },
      { label: "Privacy", href: site.links.privacy },
    ],
  },
  {
    title: "Project",
    links: [
      { label: "GitHub", href: site.repo },
      { label: "Issues", href: site.links.issues },
      { label: "Pull requests", href: site.links.pulls },
      { label: "License", href: site.links.license },
    ],
  },
];

export function Footer() {
  return (
    <footer className="mt-[72px] border-t md:mt-[120px]">
      <Container className="flex flex-col gap-6 pt-8 pb-10 md:flex-row md:justify-between md:pt-12 md:pb-14">
        <div className="flex flex-col">
          <Wordmark />
          <p className="mt-3 hidden max-w-[300px] text-sm leading-[21px] text-muted-foreground md:block">
            A quiet, keyboard-first Mac app for tasks and notes.
          </p>
          <p className="order-last mt-6 text-xs text-faint md:order-none md:text-[13px]">© 2026 Shubhdeep Sarkar · MIT License</p>
        </div>
        <div className="grid grid-cols-2 gap-3 text-sm leading-[30px] md:flex md:gap-20">
          {columns.map((c) => (
            <div key={c.title}>
              <div className="mb-1.5">
                <Eyebrow>{c.title}</Eyebrow>
              </div>
              {c.links.map((l) => (
                <a key={l.label} href={l.href} className="block hover:underline">
                  {l.label}
                </a>
              ))}
            </div>
          ))}
        </div>
      </Container>
    </footer>
  );
}
