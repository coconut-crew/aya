local fs = require("@std/fs")
local integrations = require("@src/build/integrations")
local luau = require("@lute/luau")
local path = require("@std/path")
local process = require("@std/process")
local syntax = require("@std/syntax")
local system = require("@std/system")
local test = require("@std/test")
local visitor = require("@std/syntax/visitor")

const ROOT = path.join(system.tmpdir(), `aya_transformer_test_{process.pid()}`)
const TRANSFORMERS = path.join("tests", "llm", "transformers")

-- returns every piece of type syntax left in the source as "kind.tag", comma separated
const function list_type_syntax(source: string): string
	const found: { string } = {}

	visitor.visitBlock(
		syntax.parse(source).root,
		visitor.create(function(node: any)
			const is_type = node.kind == "type" or node.kind == "typepack"
			if is_type or node.tag == "typealias" or node.tag == "typefunction" or node.tag == "instantiate" then
				table.insert(found, `{node.kind}.{node.tag}`)
			end
			return true
		end)
	)

	return table.concat(found, ", ")
end

test.suite("transformers", function(suite)
	fs.createDirectory(ROOT)

	suite:afterAll(function()
		if fs.exists(ROOT) then
			fs.removeDirectory(ROOT, { recursive = true })
		end
	end)

	suite:case("a transformer can remove comments from a source file", function(t)
		const dir = path.join(ROOT, "case_1")
		fs.createDirectory(dir)
		const dest_path = path.join(dir, "output.luau")
		const src_path = path.join(dir, "input.luau")
		fs.writeStringToFile(
			src_path,
			"-- header\nlocal value = 1 --[[ inline ]] + 2 -- trailing\nreturn value\n-- footer\n"
		)

		integrations.apply_transformers(
			src_path,
			dest_path,
			{ path.join(TRANSFORMERS, "remove_comments.luau") }
		)

		-- only the comments should go; exact leftover whitespace isn't part of the contract
		const output = fs.readFileToString(dest_path)
		t.strNotContains(output, "--")
		t.strContains(output, "local value = 1")
		t.strContains(output, "+ 2")
		t.strContains(output, "return value")
	end)

	suite:case("a transformer can remove all types without changing behavior", function(t)
		const src_path = path.join(ROOT, "typed.luau")
		const dest_path = path.join(ROOT, "typed_out.luau")
		fs.writeStringToFile(
			src_path,
			"type Pair<T> = { first: T, second: T }\n\z
			export type Callback = (number) -> ()\n\z
			export type function identity(ty)\n\treturn ty\nend\n\z
			local function add<T, U...>(left: number, right: number, ...: number): number\n\z
			\treturn left + right\n\z
			end\n\z
			local function first<T>(pair: Pair<T>): T\n\z
			\treturn pair.first\n\z
			end\n\z
			local total: number = add(1, 2)\n\z
			local scaled = (total :: any) * 2\n\z
			local picked = first<<number>>({ first = 1, second = 2 })\n\z
			return total + scaled + picked\n"
		)

		integrations.apply_transformers(src_path, dest_path, { path.join(TRANSFORMERS, "remove_types.luau") })

		const output = fs.readFileToString(dest_path)
		t.eq(list_type_syntax(output), "")

		-- 3 + 6 + 1
		t.eq(luau.load(luau.compile(output), "=typed_out")(), 10)
	end)

	suite:case("comment and type transformers can run on the same file", function(t)
		const src_path = path.join(ROOT, "commented_typed.luau")
		const dest_path = path.join(ROOT, "commented_typed_out.luau")
		-- comments sit on tokens both transformers replace, like the colon before `--[[ left ]]`
		fs.writeStringToFile(
			src_path,
			"-- header\n\z
			type Pair<T> = { first: T, second: T } -- pair type\n\z
			local function add(left: --[[ left ]] number, right: number): number -- adds\n\z
			\treturn left + right -- sum\n\z
			end\n\z
			local total = (add(1, 2) :: --[[ cast ]] number) * 2\n\z
			return total\n\z
			-- footer\n"
		)

		integrations.apply_transformers(src_path, dest_path, {
			path.join(TRANSFORMERS, "remove_comments.luau"),
			path.join(TRANSFORMERS, "remove_types.luau"),
		})

		const output = fs.readFileToString(dest_path)
		t.strNotContains(output, "--")
		t.eq(list_type_syntax(output), "")

		-- (1 + 2) * 2
		t.eq(luau.load(luau.compile(output), "=commented_typed_out")(), 6)
	end)

	suite:case("writes the source unchanged when there are no transformers", function(t)
		-- comments and odd spacing must survive the parse and print round trip
		const source = "-- header\nlocal   value = 1 --[[ inline ]] + 2\n\n\nreturn value\n"
		const input_path = path.join(ROOT, "untouched.luau")
		const output_path = path.join(ROOT, "untouched_out.luau")
		fs.writeStringToFile(input_path, source)

		integrations.apply_transformers(input_path, output_path, {})

		t.eq(fs.readFileToString(output_path), source)
	end)

	suite:case("writes the source unchanged when a transformer makes no edits", function(t)
		const source = 'local function greet()\n\treturn "hi"\nend\n'
		const input_path = path.join(ROOT, "noop.luau")
		const transformer_path = path.join(ROOT, "noop_transformer.luau")
		const output_path = path.join(ROOT, "noop_out.luau")
		fs.writeStringToFile(input_path, source)
		fs.writeStringToFile(transformer_path, "return function(ctx) return {} end\n")

		integrations.apply_transformers(input_path, output_path, { transformer_path })

		t.eq(fs.readFileToString(output_path), source)
	end)

	suite:case("a transformer can require the aya query module", function(t)
		const input_path = path.join(ROOT, "query_input.luau")
		const transformer_path = path.join(ROOT, "query_transformer.luau")
		const output_path = path.join(ROOT, "query_out.luau")
		fs.writeStringToFile(input_path, "return nil\n")
		-- an unresolved require throws, so loading succeeding is the check
		fs.writeStringToFile(
			transformer_path,
			'local query = require("@aya/build/transformer/query")\nreturn function(ctx) return {} end\n'
		)

		integrations.apply_transformers(input_path, output_path, { transformer_path })

		t.that(fs.exists(output_path))
	end)

	suite:case("a transformer can require standard library modules", function(t)
		const input_path = path.join(ROOT, "std_input.luau")
		const transformer_path = path.join(ROOT, "std_transformer.luau")
		const output_path = path.join(ROOT, "std_out.luau")
		fs.writeStringToFile(input_path, "return nil\n")
		fs.writeStringToFile(
			transformer_path,
			'local path = require("@std/path")\nreturn function(ctx) return {} end\n'
		)

		integrations.apply_transformers(input_path, output_path, { transformer_path })

		t.that(fs.exists(output_path))
	end)
end)
