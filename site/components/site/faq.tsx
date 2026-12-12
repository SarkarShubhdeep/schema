import { Accordion, AccordionContent, AccordionItem, AccordionTrigger } from "@/components/ui/accordion";
import { site } from "@/lib/site";
import { Container, SectionHeading } from "./bits";

const faqs: { q: string; a: React.ReactNode }[] = [
  {
    q: "Is Schema really free?",
    a: "Yes. It costs nothing, has no paid tier, and the code is MIT licensed.",
  },
  {
    q: "Where is my data kept?",
    a: (
      <>
        On your Mac, in the app’s own database. Schema has no account and no servers, and sends nothing anywhere. See
        the <a href={site.links.privacy}>privacy policy</a>.
      </>
    ),
  },
  {
    q: "Does it sync between Macs, or to an iPhone?",
    a: "Not yet. Schema runs on one Mac, and your data stays on it.",
  },
  {
    q: "Which Macs does it run on?",
    a: "Any Mac running macOS 14 Sonoma or later.",
  },
  {
    q: "How do I report a bug or ask for a feature?",
    a: (
      <>
        <a href={site.links.newIssue}>Open an issue on GitHub</a>. For a bug, include the version from Settings › About,
        your macOS version, and the steps that make it happen.
      </>
    ),
  },
];

export function Faq() {
  return (
    <section id="faq" className="scroll-mt-16 pt-[72px] md:pt-[120px]">
      <Container className="grid items-start gap-3 md:grid-cols-[320px_minmax(0,1fr)] md:gap-10 lg:grid-cols-[400px_minmax(0,1fr)] lg:gap-16">
        <SectionHeading eyebrow="FAQ" title="Questions" />
        <Accordion defaultValue={[0]}>
          {faqs.map((f, i) => (
            <AccordionItem key={f.q} value={i} className="border-b last:border-b-0">
              <AccordionTrigger className="items-center rounded-none py-4 text-base leading-[22px] font-semibold hover:no-underline md:py-5 md:text-[17px] md:leading-6">
                {f.q}
              </AccordionTrigger>
              <AccordionContent className="pb-5 text-[15px] leading-[23px] text-muted-foreground">
                <p>{f.a}</p>
              </AccordionContent>
            </AccordionItem>
          ))}
        </Accordion>
      </Container>
    </section>
  );
}
