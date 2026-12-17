const evaluate = require("@src/build/configure/evaluate")
const fs = require("@std/fs")
const json = require("@vendor/json")
const nir = require("@src/build/nir")
const nir_stats = require("@src/build/nir/nir_stats")
const path = require("@std/path")
const process = require("@std/process")
const system = require("@std/system")
const test = require("@std/test")
const tys = require("@src/build/configure/tys")

const ROOT = path.join(system.tmpdir(), `aya_nir_test_{process.pid()}`)

-- a crate directory holding one file per name
const function crate(name: string, files: { string }, dependencies: { string }): tys.Crate
	const dir = path.join(ROOT, name)
	fs.createDirectory(dir, { makeParents = true })
	for _, file in files do
		fs.writeStringToFile(path.join(dir, file), "return nil")
	end

	return { location = path.format(dir), dependencies = dependencies, format = "luau" }
end

-- client needs lib and is obfuscated by tool, which needs tool_lib
const function lower_project(): { nir_stats.NirStat }
	const config: tys.Config = {
		crates = {
			client = crate("client", { "init.luau", "main.luau" }, { "lib" }),
			lib = crate("lib", { "init.luau" }, {}),
			tool = crate("tool", { "init.luau" }, { "tool_lib" }),
			tool_lib = crate("tool_lib", { "init.luau" }, {}),
		},
		build_steps = {
			obfuscate = {
				implementer = "tool",
				input_fmt = "luau",
				output_fmt = "luau",
				relevant_attributes = { mode = true },
				relevant_dependencies = { luau = "direct" },
			},
		},
		rules = {
			{ kind = "add_build_step", step = "obfuscate", when = { kind = "is", crate = "client" } },
			{ kind = "set_attribute", attribute = "mode", value = "release", when = { kind = "is", crate = "client" } },
		},
		roots = { "client" },
		profile = {},
		tool_profile = {},
	}

	return nir.lower(evaluate.config(config), "out")
end

const function only_invocation(stats: { nir_stats.NirStat }): nir_stats.NirInvocation
	local found: nir_stats.NirInvocation? = nil
	for _, stat in stats do
		if stat.stat == "invocation" then
			assert(found == nil, "expected one invocation")
			found = stat
		end
	end

	assert(found, "expected an invocation")
	return found
end

const function source_of(stats: { nir_stats.NirStat }, name: string): nir_stats.NirSource
	const dir = path.format(path.join(ROOT, name))
	for _, stat in stats do
		if stat.stat == "source" and #stat.files > 0 and path.dirname(stat.files[1]) == dir then
			return stat
		end
	end

	error(`no source for {name}`)
end

-- { [formatted path]: true }
const function path_set(paths: { path.Path }): { [string]: true }
	const set = {}
	for _, item in paths do
		set[path.format(item)] = true
	end

	return set
end

test.suite("nir.lower", function(suite)
	suite:afterEach(function()
		if fs.exists(ROOT) then
			fs.removeDirectory(ROOT, { recursive = true })
		end
	end)

	suite:case("lists every file of a source crate", function(t)
		const source = source_of(lower_project(), "client")

		t.eq(#source.files, 2)
	end)

	suite:case("makes a step wait on its source, its tool, the tool's dependencies and its inputs", function(t)
		const stats = lower_project()
		const needs = path_set(only_invocation(stats).needs)

		for _, name in { "client", "lib", "tool", "tool_lib" } do
			t.that(needs[path.format(source_of(stats, name).stamp)], `step does not wait on {name}`)
		end
	end)

	suite:case("writes the step's output next to its stamp", function(t)
		const invocation = only_invocation(lower_project())

		t.eq(`{path.format(invocation.dst)}.stamp`, path.format(invocation.stamp))
	end)

	suite:case("runs the tool from its crate and the step from the crate it builds", function(t)
		const invocation = only_invocation(lower_project())

		t.eq(path.format(invocation.tool), path.format(path.join(ROOT, "tool")))
		t.eq(path.format(invocation.src), path.format(path.join(ROOT, "client")))
	end)

	suite:case("names the step, its attributes and its inputs in the rsp", function(t)
		const rsp: any = json.deserialize(only_invocation(lower_project()).rsp_content)

		t.eq(rsp.step, "obfuscate")
		t.eq(rsp.attributes.mode, "release")
		t.eq(#rsp.inputs.luau, 1)
		t.eq(rsp.inputs.luau[1].crate, "lib")
		t.eq(rsp.inputs.luau[1].dir, path.format(path.join(ROOT, "lib")))
		t.eq(#rsp.tool_dependencies, 1)
		t.eq(rsp.tool_dependencies[1].crate, "tool_lib")
	end)

	suite:case("targets a root crate at its final artifact and every artifact under it", function(t)
		const stats = lower_project()
		const invocation = only_invocation(stats)

		for _, stat in stats do
			if stat.stat ~= "target" then
				continue
			end

			t.eq(stat.crate, "client")
			t.eq(#stat.needs, 2)

			const needs = path_set(stat.needs)
			t.that(needs[path.format(invocation.stamp)], "target does not build the step's output")
			t.that(needs[path.format(source_of(stats, "lib").stamp)], "target does not include lib")
			return
		end

		error("no target")
	end)
end)

-- the path with the platform's separators, as the emitter writes it
const function native(text: string): string
	return path.format(path.parse(text))
end

test.suite("nir.emit", function(suite)
	const function invocation(rsp_content: string): nir_stats.NirInvocation
		return {
			stat = "invocation",
			tool = "tools/obfuscate",
			src = "crates/client",
			dst = "out/abc",
			rsp = path.parse("out/abc.rsp"),
			rsp_content = rsp_content,
			stamp = path.parse("out/abc.stamp"),
			needs = { path.parse("out/src.stamp"), path.parse("out/tool.stamp") },
		}
	end

	suite:case("declares the step rule with an rsp file", function(t)
		const output = nir.emit({})

		t.strContains(output, "rule step\n")
		t.strContains(output, "  rspfile = $rsp\n")
		t.strContains(output, "  rspfile_content = $rsp_content\n")
	end)

	suite:case("builds a step's stamp from the stamps it needs", function(t)
		const output = nir.emit({ invocation("{}") })

		t.strContains(output, `build {native("out/abc.stamp")}: step {native("out/src.stamp")}`)
	end)

	suite:case("escapes dollar signs in the rsp content once", function(t)
		const output = nir.emit({ invocation(`\{"mode":"$x"\}`) })

		t.strContains(output, `  rsp_content = \{"mode":"$$x"\}\n`)
	end)

	suite:case("aliases a source stamp to its files and a root crate to its stamps", function(t)
		const output = nir.emit({
			{ stat = "source", stamp = path.parse("out/src.stamp"), files = { path.parse("crates/lib/init.luau") } },
			{ stat = "target", crate = "client", needs = { path.parse("out/src.stamp") } },
		})

		t.strContains(output, `: phony {native("crates/lib/init.luau")}\n`)
		t.strContains(output, `build client: phony {native("out/src.stamp")}\n`)
	end)
end)
