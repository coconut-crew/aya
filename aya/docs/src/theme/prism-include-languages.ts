import prismIncludeLanguagesOriginal from "@theme-original/prism-include-languages"
import type { Prism } from "prism-react-renderer"

export default function prismIncludeLanguages(prism: typeof Prism): void {
	prismIncludeLanguagesOriginal(prism)
	prism.languages.luau = prism.languages.lua
}
