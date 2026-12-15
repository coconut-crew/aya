const graph = require("@src/common/utils/graph")
const test = require("@std/test")

type Graph = graph.Identity<string, string>
type Node = graph.Node<string>

-- { [target node]: { target data, edge data, edge id } }
const function collect_edges(target: Graph, from: Node): { [Node]: { any } }
	const seen: { [Node]: { any } } = {}
	for tgt, tgt_data, edge_data, edge_id in target:edges(from) do
		seen[tgt] = { tgt_data, edge_data, edge_id }
	end

	return seen
end

test.suite("graph:node", function(suite)
	suite:case("gives each node its own id and stores its data", function(t)
		const target: Graph = graph.new<<string, string>>()

		const a = target:node("a")
		const b = target:node("b")

		t.neq(a, b)
		t.eq(target:get(a), "a")
		t.eq(target:get(b), "b")
	end)
end)

test.suite("graph:set", function(suite)
	suite:case("replaces the data of a node or an edge", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")
		const ab = target:edge(a, b, "a->b")

		target:set(a, "node changed")
		target:set(ab, "edge changed")

		t.eq(target:get(a), "node changed")
		t.eq(target:get(ab), "edge changed")
	end)
end)

test.suite("graph:edge", function(suite)
	suite:case("stores the edge data under the returned id", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")

		const ab = target:edge(a, b, "a->b")

		t.eq(target:get(ab), "a->b")
	end)

	-- node and edge data share one map, so an edge id that equals a node id
	-- would overwrite that node's data
	suite:case("keeps node data intact when edges are added", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")

		target:edge(a, b, "a->b")
		target:edge(b, a, "b->a")
		target:edge(a, a, "a->a")

		t.eq(target:get(a), "a")
		t.eq(target:get(b), "b")
	end)

	suite:case("treats edges as directed", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")

		const ab = target:edge(a, b, "a->b")
		const ba = target:edge(b, a, "b->a")

		t.neq(ab, ba)
		t.eq(target:get(ab), "a->b")
		t.eq(target:get(ba), "b->a")
	end)

	suite:case("rejects an edge that already exists", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")
		const ab = target:edge(a, b, "a->b")

		t.throws(target.edge, target, a, b, "again")
		t.eq(target:get(ab), "a->b")
	end)
end)

test.suite("graph:delete_node", function(suite)
	suite:case("removes the node with its incoming and outgoing edges", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")
		const c = target:node("c")
		const ab = target:edge(a, b, "a->b")
		const bc = target:edge(b, c, "b->c")
		const ac = target:edge(a, c, "a->c")

		target:delete_node(b)

		t.eq(target:get(b), nil)
		t.eq(target:get(ab), nil)
		t.eq(target:get(bc), nil)
		t.eq(target:get(ac), "a->c")
		t.eq(collect_edges(target, a), { [c] = { "c", "a->c", ac } })
	end)

	suite:case("removes a self loop", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const aa = target:edge(a, a, "a->a")

		target:delete_node(a)

		t.eq(target:get(aa), nil)
	end)

	suite:case("leaves a target node safe to delete after its source is deleted", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")
		const ab = target:edge(a, b, "a->b")

		target:delete_node(a)
		target:delete_node(b)

		t.eq(target:get(ab), nil)
		t.eq(target:get(b), nil)
	end)
	-- deleting b moves d into b's slot in a's record, so deleting d next
	-- only works if that move was tracked
	suite:case("keeps remaining edges intact when neighbours are deleted out of order", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")
		const c = target:node("c")
		const d = target:node("d")
		target:edge(a, b, "a->b")
		const ac = target:edge(a, c, "a->c")
		target:edge(a, d, "a->d")

		target:delete_node(b)
		target:delete_node(d)

		t.eq(collect_edges(target, a), { [c] = { "c", "a->c", ac } })

		target:delete_node(a)

		t.eq(target:get(ac), nil)
	end)
end)

test.suite("graph:delete_edge", function(suite)
	suite:case("removes the edge but keeps its reverse and both nodes", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")
		const ab = target:edge(a, b, "a->b")
		const ba = target:edge(b, a, "b->a")

		target:delete_edge(ab)

		t.eq(target:get(ab), nil)
		t.eq(target:get(ba), "b->a")
		t.eq(target:get(a), "a")
		t.eq(target:get(b), "b")
		t.eq(collect_edges(target, a), {})
	end)

	suite:case("allows the same edge to be added again", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")
		target:delete_edge(target:edge(a, b, "a->b"))

		const ab = target:edge(a, b, "again")

		t.eq(target:get(ab), "again")
	end)

	-- delete_node walks both nodes' records, so a leftover entry on either
	-- side of the deleted edge would make it fail
	suite:case("leaves both nodes safe to delete afterwards", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")
		const c = target:node("c")
		const ab = target:edge(a, b, "a->b")
		const ac = target:edge(a, c, "a->c")

		target:delete_edge(ab)
		target:delete_node(b)

		t.eq(target:get(ac), "a->c")

		target:delete_node(a)

		t.eq(target:get(ac), nil)
	end)
end)

test.suite("graph:edges", function(suite)
	suite:case("yields each outgoing edge with its target and data", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")
		const c = target:node("c")
		const ab = target:edge(a, b, "a->b")
		const ac = target:edge(a, c, "a->c")
		target:edge(c, a, "c->a")

		t.eq(collect_edges(target, a), {
			[b] = { "b", "a->b", ab },
			[c] = { "c", "a->c", ac },
		})
	end)

	suite:case("yields nothing for a node without outgoing edges", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")
		target:edge(b, a, "b->a")

		t.eq(collect_edges(target, a), {})
	end)

	suite:case("visits every edge when the loop deletes each target", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		target:edge(a, target:node("b"), "a->b")
		target:edge(a, target:node("c"), "a->c")
		target:edge(a, target:node("d"), "a->d")

		local visited = 0
		for tgt in target:edges(a) do
			target:delete_node(tgt)
			visited += 1
		end

		t.eq(visited, 3)
		t.eq(collect_edges(target, a), {})
	end)

	suite:case(
		"yields every edge that existed at the start even if the loop deletes other targets",
		function(t)
			const target: Graph = graph.new<<string, string>>()
			const a = target:node("a")
			const b = target:node("b")
			const c = target:node("c")
			const d = target:node("d")
			target:edge(a, b, "a->b")
			target:edge(a, c, "a->c")
			target:edge(a, d, "a->d")

			const yielded: { Node } = {}
			for tgt in target:edges(a) do
				table.insert(yielded, tgt)
				if #yielded == 1 then
					for _, doomed in { b, c, d } do
						target:delete_node(doomed)
					end
				end
			end

			table.sort(yielded)
			t.eq(yielded, { b, c, d })
		end
	)
end)

test.suite("graph:incoming", function(suite)
	-- { [source node]: { source data, edge data, edge id } }
	const function collect_incoming(target: Graph, to: Node): { [Node]: { any } }
		const seen: { [Node]: { any } } = {}
		for src, src_data, edge_data, edge_id in target:incoming(to) do
			seen[src] = { src_data, edge_data, edge_id }
		end

		return seen
	end

	suite:case("yields each incoming edge with its source and data", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")
		const c = target:node("c")
		const ba = target:edge(b, a, "b->a")
		const ca = target:edge(c, a, "c->a")
		target:edge(a, b, "a->b")

		t.eq(collect_incoming(target, a), {
			[b] = { "b", "b->a", ba },
			[c] = { "c", "c->a", ca },
		})
	end)

	suite:case("yields nothing for a node without incoming edges", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")
		target:edge(a, b, "a->b")

		t.eq(collect_incoming(target, a), {})
	end)

	suite:case("stops yielding a source once its node is deleted", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")
		const c = target:node("c")
		target:edge(b, a, "b->a")
		const ca = target:edge(c, a, "c->a")

		target:delete_node(b)

		t.eq(collect_incoming(target, a), { [c] = { "c", "c->a", ca } })
	end)
end)

test.suite("graph:postorder", function(suite)
	-- { [node]: position in order }
	const function positions(order: { Node }): { [Node]: number }
		const result: { [Node]: number } = {}
		for position, node in order do
			result[node] = position
		end

		return result
	end

	suite:case("lists a node shared by two paths once, before every node that reaches it", function(t)
		const target: Graph = graph.new<<string, string>>()
		const top = target:node("top")
		const left = target:node("left")
		const right = target:node("right")
		const bottom = target:node("bottom")
		target:edge(top, left, "top->left")
		target:edge(top, right, "top->right")
		target:edge(left, bottom, "left->bottom")
		target:edge(right, bottom, "right->bottom")

		const order = target:postorder({ top })
		const position = positions(order)

		t.eq(#order, 4)
		t.that(position[bottom] < position[left])
		t.that(position[bottom] < position[right])
		t.that(position[left] < position[top])
		t.that(position[right] < position[top])
	end)

	suite:case("leaves out nodes the roots don't reach", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")
		const above = target:node("above")
		target:node("unconnected")
		target:edge(a, b, "a->b")
		target:edge(above, a, "above->a")

		t.eq(target:postorder({ a }), { b, a })
	end)

	suite:case("lists nodes reached from several roots once", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")
		const shared = target:node("shared")
		target:edge(a, shared, "a->shared")
		target:edge(b, shared, "b->shared")

		const order = target:postorder({ a, b })

		t.eq(#order, 3)
		t.eq(order[1], shared)
	end)

	suite:case("lists every node of a cycle once", function(t)
		const target: Graph = graph.new<<string, string>>()
		const a = target:node("a")
		const b = target:node("b")
		const c = target:node("c")
		target:edge(a, b, "a->b")
		target:edge(b, c, "b->c")
		target:edge(c, a, "c->a")

		const order = target:postorder({ a })

		table.sort(order)
		t.eq(order, { a, b, c })
	end)

	suite:case("lists nothing for no roots", function(t)
		const target: Graph = graph.new<<string, string>>()
		target:node("a")

		t.eq(target:postorder({}), {})
	end)
end)
