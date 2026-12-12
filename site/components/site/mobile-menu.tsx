"use client";

import { useRef } from "react";
import { MenuIcon } from "lucide-react";
import { buttonVariants } from "@/components/ui/button";
import { cn } from "@/lib/utils";

/** The phone menu: a disclosure that closes again once a link is picked. */
export function MobileMenu({ items }: { items: { label: string; href: string }[] }) {
  const menu = useRef<HTMLDetailsElement>(null);
  return (
    <details ref={menu} className="relative">
      <summary
        aria-label="Menu"
        className={cn(
          buttonVariants({ variant: "outline", size: "pill-icon" }),
          "cursor-pointer list-none bg-card [&::-webkit-details-marker]:hidden",
        )}
      >
        <MenuIcon className="size-4" />
      </summary>
      <div className="absolute top-12 right-0 flex w-48 flex-col rounded-2xl border bg-popover p-2 shadow-[0_8px_24px_rgba(0,0,0,0.12)]">
        {items.map((item) => (
          <a
            key={item.href}
            href={item.href}
            onClick={() => menu.current?.removeAttribute("open")}
            className="rounded-lg px-3 py-2.5 text-[15px] hover:bg-accent"
          >
            {item.label}
          </a>
        ))}
      </div>
    </details>
  );
}
