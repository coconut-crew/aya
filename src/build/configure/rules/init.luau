const term = require("@src/build/configure/rules/term")
const tys = require("@src/build/configure/tys")
const type_fns = require("@vendor/type_fns")

type ApplyCtx = {
	steps: { [tys.BuildStepId]: tys.BuildStep },
	added: { tys.BuildStepId },

	crate: tys.CrateId,
	attributes: tys.Attributes,

	crate_fmt: tys.Format,
}

--[[
	LLM suggested refactor below.
	
	I went with it because it seems like a genuinely good idea. Feels verbose but,
	I have better things to be doing than refactoring an algorithm like that.
]]
-- format changes follow from each step's formats; steps that keep the format stay in rule order
const function order_by_format(context: ApplyCtx): { string }
	const ordered: { string } = {}
	local current = context.crate_fmt
	while #ordered < #context.added do
		local changes_format: string? = nil
		for _, name in context.added do
			const step = context.steps[name]
			if table.find(ordered, name) or step.input_fmt ~= current then
				continue
			end

			if step.output_fmt == current then
				table.insert(ordered, name)
				continue
			end

			assert(changes_format == nil, `{changes_format} and {name} both read {context.crate} at {current}`)
			changes_format = name
		end

		if #ordered == #context.added then
			break
		end

		assert(changes_format, `{context.crate} stops at {current}, but some of its build steps read another format`)
		table.insert(ordered, changes_format)
		current = context.steps[changes_format].output_fmt
	end

	return ordered
end

const rule_dispatch: type_fns.TaggedUnionDispatchTable<tys.Rule, "kind", (ctx: ApplyCtx) -> ()> = {
	add_build_step = function(rule, context)
		assert(context.steps[rule.step], `unknown build step {rule.step}`)
		if table.find(context.added, rule.step) then
			return
		end

		table.insert(context.added, rule.step)
	end,

	set_attribute = function(rule, context)
		context.attributes[rule.attribute] = rule.value
	end,
}

const rules = {}

function rules.apply(
	config: tys.Config,
	subject: tys.Subject,
	format: tys.Format
): (tys.Attributes, { tys.BuildStepId })
	const context: ApplyCtx = {
		steps = config.build_steps,
		added = {},

		crate = subject.crate,
		crate_fmt = format,

		attributes = table.clone(subject.attributes),
	}

	for _, rule in config.rules do
		if term.check(subject, rule.when) then
			(rule_dispatch :: any)[rule.kind](rule, context)
		end
	end

	return context.attributes, order_by_format(context)
end

return table.freeze(rules)
