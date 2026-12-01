const types = require("@std/syntax/types")

const function no_children(_: types.CstNode): { types.CstNode }
	return {}
end

-- appends each item of a punctuated list followed by the separator after it
const function insert_punctuated(out: { types.CstNode? }, list: any)
	for index = 1, #list do
		table.insert(out, list[index])
		table.insert(out, list.separators[index])
	end
end

-- generic parameters aren't nodes, so their tokens are collected by whichever node declares them
const function insert_generics(
	out: { types.CstNode? },
	open: types.CstToken?,
	generics: any,
	generic_packs: any,
	close: types.CstToken?
)
	table.insert(out, open)

	if generics then
		for index = 1, #generics do
			const generic = generics[index]
			table.insert(out, generic.name)
			table.insert(out, generic.equals)
			table.insert(out, generic.default)
			table.insert(out, generics.separators[index])
		end
	end

	if generic_packs then
		for index = 1, #generic_packs do
			const pack = generic_packs[index]
			table.insert(out, pack.name)
			table.insert(out, pack.ellipsis)
			table.insert(out, pack.equals)
			table.insert(out, pack.default)
			table.insert(out, generic_packs.separators[index])
		end
	end

	table.insert(out, close)
end

-- { kind: tag: (CstNode) -> { CstNode } }
const lookups: { [string]: { [string]: (types.CstNode) -> { types.CstNode } } } = {}

lookups.stat = {
	block = function(node: types.CstStatBlock)
		return node.statements
	end,
	["do"] = function(node: types.CstStatDo)
		return { node.doKeyword, node.body, node.endKeyword }
	end,
	conditional = function(node: types.CstStatIf)
		const out: { types.CstNode? } = { node.ifKeyword, node.condition, node.thenKeyword, node.thenBlock }
		for _, clause in node.elseifs do
			table.insert(out, clause.elseIfKeyword)
			table.insert(out, clause.condition)
			table.insert(out, clause.thenKeyword)
			table.insert(out, clause.thenBlock)
		end
		table.insert(out, node.elseKeyword)
		table.insert(out, node.elseBlock)
		table.insert(out, node.endKeyword)
		return out
	end,
	["while"] = function(node: types.CstStatWhile)
		return { node.whileKeyword, node.condition, node.doKeyword, node.body, node.endKeyword }
	end,
	["repeat"] = function(node: types.CstStatRepeat)
		return { node.repeatKeyword, node.body, node.untilKeyword, node.condition }
	end,
	["return"] = function(node: types.CstStatReturn)
		const out: { types.CstNode? } = { node.returnKeyword }
		insert_punctuated(out, node.expressions)
		return out
	end,
	expression = function(node: types.CstStatExpr)
		return { node.expression }
	end,
	["local"] = function(node: types.CstStatLocal)
		const out: { types.CstNode? } = { node.localKeyword }
		insert_punctuated(out, node.variables)
		table.insert(out, node.equals)
		insert_punctuated(out, node.values)
		return out
	end,
	const = function(node: types.CstStatConst)
		const out: { types.CstNode? } = { node.constKeyword }
		insert_punctuated(out, node.variables)
		table.insert(out, node.equals)
		insert_punctuated(out, node.values)
		return out
	end,
	["for"] = function(node: types.CstStatFor)
		const out: { types.CstNode? } = { node.forKeyword, node.variable, node.equals, node.from, node.toComma, node.to }
		table.insert(out, node.stepComma)
		table.insert(out, node.step)
		table.insert(out, node.doKeyword)
		table.insert(out, node.body)
		table.insert(out, node.endKeyword)
		return out
	end,
	forin = function(node: types.CstStatForIn)
		const out: { types.CstNode? } = { node.forKeyword }
		insert_punctuated(out, node.variables)
		table.insert(out, node.inKeyword)
		insert_punctuated(out, node.values)
		table.insert(out, node.doKeyword)
		table.insert(out, node.body)
		table.insert(out, node.endKeyword)
		return out
	end,
	assign = function(node: types.CstStatAssign)
		const out: { types.CstNode? } = {}
		insert_punctuated(out, node.variables)
		table.insert(out, node.equals)
		insert_punctuated(out, node.values)
		return out
	end,
	compoundassign = function(node: types.CstStatCompoundAssign)
		return { node.variable, node.operator, node.value }
	end,
	["function"] = function(node: types.CstStatFunction)
		return { node.name, node.func }
	end,
	localfunction = function(node: types.CstStatLocalFunction)
		return { node.localKeyword, node.name, node.func }
	end,
	typealias = function(node: types.CstStatTypeAlias)
		const out: { types.CstNode? } = {}
		table.insert(out, node.export)
		table.insert(out, node.typeToken)
		table.insert(out, node.name)
		insert_generics(out, node.openGenerics, node.generics, node.genericPacks, node.closeGenerics)
		table.insert(out, node.equals)
		table.insert(out, node.type)
		return out
	end,
	typefunction = function(node: types.CstStatTypeFunction)
		const out: { types.CstNode? } = {}
		table.insert(out, node.export)
		table.insert(out, node.type)
		table.insert(out, node.name)
		table.insert(out, node.body)
		return out
	end,
	["break"] = function(node: types.CstStatBreak)
		return { node.token }
	end,
	continue = function(node: types.CstStatContinue)
		return { node.token }
	end,
}

lookups.expr = {
	group = function(node: types.CstExprGroup)
		return { node.openParens, node.expression, node.closeParens }
	end,
	call = function(node: types.CstExprCall)
		const out: { types.CstNode? } = { node.func }
		table.insert(out, node.openParens)
		insert_punctuated(out, node.arguments)
		table.insert(out, node.closeParens)
		return out
	end,
	instantiate = function(node: types.CstExprInstantiate)
		const out: { types.CstNode? } = { node.expr, node.leftArrow1, node.leftArrow2 }
		insert_punctuated(out, node.typeArguments)
		table.insert(out, node.rightArrow1)
		table.insert(out, node.rightArrow2)
		return out
	end,
	indexname = function(node: types.CstExprIndexName)
		return { node.expression, node.accessor, node.index }
	end,
	index = function(node: types.CstExprIndexExpr)
		return { node.expression, node.openBrackets, node.index, node.closeBrackets }
	end,
	["function"] = function(node: types.CstExprFunction)
		const out: { types.CstNode? } = {}
		for _, attribute in node.attributes do
			table.insert(out, attribute)
		end
		table.insert(out, node.functionKeyword)
		insert_generics(out, node.openGenerics, node.generics, node.genericPacks, node.closeGenerics)
		table.insert(out, node.openParens)
		insert_punctuated(out, node.parameters)
		table.insert(out, node.vararg)
		table.insert(out, node.varargColon)
		table.insert(out, node.varargAnnotation)
		table.insert(out, node.closeParens)
		table.insert(out, node.returnSpecifier)
		table.insert(out, node.returnAnnotation)
		table.insert(out, node.body)
		table.insert(out, node.endKeyword)
		return out
	end,
	table = function(node: types.CstExprTable)
		const out: { types.CstNode? } = { node.openBrace }
		for _, item in node.entries do
			if item.kind == "record" then
				table.insert(out, item.key)
				table.insert(out, item.equals)
			elseif item.kind == "general" then
				table.insert(out, item.indexerOpen)
				table.insert(out, item.key)
				table.insert(out, item.indexerClose)
				table.insert(out, item.equals)
			end
			table.insert(out, item.value)
			table.insert(out, item.separator)
		end
		table.insert(out, node.closeBrace)
		return out
	end,
	unary = function(node: types.CstExprUnary)
		return { node.operator, node.operand }
	end,
	binary = function(node: types.CstExprBinary)
		return { node.lhsOperand, node.operator, node.rhsOperand }
	end,
	interpolatedstring = function(node: types.CstExprInterpString)
		-- string segments surround each expression, so there is always one more segment
		const out: { types.CstNode? } = {}
		for index, segment in node.strings do
			table.insert(out, segment)
			table.insert(out, node.expressions[index])
		end
		return out
	end,
	cast = function(node: types.CstExprTypeAssertion)
		return { node.operand, node.operator, node.annotation }
	end,
	conditional = function(node: types.CstExprIfElse)
		const out: { types.CstNode? } = { node.ifKeyword, node.condition, node.thenKeyword, node.thenExpr }
		for _, clause in node.elseifs do
			table.insert(out, clause.elseIfKeyword)
			table.insert(out, clause.condition)
			table.insert(out, clause.thenKeyword)
			table.insert(out, clause.thenExpr)
		end
		table.insert(out, node.elseKeyword)
		table.insert(out, node.elseExpr)
		return out
	end,
	["nil"] = function(node: types.CstExprConstantNil)
		return { node.token }
	end,
	boolean = function(node: types.CstExprConstantBool)
		return { node.token }
	end,
	number = function(node: types.CstExprConstantNumber)
		return { node.token }
	end,
	integer = function(node: types.CstExprConstantInteger)
		return { node.token }
	end,
	string = function(node: types.CstExprConstantString)
		return { node.value }
	end,
	["local"] = function(node: types.CstExprLocal)
		return { node.token }
	end,
	global = function(node: types.CstExprGlobal)
		return { node.name }
	end,
	vararg = function(node: types.CstExprVarargs)
		return { node.token }
	end,
}

lookups.type = {
	reference = function(node: types.CstTypeReference)
		const out: { types.CstNode? } = {}
		table.insert(out, node.prefix)
		table.insert(out, node.prefixPoint)
		table.insert(out, node.name)
		table.insert(out, node.openParameters)
		if node.parameters then
			insert_punctuated(out, node.parameters)
		end
		table.insert(out, node.closeParameters)
		return out
	end,
	typeof = function(node: types.CstTypeTypeof)
		return { node.typeof, node.openParens, node.expression, node.closeParens }
	end,
	group = function(node: types.CstTypeGroup)
		return { node.openParens, node.type, node.closeParens }
	end,
	union = function(node: types.CstTypeUnion)
		const out: { types.CstNode? } = {}
		table.insert(out, node.leading)
		insert_punctuated(out, node.types)
		return out
	end,
	intersection = function(node: types.CstTypeIntersection)
		const out: { types.CstNode? } = {}
		table.insert(out, node.leading)
		insert_punctuated(out, node.types)
		return out
	end,
	array = function(node: types.CstTypeArray)
		const out: { types.CstNode? } = { node.openBrace }
		table.insert(out, node.access)
		table.insert(out, node.type)
		table.insert(out, node.closeBrace)
		return out
	end,
	table = function(node: types.CstTypeTable)
		const out: { types.CstNode? } = { node.openBrace }
		for _, item in node.entries do
			const entry = item :: any
			table.insert(out, entry.access)
			table.insert(out, entry.indexerOpen)
			table.insert(out, entry.key)
			table.insert(out, entry.indexerClose)
			table.insert(out, entry.colon)
			table.insert(out, entry.value)
			table.insert(out, entry.separator)
		end
		table.insert(out, node.closeBrace)
		return out
	end,
	["function"] = function(node: types.CstTypeFunction)
		const out: { types.CstNode? } = {}
		insert_generics(out, node.openGenerics, node.generics, node.genericPacks, node.closeGenerics)
		table.insert(out, node.openParens)
		for index = 1, #node.parameters do
			const parameter = node.parameters[index]
			table.insert(out, parameter.name)
			table.insert(out, parameter.colon)
			table.insert(out, parameter.type)
			table.insert(out, node.parameters.separators[index])
		end
		table.insert(out, node.vararg)
		table.insert(out, node.closeParens)
		table.insert(out, node.returnArrow)
		table.insert(out, node.returnTypes)
		return out
	end,
	optional = function(node: types.CstTypeOptional)
		return { node.token }
	end,
	boolean = function(node: types.CstTypeSingletonBool)
		return { node.token }
	end,
	string = function(node: types.CstTypeSingletonString)
		return { node.value }
	end,
}

lookups.typepack = {
	explicit = function(node: types.CstTypePackExplicit)
		const out: { types.CstNode? } = {}
		table.insert(out, node.openParens)
		insert_punctuated(out, node.types)
		table.insert(out, node.tailType)
		table.insert(out, node.closeParens)
		return out
	end,
	variadic = function(node: types.CstTypePackVariadic)
		const out: { types.CstNode? } = {}
		table.insert(out, node.ellipsis)
		table.insert(out, node.type)
		return out
	end,
	generic = function(node: types.CstTypePackGeneric)
		return { node.name, node.ellipsis }
	end,
}

lookups["local"] = {
	["local"] = function(node: types.CstLocal)
		const out: { types.CstNode? } = { node.name }
		table.insert(out, node.colon)
		table.insert(out, node.annotation)
		return out
	end,
}

lookups.attribute = {
	attribute = function(node: types.CstAttribute)
		return { node.name }
	end,
}

-- tokens have no tag, except the eof token
lookups.token = {
	token = no_children,
	eof = no_children,
}

for _, v in lookups do
	table.freeze(v)
end

return table.freeze(lookups)
