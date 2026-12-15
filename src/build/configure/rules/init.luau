const term = require("@src/build/configure/rules/term")
const tys = require("@src/build/configure/tys")
const table_hashing = require("@src/common/utils/table_hashing")
const type_fns = require("@vendor/type_fns")

type ApplyCtx = {
	steps: { [tys.BuildStepId]: tys.BuildStep },
	added: { tys.BuildStepId },

	subject: tys.Subject,
}

--[[
	LLM suggested refactor below.
	
	I went with it because it seems like a genuinely good idea. Feels verbose but,
	I have better things to be doing than refactoring an algorithm like that.
]]
-- format changes follow from each step's formats; steps that keep the format stay in rule order
const function order_by_format(ctx: ApplyCtx, fmt: tys.Format): { string }
	const ordered: { string } = {}
	while #ordered < #ctx.added do
		local changes_fmt: string? = nil
		for _, name in ctx.added do
			const step = ctx.steps[name]
			if table.find(ordered, name) or step.input_fmt ~= fmt then
				continue
			end

			if step.output_fmt == fmt then
				table.insert(ordered, name)
				continue
			end

			assert(changes_fmt == nil, `{changes_fmt} and {name} both read {ctx.subject.crate} at {fmt}`)
			changes_fmt = name
		end

		if #ordered == #ctx.added then
			break
		end

		assert(changes_fmt, `{ctx.subject.crate} stops at {fmt}, but some of its build steps read another format`)
		table.insert(ordered, changes_fmt)
		fmt = ctx.steps[changes_fmt].output_fmt
	end

	return ordered
end

const rule_dispatch: type_fns.TaggedUnionDispatchTable<tys.Rule, "kind", (ctx: ApplyCtx) -> ()> = {
	add_build_step = function(rule, ctx)
		assert(ctx.steps[rule.step], `unknown build step {rule.step}`)
		if table.find(ctx.added, rule.step) then
			return
		end

		table.insert(ctx.added, rule.step)
	end,

	set_attribute = function(rule, ctx)
		ctx.subject.attributes[rule.attribute] = rule.value
	end,
}

const rules = {}

function rules.apply(
	config: tys.Config,
	subject: tys.Subject,
	format: tys.Format
): (tys.Attributes, { tys.BuildStepId })
	const ctx: ApplyCtx = {
		steps = config.build_steps,
		added = {},

		subject = {
			crate = subject.crate,
			ancestor_set = subject.ancestor_set,
			attributes = table.clone(subject.attributes),
		},
	}

	const state_hashes: { [string]: true? } = {}

	local current_hash, last_hash = "1", "2"
	while current_hash ~= last_hash do
		for _, rule in config.rules do
			if term.check(ctx.subject, rule.when) then
				(rule_dispatch :: any)[rule.kind](rule, ctx)
			end
		end

		current_hash, last_hash = table_hashing.hash(ctx.subject :: any), current_hash

		state_hashes[current_hash] = true
	end

	return ctx.subject.attributes, order_by_format(ctx, config.crates[ctx.subject.crate].format)
end

function rules.tracked_ancestors(rule_set: tys.RuleSet): { [tys.CrateId]: true? }
	const tracked: { [tys.CrateId]: true? } = {}

	for _, rule in rule_set do
		for _, variable in term.variables(rule.when) do
			if variable.kind == "descendant_of" then
				tracked[variable.crate] = true
			end
		end
	end

	return tracked
end

return table.freeze(rules)
