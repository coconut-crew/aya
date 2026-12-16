import { useThemeConfig } from "@docusaurus/theme-common"
import Content from "@theme-original/Navbar/Content"
import NavbarItem, { type Props as NavbarItemProps } from "@theme/NavbarItem"

export default function ContentWrapper() {
	const tabs = useThemeConfig().navbar.items.filter((item) => item.type === "docSidebar")

	return (
		<>
			<Content />
			<div className="navbar-tabs">
				{tabs.map((item) => (
					<NavbarItem key={String(item.sidebarId)} {...(item as NavbarItemProps)} />
				))}
			</div>
		</>
	)
}
