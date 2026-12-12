import Image from "next/image";
import { buttonVariants } from "@/components/ui/button";
import { cn } from "@/lib/utils";
import { site } from "@/lib/site";
import icon from "@/assets/icon.png";
import { Container, GitHubMark } from "./bits";
import { MobileMenu } from "./mobile-menu";

const nav = [
  { label: "Features", href: "#features" },
  { label: "Open source", href: "#open-source" },
  { label: "Changelog", href: "#changelog" },
  { label: "FAQ", href: "#faq" },
];

export function Wordmark({ size = 28 }: { size?: number }) {
  return (
    <span className="flex items-center gap-2.5">
      <Image src={icon} alt="" width={size} height={size} />
      <span className="text-base font-semibold">{site.name}</span>
    </span>
  );
}

export function Header() {
  return (
    <header className="sticky top-0 z-20 bg-background/85 backdrop-blur-md">
      <Container className="flex h-14 items-center justify-between md:h-16">
        <a href="#top" aria-label="Schema, back to the top">
          <Wordmark />
        </a>

        <nav className="hidden items-center gap-7 md:flex">
          {nav.map((item) => (
            <a
              key={item.href}
              href={item.href}
              className="text-sm font-medium text-muted-foreground transition-colors hover:text-foreground"
            >
              {item.label}
            </a>
          ))}
          <a href={site.repo} className={cn(buttonVariants({ variant: "outline", size: "pill" }), "h-9 bg-card px-3.5")}>
            <GitHubMark className="size-4" />
            GitHub
          </a>
        </nav>

        {/* Phones: GitHub and a menu of the same links. */}
        <div className="flex items-center gap-2 md:hidden">
          <a
            href={site.repo}
            aria-label="Schema on GitHub"
            className={cn(buttonVariants({ variant: "outline", size: "pill-icon" }), "bg-card")}
          >
            <GitHubMark className="size-4" />
          </a>
          <MobileMenu items={nav} />
        </div>
      </Container>
    </header>
  );
}
