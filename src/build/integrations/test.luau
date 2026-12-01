const fs = require("@std/fs")
const luau = require("@lute/luau")
const path = require("@std/path")
const printer = require("@std/syntax/printer")
const syntax = require("@std/syntax")

type TransformerCtx = {
	src_path: path.Pathlike,
	plaintext: string,
	parsed: syntax.CstParseResult,

	opts: {
		[string]: string?,
	},
}

const function query<T...>(args: () -> T...): { nodes: () -> T... }
	const nodes: { any } = {}

	const queried = {
		nodes = function()
			return table.unpack(nodes)
		end,
	}

	return queried
end

const function remove_comments(ctx: TransformerCtx) end

return remove_comments
