const fs = require("@std/fs")
const luau = require("@lute/luau")
const cst_child_nodes = require("@src/build/integrations/cst_child_nodes")
const log = require("@src/common/log")
const pretty_print = require("@src/common/utils/pretty_print")
const path = require("@std/path")
const printer = require("@std/syntax/printer")
const syntax = require("@std/syntax")
const cst = require("@std/syntax/types/cst")

type TransformerCtx = {
	src_path: path.Pathlike,
	plaintext: string,
	parsed: syntax.CstParseResult,

	opts: {
		[string]: string?,
	},
}

type ReplacementMap = { [any]: any }

const integrations = {}

function integrations.apply_transformers(
	src: path.Pathlike,
	dst: path.Pathlike,
	transformer_paths: { path.Pathlike }
)
	const src_content = fs.readFileToString(src)
	const parse_result = syntax.parse(src_content)

	const node_tag_nodes_kind_map: { [string]: { [string]: { cst.CstNode } } } = {}
	const function walk(node: cst.CstNode)
		if not node_tag_nodes_kind_map[node.kind] then
			node_tag_nodes_kind_map[node.kind] = {}
		end
		const tag_nodes_map = node_tag_nodes_kind_map[node.kind]
		const tag_or_kind: string = (node :: any).tag or node.kind
		if not tag_nodes_map[tag_or_kind] then
			tag_nodes_map[tag_or_kind] = {}
		end
		const nodes = tag_nodes_map[tag_or_kind]

		table.insert(nodes, node)

		const children = cst_child_nodes[node.kind][tag_or_kind](node)
		for _, child in children do
			walk(child)
		end
	end
	walk(parse_result.root)
	walk(parse_result.eof)

	const function query(...: string)
		const nodes_requested, nodes_got = { ... }, {}
		assert(select("#", ...) ~= 0, "expected atleast one node type to query for")

		for _, node_pattern in nodes_requested do
			const parts = string.split(node_pattern, ".")
			-- TODO this {kind}.{tag} syntax cant
			-- be typechecked without a funky type function
			const kind, tag_or_kind = parts[1], parts[2] or parts[1]

			const tag_nodes_map = node_tag_nodes_kind_map[kind]
			if tag_nodes_map == nil then
				continue
			end
			const nodes = tag_nodes_map[tag_or_kind]
			if nodes == nil then
				continue
			end
			table.move(nodes, 1, #nodes, #nodes_got + 1, nodes_got)
		end

		return nodes_got
	end

	const transformers: { { path: string, fn: () -> ReplacementMap } } = {}
	for _, transformer_path in transformer_paths do
		const bytecode = luau.compile(fs.readFileToString(transformer_path), {
			optimizationlevel = 2,
		})
		const loaded = luau.load(bytecode, `={path.format(transformer_path)}`, {
			_VERSION = _VERSION,
			assert = assert,
			error = error,
			gcinfo = gcinfo,
			getmetatable = getmetatable,
			ipairs = ipairs,
			newproxy = newproxy,
			next = next,
			pairs = pairs,
			pcall = pcall,
			print = print,
			rawequal = rawequal,
			rawget = rawget,
			rawlen = rawlen,
			rawset = rawset,
			select = select,
			setmetatable = setmetatable,
			tonumber = tonumber,
			tostring = tostring,
			type = type,
			typeof = typeof,
			unpack = unpack,
			xpcall = xpcall,

			bit32 = bit32,
			buffer = buffer,
			coroutine = coroutine,
			debug = debug,
			math = math,
			os = os,
			string = string,
			table = table,
			utf8 = utf8,
			vector = vector,

			require = function(path: string)
				if path == "@aya/build/transformer/query" then
					return query
				end

				return (require :: any)(path)
			end,
		})

		const fn = loaded()
		assert(
			fn ~= nil and typeof(fn) == "function",
			`transformer at path "{transformer_path}" at was expected to return a function`
		)

		table.insert(transformers, { path = path.format(transformer_path), fn = fn })
	end

	const all_replacements = {}
	for _, transformer in transformers do
		const success, result = pcall(transformer.fn)

		if not success then
			log.err(`Failed to run transformer at "{transformer.path}"\n{result}`)
			continue
		end

		for k, v in result do
			-- this does not work and breaks when more than one transformer or query runs
			-- obviously
			--
			-- TODO optimization idea: maybe provide functions for modifying, adding, and
			-- removing nodes in the cst so changes can be tracked
			--
			-- that way re-parsing and child-node walking only has to
			-- happen when new nodes are created, and not after every transformer is run
			-- because parsing is slow
			--
			-- modifications to nodes can work just fine in the cst as long as the table
			-- is unfrozen
			--
			-- and removal of nodes should work too, same as modifications
			all_replacements[k] = v
		end
	end

	-- Write
	fs.writeStringToFile(dst, printer.printFile(parse_result, all_replacements))

	return parse_result, all_replacements
end

return table.freeze(integrations)
