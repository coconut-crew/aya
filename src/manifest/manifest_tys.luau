const path = require("@std/path")
const pkg_id = require("@src/pkg/utils/pkg_id")
const semver = require("@src/pkg/utils/semver")
const semver_range = require("@src/pkg/utils/semver_range")
const source_info = require("@src/pkg/sources/source_info")

--[[
	Resolved types meant for external use
]]

--- already resolved crate ID, unsure of specific lookup details for now
export type CrateId = string

export type DependencyDecl = {
	global_name: pkg_id.GlobalName,
	version: semver_range.Identity,
	source: source_info.Identity,
}

export type CrateManifest = {
	pkg: pkg_id.GlobalName,
	name: string,
	dir: path.Path,

	needs: { CrateId },
	exports: { path.Pathlike },
}

export type Package = {
	name: pkg_id.GlobalName,
	version: semver.Identity,
	dependencies: { DependencyDecl },

	crates: { CrateId },
}

export type WorkspaceManifest = {
	members: { path.Pathlike },
	lints: { CrateId },
	dev_dependencies: { DependencyDecl },
}

-- a crate declared by path, whose crate.aya still has to be read
export type UnreadCrate = {
	pkg: pkg_id.GlobalName,
	name: string,
	dir: path.Path,
}

-- everything one manifest file declares; entries declared by path are left unread
export type ParsedFile = {
	workspace: WorkspaceManifest?,
	packages: { Package },
	crates: { CrateManifest },

	-- package.aya paths
	unread_packages: { path.Path },
	unread_crates: { UnreadCrate },
}

export type ProjectTree = {
	workspace: WorkspaceManifest,
	crate_manifests: {
		[CrateId]: CrateManifest,
	},
	pkg_manifest: Package,
}

--[[
	Internal types which get parsed into the above
]]
export type RDependencyDecl = {
	version: string,
	github: string,
}

export type RDependencies = { [string]: RDependencyDecl }

export type RStandaloneCrateManifest = {
	needs: { string }?,
	exports: { string }?,
}

export type RNestedCrateDecl =
	| {
		path: string,
		visibility: string,
		needs: nil,
		exports: nil,
	}
	| {
		path: nil,
		visibility: string,

		needs: { string },
		exports: { string },
	}

export type RStandalonePackage = {
	name: string,
	version: string,
	dependencies: RDependencies?,
	crates: { [string]: RNestedCrateDecl }?,
}

export type RNestedPackageDecl =
	| {
		path: string,
		version: nil,
		dependencies: nil,
		crates: nil,
	}
	| {
		path: nil,
		version: string,
		dependencies: RDependencies?,
		crates: { [string]: RNestedCrateDecl }?,
	}

export type RWorkspace = {
	members: { string }?,
	lints: { string }?,
	dev_dependencies: RDependencies?,
}

export type RRootManifest = {
	workspace: RWorkspace?,
	packages: { [string]: RNestedPackageDecl }?,
}

return nil
