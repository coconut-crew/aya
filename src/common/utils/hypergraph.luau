--[[
	AI-generated implementation that has not had a human touch.
	
	I've used this a fair bit and I don't really think it'll be an issue at all,
	but don't assume this implementation is impervious, and dont be surprised
	if it isn't super intuitive
]]

--[[
	Directed hypergraph built on the directed graph. each hyperedge connects a
	set of tails to a set of heads, and is stored as an extra node of the inner
	graph with tail -> hyperedge and hyperedge -> head edges
]]

const graph = require("@src/common/utils/graph")

export type Node<T = any> = graph.Node<T>
export type Edge<T = any> = graph.Edge<T>

-- at runtime every id is an inner graph node, whether it's a node or a hyperedge
type Id = graph.Node<unknown>

type State = {
	-- node payloads are node or hyperedge data; inner edges carry nothing
	inner: graph.Identity<unknown, nil>,

	-- [inner node]: whether it's a hyperedge
	hyperedges: { [Id]: true },
}

export type Identity<NodeT = any, EdgeT = any> = setmetatable<
	State,
	{
		__index: {
			get: ((self: Identity<NodeT, EdgeT>, id: Node<NodeT>) -> NodeT)
				& ((self: Identity<NodeT, EdgeT>, id: Edge<EdgeT>) -> EdgeT),
			set: ((self: Identity<NodeT, EdgeT>, id: Node<NodeT>, data: NodeT) -> ())
				& ((self: Identity<NodeT, EdgeT>, id: Edge<EdgeT>, data: EdgeT) -> ()),

			node: (self: Identity<NodeT, EdgeT>, data: NodeT) -> Node<NodeT>,

			delete_node: (self: Identity<NodeT, EdgeT>, id: Node<NodeT>) -> (),

			edge: (
				self: Identity<NodeT, EdgeT>,
				tails: { Node<NodeT> },
				heads: { Node<NodeT> },
				data: EdgeT
			) -> Edge<EdgeT>,

			delete_edge: (self: Identity<NodeT, EdgeT>, id: Edge<EdgeT>) -> (),

			-- hyperedges the node is a tail of
			edges: (self: Identity<NodeT, EdgeT>, from: Node<NodeT>) -> () -> (Edge<EdgeT>, EdgeT),

			-- hyperedges the node is a head of
			incoming: (self: Identity<NodeT, EdgeT>, to: Node<NodeT>) -> () -> (Edge<EdgeT>, EdgeT),

			tails: (self: Identity<NodeT, EdgeT>, id: Edge<EdgeT>) -> () -> (Node<NodeT>, NodeT),
			heads: (self: Identity<NodeT, EdgeT>, id: Edge<EdgeT>) -> () -> (Node<NodeT>, NodeT),
		},
	}
>

const function is_empty(iter: () -> ...any): boolean
	return iter() == nil
end

-- checked up front so a bad member can't leave a half-built hyperedge behind
const function validate_members(self: State, tails: { Id }, heads: { Id })
	assert(#tails > 0 and #heads > 0, "hyperedge needs at least one tail and one head")

	for _, members in { tails, heads } do
		const seen: { [Id]: true } = {}
		for _, member in members do
			assert(not self.hyperedges[member], "hyperedge member is a hyperedge")
			assert(not seen[member], "hyperedge member is listed twice")
			seen[member] = true
		end
	end
end

const hypergraph = {}
hypergraph.__index = hypergraph

const function constructor<NodeT, EdgeT>(): Identity<NodeT, EdgeT>
	const self: State = {
		inner = graph.new<<unknown, nil>>(),
		hyperedges = {},
	}

	return setmetatable(self, hypergraph :: any)
end

function hypergraph.get(self: State, id: Id): unknown
	return self.inner:get(id)
end

function hypergraph.set(self: State, id: Id, data: unknown)
	self.inner:set(id, data)
end

function hypergraph.node(self: State, data: unknown): Id
	return self.inner:node(data)
end

function hypergraph.edge(self: State, tails: { Id }, heads: { Id }, data: unknown): Id
	validate_members(self, tails, heads)

	const inner = self.inner
	const id = inner:node(data)
	self.hyperedges[id] = true

	for _, tail in tails do
		inner:edge(tail, id, nil)
	end

	for _, head in heads do
		inner:edge(id, head, nil)
	end

	return id
end

function hypergraph.delete_edge(self: State, id: Id)
	assert(self.hyperedges[id], "id is not a hyperedge")

	self.inner:delete_node(id)
	self.hyperedges[id] = nil
end

-- a hyperedge left with no tails or no heads connects nothing, so it's deleted too
function hypergraph.delete_node(self: State, id: Id)
	assert(not self.hyperedges[id], "id is a hyperedge, use delete_edge")

	const inner = self.inner

	const touched: { [Id]: true } = {}
	for hyperedge in inner:edges(id) do
		touched[hyperedge] = true
	end

	for hyperedge in inner:incoming(id) do
		touched[hyperedge] = true
	end

	inner:delete_node(id)

	for hyperedge in touched do
		if is_empty(inner:incoming(hyperedge)) or is_empty(inner:edges(hyperedge)) then
			hypergraph.delete_edge(self, hyperedge)
		end
	end
end

-- the inner iterators already yield (id, data) first; the inner edge values after are ignored
function hypergraph.edges(self: State, from: Id)
	return self.inner:edges(from)
end

function hypergraph.incoming(self: State, to: Id)
	return self.inner:incoming(to)
end

function hypergraph.tails(self: State, id: Id)
	return self.inner:incoming(id)
end

function hypergraph.heads(self: State, id: Id)
	return self.inner:edges(id)
end

table.freeze(hypergraph)
return { new = constructor }
