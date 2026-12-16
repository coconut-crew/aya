import { useColorMode } from "@docusaurus/theme-common"
import ColorModeToggle from "@theme/ColorModeToggle"
import type { Props } from "@theme/Navbar/ColorModeToggle"

export default function NavbarColorModeToggle({ className }: Props) {
	const { colorMode, setColorMode } = useColorMode()
	return (
		<ColorModeToggle
			className={className}
			respectPrefersColorScheme={false}
			value={colorMode}
			onChange={setColorMode}
		/>
	)
}
