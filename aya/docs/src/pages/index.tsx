import Link from "@docusaurus/Link"
import useDocusaurusContext from "@docusaurus/useDocusaurusContext"
import Heading from "@theme/Heading"
import Layout from "@theme/Layout"

export default function Home() {
	const { siteConfig } = useDocusaurusContext()

	return (
		<Layout description={siteConfig.tagline}>
			<header className="hero">
				<div className="container">
					<Heading as="h1" className="hero__title">
						{siteConfig.title}
					</Heading>
					<p className="hero__subtitle">{siteConfig.tagline}</p>
					<Link className="button button--secondary" href="https://github.com/coconut-crew/aya">
						GitHub
					</Link>
				</div>
			</header>
		</Layout>
	)
}
