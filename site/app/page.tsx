import { readReleases } from "@/lib/changelog";
import { Faq } from "@/components/site/faq";
import { Features, Promises } from "@/components/site/features";
import { Footer } from "@/components/site/footer";
import { Header } from "@/components/site/header";
import { Hero } from "@/components/site/hero";
import { Keyboard } from "@/components/site/keyboard";
import { OpenSource } from "@/components/site/open-source";
import { WhatsNew } from "@/components/site/whats-new";

export default function Home() {
  const releases = readReleases(12);
  // The hero pill names the newest thing added, and the version it came in.
  const newest = releases.find((r) => r.added.length > 0) ?? releases[0];

  return (
    <>
      <Header />
      <main>
        <Hero latest={{ version: newest.version, headline: newest.added[0] ?? newest.notes[0] }} />
        <Promises />
        <Features />
        <Keyboard />
        <OpenSource version={releases[0].version} />
        <WhatsNew releases={releases.slice(0, 4)} />
        <Faq />
      </main>
      <Footer />
    </>
  );
}
