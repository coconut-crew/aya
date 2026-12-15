const evaluate = require("@src/build/configure/evaluate")
const test = require("@std/test")
const tys = require("@src/build/configure/tys")

const function crate(dependencies: { string }, singleton: boolean?): tys.Crate
	return { location = "", dependencies = dependencies, format = "luau", singleton = singleton }
end

const function step(input_fmt: string, output_fmt: string): tys.BuildStep
	return { implementer = "tool", input_fmt = input_fmt, output_fmt = output_fmt, relevant_attributes = {} }
end

const function add_when(step_id: string, condition: tys.Term): tys.Rule
	return { kind = "add_build_step", step = step_id, when = condition }
end

const function set_when(attribute: string, value: string, condition: tys.Term): tys.Rule
	return { kind = "set_attribute", attribute = attribute, value = value, when = condition }
end

const function under(crate_id: string): tys.Term
	return { kind = "descendant_of", crate = crate_id }
end

const function is(crate_id: string): tys.Term
	return { kind = "is", crate = crate_id }
end

const function attribute_is(attribute: string, value: string): tys.Term
	return { kind = "attribute_eq", attribute = attribute, value = value }
end

-- adds the crate implementing every step, and an obfuscate step that keeps the format
const function make_config(crates: { [string]: tys.Crate }, rules: { tys.Rule }, roots: { string }): tys.Config
	crates.tool = crates.tool or crate({})

	return {
		crates = crates,
		build_steps = { obfuscate = step("luau", "luau") },
		rules = rules,
		roots = roots,
		profile = {},
		tool_profile = {},
	}
end

-- final artifacts of crate among everything root builds
const function finals_of(graph: tys.BuildGraph, root: string, crate_id: string): { tys.Artifact }
	const artifacts: { tys.Artifact } = {}
	for hash in graph.targets[root] do
		if graph.artifacts[hash].crate == crate_id then
			table.insert(artifacts, graph.artifacts[hash])
		end
	end

	return artifacts
end

const function invocation_of(artifact: tys.Artifact): tys.Invocation
	assert(artifact.kind == "built", "expected a built artifact")
	return artifact.step
end

test.suite("evaluate.config targets", function(suite)
	suite:case("targets only the final artifact of the root and of every unit under it", function(t)
		const graph = evaluate.config(make_config({
			client = crate({ "lib" }),
			lib = crate({}),
		}, { add_when("obfuscate", is("client")) }, { "client" }))

		const client = finals_of(graph, "client", "client")
		const lib = finals_of(graph, "client", "lib")

		t.eq(#client, 1)
		t.eq(client[1].kind, "built")
		t.eq(#lib, 1)
		t.eq(lib[1].kind, "source")
	end)

	suite:case("builds implementers with the tool profile, not the project profile", function(t)
		-- under the project profile the tool would obfuscate itself
		const config = make_config({ client = crate({}) }, {
			add_when("obfuscate", attribute_is("mode", "release")),
		}, { "client" })
		config.profile = { mode = "release" }

		const graph = evaluate.config(config)

		t.eq(invocation_of(finals_of(graph, "client", "client")[1]).build_step, "obfuscate")
	end)
end)

test.suite("evaluate.config contexts", function(suite)
	-- client needs a and b, which both need state; only a's side is obfuscated
	const function diamond(singleton: boolean): tys.Config
		return make_config({
			client = crate({ "a", "b" }),
			a = crate({ "state" }),
			b = crate({ "state" }),
			state = crate({}, singleton),
		}, { add_when("obfuscate", under("a")) }, { "client" })
	end

	suite:case("builds a crate once per context a rule tells apart", function(t)
		t.eq(#finals_of(evaluate.config(diamond(false)), "client", "state"), 2)
	end)

	suite:case("builds a crate once when no rule tells its contexts apart", function(t)
		const config = diamond(false)
		config.rules = {}

		t.eq(#finals_of(evaluate.config(config), "client", "state"), 1)
	end)

	suite:case("builds a singleton once per root, under every crate above it", function(t)
		const state = finals_of(evaluate.config(diamond(true)), "client", "state")

		t.eq(#state, 1)
		t.eq(invocation_of(state[1]).build_step, "obfuscate")
	end)

	suite:case("builds a singleton separately for roots that build it differently", function(t)
		const graph = evaluate.config(make_config({
			client = crate({ "state" }),
			server = crate({ "state" }),
			state = crate({}, true),
		}, { add_when("obfuscate", under("client")) }, { "client", "server" }))

		t.neq(finals_of(graph, "client", "state")[1].hash, finals_of(graph, "server", "state")[1].hash)
	end)

	suite:case("shares a singleton between roots that build it the same", function(t)
		const graph = evaluate.config(make_config({
			client = crate({ "state" }),
			server = crate({ "state" }),
			state = crate({}, true),
		}, {}, { "client", "server" }))

		t.eq(finals_of(graph, "client", "state")[1].hash, finals_of(graph, "server", "state")[1].hash)
	end)

	suite:case("builds a singleton with its root's attributes, not its dependent's", function(t)
		const graph = evaluate.config(make_config({
			client = crate({ "a" }),
			a = crate({ "state" }),
			state = crate({}, true),
		}, {
			set_when("mode", "release", is("a")),
			add_when("obfuscate", attribute_is("mode", "release")),
		}, { "client" }))

		t.eq(finals_of(graph, "client", "state")[1].kind, "source")
	end)
end)

test.suite("evaluate.config attributes", function(suite)
	suite:case("passes a crate's attributes on to its dependencies", function(t)
		const graph = evaluate.config(make_config({
			client = crate({ "lib" }),
			lib = crate({}),
		}, {
			set_when("mode", "release", is("client")),
			add_when("obfuscate", attribute_is("mode", "release")),
		}, { "client" }))

		t.eq(invocation_of(finals_of(graph, "client", "lib")[1]).build_step, "obfuscate")
	end)

	suite:case("lets a rule match an attribute an earlier rule set on the same crate", function(t)
		const graph = evaluate.config(make_config({ client = crate({}) }, {
			set_when("mode", "release", is("client")),
			add_when("obfuscate", attribute_is("mode", "release")),
		}, { "client" }))

		t.eq(finals_of(graph, "client", "client")[1].kind, "built")
	end)

	suite:case("lets a rule match an attribute a later rule set on the same crate", function(t)
		const graph = evaluate.config(make_config({ client = crate({}) }, {
			add_when("obfuscate", attribute_is("mode", "release")),
			set_when("mode", "release", is("client")),
		}, { "client" }))

		t.eq(finals_of(graph, "client", "client")[1].kind, "built")
	end)

	suite:case("follows a chain of rules that each enable the rule listed before it", function(t)
		const graph = evaluate.config(make_config({ client = crate({}) }, {
			add_when("obfuscate", attribute_is("third", "on")),
			set_when("third", "on", attribute_is("second", "on")),
			set_when("second", "on", attribute_is("first", "on")),
			set_when("first", "on", is("client")),
		}, { "client" }))

		t.eq(finals_of(graph, "client", "client")[1].kind, "built")
	end)

	suite:case("passes dependencies the attributes a crate settles on after every rule pass", function(t)
		const graph = evaluate.config(make_config({
			client = crate({ "lib" }),
			lib = crate({}),
		}, {
			add_when("obfuscate", attribute_is("mode", "release")),
			set_when("mode", "release", attribute_is("profile", "shipping")),
			set_when("profile", "shipping", is("client")),
		}, { "client" }))

		t.eq(finals_of(graph, "client", "lib")[1].kind, "built")
	end)

	suite:case("settles on the last matching rule when two rules set the same attribute", function(t)
		const config = make_config({ client = crate({}) }, {
			add_when("obfuscate", is("client")),
			set_when("mode", "debug", is("client")),
			set_when("mode", "release", is("client")),
		}, { "client" })
		config.build_steps.obfuscate.relevant_attributes = { mode = true }

		const graph = evaluate.config(config)

		t.eq(invocation_of(finals_of(graph, "client", "client")[1]).attributes, { mode = "release" })
	end)

	suite:case("keeps attributes set on a dependency out of the crates above it", function(t)
		const config = make_config({
			client = crate({ "lib" }),
			lib = crate({}),
		}, {
			add_when("obfuscate", is("client")),
			set_when("mode", "release", is("lib")),
		}, { "client" })
		config.build_steps.obfuscate.relevant_attributes = { mode = true }

		const graph = evaluate.config(config)

		t.eq(invocation_of(finals_of(graph, "client", "client")[1]).attributes, {})
	end)

	-- lib is reached under client and under server, each setting its own side
	const function two_sides(relevant_attributes: { [string]: true }): tys.Config
		const config = make_config({
			client = crate({ "lib" }),
			server = crate({ "lib" }),
			lib = crate({}),
		}, {
			set_when("side", "client", under("client")),
			set_when("side", "server", under("server")),
			add_when("obfuscate", is("lib")),
		}, { "client", "server" })
		config.build_steps.obfuscate.relevant_attributes = relevant_attributes

		return config
	end

	suite:case("shares an artifact between contexts that differ only in attributes the step ignores", function(t)
		const graph = evaluate.config(two_sides({}))

		t.eq(finals_of(graph, "client", "lib")[1].hash, finals_of(graph, "server", "lib")[1].hash)
	end)

	suite:case("separates artifacts of contexts that differ in an attribute the step reads", function(t)
		const graph = evaluate.config(two_sides({ side = true }))

		t.neq(finals_of(graph, "client", "lib")[1].hash, finals_of(graph, "server", "lib")[1].hash)
	end)
end)

test.suite("evaluate.config build steps", function(suite)
	suite:case("runs a step that keeps the format before one that changes it, whatever the rule order", function(t)
		const config = make_config({ client = crate({}) }, {
			add_when("bundle", is("client")),
			add_when("obfuscate", is("client")),
		}, { "client" })
		config.build_steps.bundle = step("luau", "bundle")

		const graph = evaluate.config(config)
		const bundled = invocation_of(finals_of(graph, "client", "client")[1])

		t.eq(bundled.build_step, "bundle")
		t.eq(invocation_of(graph.artifacts[bundled.artifact]).build_step, "obfuscate")
	end)

	suite:case("runs a step once when several rules add it", function(t)
		const graph = evaluate.config(make_config({ client = crate({}) }, {
			add_when("obfuscate", is("client")),
			add_when("obfuscate", { kind = "any", terms = { is("client") } }),
		}, { "client" }))
		const obfuscated = invocation_of(finals_of(graph, "client", "client")[1])

		t.eq(graph.artifacts[obfuscated.artifact].kind, "source")
	end)

	suite:case("passes a step only the attributes it reads, including ones set by later rules", function(t)
		const config = make_config({ client = crate({}) }, {
			add_when("obfuscate", is("client")),
			set_when("mode", "release", is("client")),
			set_when("unread", "x", is("client")),
		}, { "client" })
		config.build_steps.obfuscate.relevant_attributes = { mode = true }

		const graph = evaluate.config(config)

		t.eq(invocation_of(finals_of(graph, "client", "client")[1]).attributes, { mode = "release" })
	end)

	suite:case("orders transitive inputs with each crate before the crates it needs", function(t)
		const config = make_config({
			client = crate({ "a" }),
			a = crate({ "b" }),
			b = crate({}),
		}, { add_when("bundle", is("client")) }, { "client" })
		config.build_steps.bundle = step("luau", "bundle")
		config.build_steps.bundle.relevant_dependencies = { luau = "transitive" }

		const graph = evaluate.config(config)
		const inputs = invocation_of(finals_of(graph, "client", "client")[1]).inputs.luau

		t.eq(#inputs, 2)
		t.eq(graph.artifacts[inputs[1]].crate, "a")
		t.eq(graph.artifacts[inputs[2]].crate, "b")
	end)

	suite:case("reads a crate once when two paths build it the same way", function(t)
		-- the rule tells state's two contexts apart, but neither builds it differently
		const config = make_config({
			client = crate({ "a", "b" }),
			a = crate({ "state" }),
			b = crate({ "state" }),
			state = crate({}),
		}, {
			add_when("bundle", is("client")),
			set_when("side", "a", under("a")),
		}, { "client" })
		config.build_steps.bundle = step("luau", "bundle")
		config.build_steps.bundle.relevant_dependencies = { luau = "transitive" }

		const graph = evaluate.config(config)
		const inputs = invocation_of(finals_of(graph, "client", "client")[1]).inputs.luau

		t.eq(#inputs, 3)
	end)

	suite:case("gives direct inputs only the crates a crate names itself", function(t)
		const config = make_config({
			client = crate({ "a" }),
			a = crate({ "b" }),
			b = crate({}),
		}, { add_when("bundle", is("client")) }, { "client" })
		config.build_steps.bundle = step("luau", "bundle")
		config.build_steps.bundle.relevant_dependencies = { luau = "direct" }

		const graph = evaluate.config(config)
		const inputs = invocation_of(finals_of(graph, "client", "client")[1]).inputs.luau

		t.eq(#inputs, 1)
		t.eq(graph.artifacts[inputs[1]].crate, "a")
	end)

	suite:case("reads a dependency at its last artifact in the requested format", function(t)
		-- lib is obfuscated, then compiled away from luau
		const config = make_config({
			client = crate({ "lib" }),
			lib = crate({}),
		}, {
			add_when("compile", is("lib")),
			add_when("obfuscate", is("lib")),
			add_when("bundle", is("client")),
		}, { "client" })
		config.build_steps.compile = step("luau", "ir")
		config.build_steps.bundle = step("luau", "bundle")
		config.build_steps.bundle.relevant_dependencies = { luau = "direct" }

		const graph = evaluate.config(config)
		const inputs = invocation_of(finals_of(graph, "client", "client")[1]).inputs.luau

		t.eq(invocation_of(graph.artifacts[inputs[1]]).build_step, "obfuscate")
	end)

	suite:case("builds the implementer and everything it needs for the step", function(t)
		const graph = evaluate.config(make_config({
			client = crate({}),
			tool = crate({ "tool_lib" }),
			tool_lib = crate({}),
		}, { add_when("obfuscate", is("client")) }, { "client" }))
		const invocation = invocation_of(finals_of(graph, "client", "client")[1])

		t.eq(graph.artifacts[invocation.tool].crate, "tool")
		const dependency_crates: { string } = {}
		for hash in invocation.tool_dependencies do
			table.insert(dependency_crates, graph.artifacts[hash].crate)
		end

		t.eq(#dependency_crates, 1)
		t.eq(dependency_crates[1], "tool_lib")
	end)
end)

test.suite("evaluate.config rejects", function(suite)
	suite:case("rejects a step that applies to its own implementer", function(t)
		const always: tys.Term = { kind = "all", terms = {} }
		t.throws(evaluate.config, make_config({ client = crate({}) }, { add_when("obfuscate", always) }, { "client" }))
	end)

	suite:case("rejects a dependency cycle", function(t)
		t.throws(evaluate.config, make_config({ a = crate({ "b" }), b = crate({ "a" }) }, {}, { "a" }))
	end)

	suite:case("rejects a dependency on an unknown crate", function(t)
		t.throws(evaluate.config, make_config({ client = crate({ "missing" }) }, {}, { "client" }))
	end)

	suite:case("rejects a rule adding an unknown build step", function(t)
		t.throws(
			evaluate.config,
			make_config({ client = crate({}) }, { add_when("missing", is("client")) }, { "client" })
		)
	end)

	suite:case("rejects a step reading a format the crate never reaches", function(t)
		const config = make_config({ client = crate({}) }, { add_when("bundle", is("client")) }, { "client" })
		config.build_steps.bundle = step("ir", "bundle")

		t.throws(evaluate.config, config)
	end)

	suite:case("rejects two steps that both change a crate's format from the same one", function(t)
		const config = make_config({ client = crate({}) }, {
			add_when("compile", is("client")),
			add_when("bundle", is("client")),
		}, { "client" })
		config.build_steps.compile = step("luau", "ir")
		config.build_steps.bundle = step("luau", "bundle")

		t.throws(evaluate.config, config)
	end)

	suite:case("rejects a step reading a format its inputs never reach", function(t)
		const config = make_config({ client = crate({ "lib" }), lib = crate({}) }, {
			add_when("bundle", is("client")),
		}, { "client" })
		config.build_steps.bundle = step("luau", "bundle")
		config.build_steps.bundle.relevant_dependencies = { ir = "transitive" }

		t.throws(evaluate.config, config)
	end)
end)
