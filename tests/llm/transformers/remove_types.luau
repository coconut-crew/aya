const query = require("@aya/build/transformer/query")

-- inline syntax is dropped with its trivia so `x: number` becomes `x`, not `x `
const function erase(replacements: { [any]: any }, node: any?)
	if node == nil then
		return
	end

	replacements[node] = { content = "", preserveTrivia = false }
end

const function erase_punctuated(replacements: { [any]: any }, list: any)
	for index = 1, #list do
		erase(replacements, list[index])
		erase(replacements, list.separators[index])
	end
end

const function erase_generics(replacements: { [any]: any }, func: any)
	erase(replacements, func.openGenerics)

	for index = 1, #func.generics do
		const generic = func.generics[index]
		erase(replacements, generic.name)
		erase(replacements, generic.equals)
		erase(replacements, generic.default)
		erase(replacements, func.generics.separators[index])
	end

	for index = 1, #func.genericPacks do
		const pack = func.genericPacks[index]
		erase(replacements, pack.name)
		erase(replacements, pack.ellipsis)
		erase(replacements, pack.equals)
		erase(replacements, pack.default)
		erase(replacements, func.genericPacks.separators[index])
	end

	erase(replacements, func.closeGenerics)
end

return function()
	const replacements = {}

	-- whole statements keep their surrounding trivia so neighbouring lines stay apart
	for _, statement in query("stat.typealias", "stat.typefunction") do
		replacements[statement] = ""
	end

	for _, binding in query("local") do
		erase(replacements, binding.colon)
		erase(replacements, binding.annotation)
	end

	for _, func in query("expr.function") do
		erase_generics(replacements, func)
		erase(replacements, func.varargColon)
		erase(replacements, func.varargAnnotation)
		erase(replacements, func.returnSpecifier)
		erase(replacements, func.returnAnnotation)
	end

	for _, cast in query("expr.cast") do
		erase(replacements, cast.operator)
		erase(replacements, cast.annotation)
	end

	for _, instantiate in query("expr.instantiate") do
		erase(replacements, instantiate.leftArrow1)
		erase(replacements, instantiate.leftArrow2)
		erase_punctuated(replacements, instantiate.typeArguments)
		erase(replacements, instantiate.rightArrow1)
		erase(replacements, instantiate.rightArrow2)
	end

	return replacements
end
