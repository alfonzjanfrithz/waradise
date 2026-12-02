import { Heading } from "@modules/common/components/ui"
import LocalizedClientLink from "@modules/common/components/localized-client-link"

const Hero = () => {
  return (
    <div className="content-container flex min-h-[75vh] flex-col items-center justify-center gap-6 border-b border-ui-border-base bg-ui-bg-subtle py-16 text-center">
      <Heading
        level="h1"
        className="text-3xl leading-10 font-normal text-ui-fg-base"
      >
        Waradise
      </Heading>
      <p className="text-large-regular text-ui-fg-subtle">
        The shop is being prepared.
      </p>
      <LocalizedClientLink href="/store" className="text-ui-fg-interactive">
        Browse the store
      </LocalizedClientLink>
    </div>
  )
}

export default Hero
