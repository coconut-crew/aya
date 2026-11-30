const manifest_tys = require("@src/manifest/manifest_tys")
const path = require("@std/path")
const pkg_id = require("@src/pkg/utils/pkg_id")
const semver = require("@src/pkg/utils/semver")
const semver_range = require("@src/pkg/utils/semver_range")
const yaml_luau = require("@pkg/yaml_luau")

-- names and owners end up in a remote url and in filesystem paths, so no separators or leading dots
const SEGMENT_PATTERN = "^[%w_][%w_%.%-]*$"
const PACKAGE_FILE_NAME = "package.aya"

-- `key: ~` should read the same as a missing key
const function strip_null(value: unknown): any
	if value == yaml_luau.null then
		return nil
	end

	if type(value) ~= "table" then
		return value
	end

	const copy = {}
	for key, item in value do
		copy[key] = strip_null(item)
	end

	return copy
end

const function assert_name(name: unknown, what: string)
	assert(
		type(name) == "string" and string.find(name, SEGMENT_PATTERN),
		`invalid {what} name "{name}", only letters, digits, "_", "-" and "." are allowed`
	)
end

-- returns any so callers can treat the checked table as whatever raw type they expect
const function optional_table(value: unknown, what: string): any
	assert(value == nil or type(value) == "table", `{what} must be a table`)
	return value or {}
end

const function optional_string_list(value: unknown, what: string): any
	for _, item in optional_table(value, what) do
		assert(type(item) == "string", `{what} entries must be strings`)
	end

	return value or {}
end

-- implicit caret operator
const function version_with_default_caret(text: string): semver_range.Identity
	if semver_range.operators[string.sub(text, 1, 1)] then
		return semver_range.parse(text)
	end

	return semver_range.parse("^" .. text)
end

-- `<package>/<crate>`, or a bare `<crate>` inside the current package
const function crate_id(current_pkg: pkg_id.GlobalName, locator: string): manifest_tys.CrateId
	const parts = string.split(locator, "/")
	if #parts == 1 then
		return `{current_pkg}/{locator}`
	end

	assert(#parts == 2, `invalid crate locator "{locator}", expected <package>/<crate>`)
	return `{pkg_id.global_name(parts[1])}/{parts[2]}`
end

const function parse_dependencies(raw: unknown, what: string): { manifest_tys.DependencyDecl }
	const decls: manifest_tys.RDependencies = optional_table(raw, what)
	const parsed: { manifest_tys.DependencyDecl } = {}
	const seen: { [pkg_id.GlobalName]: true } = {}

	for raw_name, decl in decls do
		assert_name(raw_name, "dependency")
		assert(type(decl) == "table", `{raw_name}: the dependency must be a table`)
		assert(decl.github, `{raw_name}: non-github dependencies are unsupported at this time`)
		assert_name(decl.github, "github owner")
		assert(type(decl.version) == "string", `{raw_name}: version must be a string`)

		const global_name = pkg_id.global_name(raw_name)
		assert(not seen[global_name], `duplicate dependency {global_name}, names are case insensitive`)
		seen[global_name] = true

		const dependency: manifest_tys.DependencyDecl = {
			global_name = global_name,
			version = version_with_default_caret(decl.version),
			source = {
				type = "git",
				remote = `https://github.com/{decl.github}/{global_name}.git`,
			},
		}

		table.insert(parsed, dependency)
	end

	return parsed
end

-- a crate.aya, or a crate declared inline in a package
const function parse_crate(
	raw: { read needs: unknown, read exports: unknown },
	pkg: pkg_id.GlobalName,
	name: string,
	dir: path.Path
): manifest_tys.CrateManifest
	const needs: { manifest_tys.CrateId } = {}
	for _, locator in optional_string_list(raw.needs, `{name}.needs`) do
		table.insert(needs, crate_id(pkg, locator))
	end

	return {
		pkg = pkg,
		name = name,
		dir = dir,

		needs = needs,
		exports = optional_string_list(raw.exports, `{name}.exports`),
	}
end

-- crate paths are relative to `dir`
const function add_package(file: manifest_tys.ParsedFile, raw_name: unknown, raw: any, dir: path.Path)
	assert_name(raw_name, "package")
	assert(type(raw.version) == "string", `{raw_name}: version must be a string`)

	const name = pkg_id.global_name(raw_name :: string)
	const crates: { [string]: manifest_tys.RNestedCrateDecl } = optional_table(raw.crates, `{name}.crates`)
	const crate_ids: { manifest_tys.CrateId } = {}

	for crate_name, decl in crates do
		assert_name(crate_name, "crate")
		assert(type(decl) == "table", `{name}/{crate_name}: the crate must be a table`)
		table.insert(crate_ids, `{name}/{crate_name}`)

		if decl.path == nil then
			table.insert(file.crates, parse_crate(decl, name, crate_name, dir))
			continue
		end

		assert(type(decl.path) == "string", `{name}/{crate_name}: path must be a string`)
		table.insert(file.unread_crates, { pkg = name, name = crate_name, dir = path.join(dir, decl.path) })
	end

	table.insert(file.packages, {
		name = name,
		version = semver.parse(raw.version),
		dependencies = parse_dependencies(raw.dependencies, `{name}.dependencies`),

		crates = crate_ids,
	})
end

const function empty_file(): manifest_tys.ParsedFile
	return { packages = {}, crates = {}, unread_packages = {}, unread_crates = {} }
end

const manifest_parser = {}

-- paths in the result are relative to the directory holding project.aya
function manifest_parser.project_file(raw: unknown): manifest_tys.ParsedFile
	const project: manifest_tys.RRootManifest = optional_table(strip_null(raw), "project.aya")
	const file = empty_file()

	if project.workspace then
		const workspace: manifest_tys.RWorkspace = optional_table(project.workspace, "workspace")
		const members = optional_string_list(workspace.members, "workspace.members")

		for _, member in members do
			table.insert(file.unread_packages, path.parse(member))
		end

		file.workspace = {
			members = members,
			lints = optional_string_list(workspace.lints, "workspace.lints"),
			dev_dependencies = parse_dependencies(workspace.dev_dependencies, "workspace.dev_dependencies"),
		}
	end

	const packages: { [string]: manifest_tys.RNestedPackageDecl } = optional_table(project.packages, "packages")
	for name, decl in packages do
		assert(type(decl) == "table", `{name}: the package must be a table`)

		if decl.path == nil then
			add_package(file, name, decl, path.parse("."))
			continue
		end

		assert(type(decl.path) == "string", `{name}: path must be a string`)
		table.insert(file.unread_packages, path.join(decl.path, PACKAGE_FILE_NAME))
	end

	return file
end

-- `dir` is the directory holding the package.aya
function manifest_parser.package_file(raw: unknown, dir: path.Pathlike): manifest_tys.ParsedFile
	const package: manifest_tys.RStandalonePackage = optional_table(strip_null(raw), "package.aya")
	const file = empty_file()

	add_package(file, package.name, package, path.parse(dir))
	return file
end

function manifest_parser.crate_file(raw: unknown, crate: manifest_tys.UnreadCrate): manifest_tys.CrateManifest
	return parse_crate(optional_table(strip_null(raw), "crate.aya"), crate.pkg, crate.name, crate.dir)
end

return table.freeze(manifest_parser)
