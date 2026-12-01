const cst_child_nodes = require("@src/build/integrations/cst_child_nodes")
const fs = require("@std/fs")
const path = require("@std/path")
const syntax = require("@std/syntax")
const test = require("@std/test")
const visitor = require("@std/syntax/visitor")

const SAMPLES = path.join("tests", "llm", "samples")

-- table entries are containers the lookups step through rather than nodes they return
const function is_lookup_node(node: any): boolean
	if node.isTableItem then
		return false
	end

	return node.kind ~= "property" and node.kind ~= "stringproperty" and node.kind ~= "indexer"
end

-- { [node]: true }
const function nodes_from_std_visitor(root: syntax.CstStatBlock): { [any]: true }
	const found = {}

	visitor.visitBlock(
		root,
		visitor.create(function(node)
			if is_lookup_node(node) then
				found[node] = true
			end
			return true
		end)
	)

	return found
end

-- found: { [node]: true }, missing: { [kind.tag]: true }
const function nodes_from_lookups(root: syntax.CstStatBlock): ({ [any]: true }, { [string]: true })
	const found = {}
	const missing = {}

	const function walk(node: any)
		found[node] = true

		-- nodes without a tag (locals) are keyed by their kind
		const tag = node.tag or node.kind
		const lookup = cst_child_nodes[node.kind]
		const children = lookup and lookup[tag]
		if not children then
			missing[`{node.kind}.{tag}`] = true
			return
		end

		for _, child in children(node) do
			walk(child)
		end
	end

	walk(root)
	return found, missing
end

test.suite("cst_child_nodes", function(suite)
	for _, entry in fs.listDirectory(SAMPLES) do
		const sample_path = path.join(SAMPLES, entry.name)

		suite:case(`reaches every node the std visitor reaches in {entry.name}`, function(t)
			const root = syntax.parse(fs.readFileToString(sample_path)).root

			const expected = nodes_from_std_visitor(root)
			const actual, missing = nodes_from_lookups(root)

			const missing_names: { string } = {}
			for name in missing do
				table.insert(missing_names, name)
			end
			table.sort(missing_names)
			t.eq(table.concat(missing_names, ", "), "")

			for node in expected do
				t.that(actual[node], `missing {node.kind} {node.tag} at line {node.location.beginLine}`)
			end
			for node in actual do
				t.that(expected[node], `unexpected {node.kind} {node.tag}`)
			end
		end)
	end
end)
