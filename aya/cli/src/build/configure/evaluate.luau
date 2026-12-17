const filter_keys = require("@src/common/utils/filter_keys")
const rules = require("@src/build/configure/rules")
const table_hashing = require("@src/common/utils/table_hashing")
const configure_tys = require("@src/build/configure/configure_tys")
const unit = require("@src/build/configure/unit")

type EvaluationCtx = {
	config: configure_tys.Config,
	tracked_ancestors: { [configure_tys.CrateId]: true? },

	units: { [configure_tys.UnitHash]: configure_tys.Unit },
	in_progress: { [configure_tys.UnitHash]: true? },

	artifacts: { [configure_tys.ArtifactHash]: configure_tys.Artifact },
}

const function assert_crate(config: configure_tys.Config, id: configure_tys.CrateId): configure_tys.Crate
	return assert(config.crates[id], `unknown crate {id}`)
end

const function reachable(
	config: configure_tys.Config,
	crate: configure_tys.CrateId,
	seen: { [configure_tys.CrateId]: true }?
): { [configure_tys.CrateId]: true }
	seen = seen or {}
	if seen[crate] then
		return seen
	end

	seen[crate] = true
	for _, dependency in assert_crate(config, crate).dependencies do
		reachable(config, dependency, seen)
	end

	return seen
end

const function singleton_subject(
	ctx: EvaluationCtx,
	crate: configure_tys.CrateId,
	root: configure_tys.Subject
): configure_tys.Subject
	const ancestors: { [configure_tys.CrateId]: true } = {}
	for above in reachable(ctx.config, root.crate) do
		if ctx.tracked_ancestors[above] and above ~= crate and reachable(ctx.config, above)[crate] then
			ancestors[above] = true
		end
	end

	return { crate = crate, ancestor_set = ancestors, attributes = root.attributes }
end

const function ancestors_below(ctx: EvaluationCtx, subject: configure_tys.Subject): { [configure_tys.CrateId]: true }
	if not ctx.tracked_ancestors[subject.crate] then
		return subject.ancestor_set
	end

	const ancestors = table.clone(subject.ancestor_set)
	ancestors[subject.crate] = true
	return ancestors
end

const evaluate = {}

function evaluate.add_build_step(
	ctx: EvaluationCtx,
	current: configure_tys.Unit,
	step_id: configure_tys.BuildStepId,
	attributes: configure_tys.Attributes
)
	const step = ctx.config.build_steps[step_id]
	const tool = evaluate.visit_root(ctx, step.implementer, ctx.config.tool_profile)

	const inputs: { [configure_tys.Format]: { configure_tys.ArtifactHash } } = {}
	for format, scope in step.relevant_dependencies or {} do
		inputs[format] = unit.inputs(current, step_id, format, scope == "transitive")
	end

	const invocation: configure_tys.Invocation = {
		artifact = unit.latest(current).hash,
		build_step = step_id,
		attributes = filter_keys(attributes, step.relevant_attributes),
		inputs = inputs,
		tool = unit.latest(tool).hash,
		tool_dependencies = unit.dependency_hashes(tool),
	}

	const artifact: configure_tys.BuiltArtifact = {
		kind = "built",
		hash = table_hashing.hash(invocation :: any),
		crate = current.subject.crate,
		format = step.output_fmt,
		step = invocation,
	}

	ctx.artifacts[artifact.hash] = artifact
	table.insert(current.artifacts, artifact)
end

function evaluate.visit_root(
	ctx: EvaluationCtx,
	crate: configure_tys.CrateId,
	attributes: configure_tys.Attributes
): configure_tys.Unit
	const subject: configure_tys.Subject = { crate = crate, ancestor_set = {}, attributes = attributes }
	return evaluate.visit_unit(ctx, subject, subject)
end

function evaluate.visit_unit(
	ctx: EvaluationCtx,
	passed: configure_tys.Subject,
	root: configure_tys.Subject
): configure_tys.Unit
	const crate = assert_crate(ctx.config, passed.crate)
	const subject = if crate.singleton then singleton_subject(ctx, passed.crate, root) else passed

	const hash = table_hashing.hash(subject :: any)
	const existing = ctx.units[hash]
	if existing then
		return existing
	end

	assert(not ctx.in_progress[hash], `{subject.crate} depends on itself, a build step may need its own output`)
	ctx.in_progress[hash] = true

	const source: configure_tys.SourceArtifact = {
		kind = "source",
		hash = table_hashing.hash({ source = subject.crate }),
		crate = subject.crate,
		format = crate.format,
		location = crate.location,
	}
	ctx.artifacts[source.hash] = source

	const current: configure_tys.Unit = { subject = subject, artifacts = { source }, dependencies = {} }
	const attributes, steps = rules.apply(ctx.config, subject, crate.format)

	const ancestors = ancestors_below(ctx, subject)
	for _, dependency in crate.dependencies do
		const dependency_subject = { crate = dependency, ancestor_set = ancestors, attributes = attributes }
		table.insert(current.dependencies, evaluate.visit_unit(ctx, dependency_subject, root))
	end

	for _, step_id in steps do
		evaluate.add_build_step(ctx, current, step_id, attributes)
	end

	ctx.in_progress[hash] = nil
	ctx.units[hash] = current
	return current
end

function evaluate.config(config: configure_tys.Config): configure_tys.BuildGraph
	const ctx: EvaluationCtx = {
		config = config,
		tracked_ancestors = rules.tracked_ancestors(config.rules),

		units = {},
		in_progress = {},

		artifacts = {},
	}

	const targets: { [configure_tys.CrateId]: { [configure_tys.ArtifactHash]: true? } } = {}
	for _, root in config.roots do
		const root_unit = evaluate.visit_root(ctx, root, config.profile)
		const hashes = unit.dependency_hashes(root_unit)
		hashes[unit.latest(root_unit).hash] = true
		targets[root] = hashes
	end

	return { artifacts = ctx.artifacts, targets = targets }
end

return table.freeze(evaluate)
