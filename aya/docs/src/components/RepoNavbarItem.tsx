import Link from "@docusaurus/Link"
import useDocusaurusContext from "@docusaurus/useDocusaurusContext"
import { GitFork, Star, Tag } from "lucide-react"

export type Repo = { name: string; tag?: string; stars: number; forks: number }

export default function RepoNavbarItem({ mobile }: { mobile?: boolean }) {
	const repo = useDocusaurusContext().siteConfig.customFields?.repo as Repo | undefined
	if (mobile || !repo) {
		return null
	}

	return (
		<Link className="navbar__item navbar__link" href={`https://github.com/${repo.name}`}>
			<span className="repo">
				<span>
					{repo.name}
					<span className="repo__facts">
						{repo.tag && (
							<span>
								<Tag size={12} />
								{repo.tag}
							</span>
						)}
						<span>
							<Star size={12} />
							{repo.stars}
						</span>
						<span>
							<GitFork size={12} />
							{repo.forks}
						</span>
					</span>
				</span>
			</span>
		</Link>
	)
}
