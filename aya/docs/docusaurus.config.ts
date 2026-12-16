import { type CatppuccinFlavor, flavors } from "@catppuccin/palette"
import type * as Preset from "@docusaurus/preset-classic"
import type { Config } from "@docusaurus/types"
import type { PrismTheme } from "prism-react-renderer"
import sidebars from "./sidebars"
import type { Repo } from "./src/components/RepoNavbarItem"

const repository = "coconut-crew/aya"

async function getJson(url: string): Promise<any> {
	const response = await fetch(url)
	if (!response.ok) {
		throw new Error(`${url} answered ${response.status}`)
	}

	return response.json()
}

async function fetchRepo(name: string): Promise<Repo | undefined> {
	try {
		const [repo, releases] = await Promise.all([
			getJson(`https://api.github.com/repos/${name}`),
			getJson(`https://api.github.com/repos/${name}/releases?per_page=1`),
		])
		return {
			name,
			tag: releases[0]?.tag_name,
			stars: repo.stargazers_count,
			forks: repo.forks_count,
		}
	} catch (error) {
		console.warn(`could not fetch ${name} from github: ${error}`)
		return undefined
	}
}

function prismTheme({ colors }: CatppuccinFlavor): PrismTheme {
	return {
		plain: { color: colors.text.hex, backgroundColor: colors.mantle.hex },
		styles: [
			{
				types: ["comment", "prolog", "doctype", "cdata"],
				style: { color: colors.overlay2.hex, fontStyle: "italic" },
			},
			{
				types: ["keyword", "atrule", "important"],
				style: { color: colors.mauve.hex },
			},
			{
				types: ["string", "char", "attr-value", "inserted"],
				style: { color: colors.green.hex },
			},
			{
				types: ["number", "boolean", "constant", "symbol"],
				style: { color: colors.peach.hex },
			},
			{
				types: ["function", "property", "tag"],
				style: { color: colors.blue.hex },
			},
			{
				types: ["class-name", "maybe-class-name", "attr-name"],
				style: { color: colors.yellow.hex },
			},
			{ types: ["builtin", "deleted"], style: { color: colors.red.hex } },
			{
				types: ["operator", "entity", "url"],
				style: { color: colors.sky.hex },
			},
			{ types: ["regex", "variable"], style: { color: colors.pink.hex } },
			{ types: ["punctuation"], style: { color: colors.overlay2.hex } },
		],
	}
}

const config: Config = {
	title: "aya",
	tagline: "{fast, secure, modular}: pick three",

	future: {
		v4: true,
	},

	url: "https://example.com",
	baseUrl: "/",

	organizationName: "coconut-crew",
	projectName: "aya",

	onBrokenLinks: "throw",

	i18n: {
		defaultLocale: "en",
		locales: ["en"],
	},

	presets: [
		[
			"classic",
			{
				docs: { sidebarPath: "./sidebars.ts" },
				blog: false,
				theme: {
					customCss: [
						"./src/css/colors.css",
						"./src/css/navbar.css",
						"./src/css/icons.css",
					],
				},
			} satisfies Preset.Options,
		],
	],

	themes: [
		[
			"@easyops-cn/docusaurus-search-local",
			{ hashed: true, indexBlog: false },
		],
	],

	themeConfig: {
		colorMode: {
			respectPrefersColorScheme: true,
		},
		navbar: {
			title: "aya",
			items: [
				{ type: "custom-repo", position: "left" },
				{
					type: "search",
					className: "navbar-search",
					position: "left",
				},
				...Object.keys(sidebars).map((sidebarId) => ({
					type: "docSidebar",
					sidebarId,
					className: "navbar-tab",
				})),
				{
					"href": `https://github.com/${repository}`,
					"aria-label": "GitHub",
					"className": "navbar-github",
					"position": "right",
				},
				{
					"href": "https://discord.gg/XPbRhAbzXH",
					"aria-label": "Discord",
					"className": "navbar-discord",
					"position": "right",
				},
			],
		},
		footer: {
			links: [
				{
					label: "MIT License",
					href: `https://github.com/${repository}/blob/main/LICENSE`,
				},
			],
		},
		prism: {
			theme: prismTheme(flavors.latte),
			darkTheme: prismTheme(flavors.mocha),
			additionalLanguages: ["lua"],
		},
	} satisfies Preset.ThemeConfig,
}

export default async function createConfig(): Promise<Config> {
	return { ...config, customFields: { repo: await fetchRepo(repository) } }
}
