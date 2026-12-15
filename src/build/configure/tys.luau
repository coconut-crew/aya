const path = require("@std/path")

export type Format = string
export type Attributes = { [string]: string? }
export type CrateId = string
export type BuildStepId = string

export type ArtifactHash = string
export type UnitHash = string

export type Term =
	| { kind: "is", crate: CrateId }
	| { kind: "descendant_of", crate: CrateId }
	| { kind: "attribute_eq", attribute: string, value: string }
	| { kind: "attribute_exists", attribute: string }
	| { kind: "all", terms: { Term } }
	| { kind: "any", terms: { Term } }
	| { kind: "not", term: Term }

export type TermVariable = | { kind: "descendant_of", crate: CrateId } | { kind: "attribute", attribute: string }

export type Subject = {
	crate: CrateId,
	ancestor_set: { [CrateId]: true },

	attributes: Attributes,
}

export type Crate = {
	location: path.Pathlike,
	dependencies: { CrateId },
	format: Format,
	singleton: boolean?,
}

export type Unit = {
	subject: Subject,
	artifacts: { Artifact },
	dependencies: { Unit },
}

export type Rule =
	| { kind: "add_build_step", when: Term, step: BuildStepId }
	| { kind: "set_attribute", when: Term, attribute: string, value: string }

export type RuleSet = { Rule }

export type BuildStep = {
	implementer: CrateId,

	input_fmt: Format,
	output_fmt: Format,

	relevant_attributes: { [string]: true },
	relevant_dependencies: { [string]: "transitive" | "direct" }?,
}

export type Config = {
	crates: { [CrateId]: Crate },
	build_steps: { [BuildStepId]: BuildStep },

	roots: { CrateId },

	rules: RuleSet,

	profile: Attributes,
	tool_profile: Attributes,
}

export type Invocation = {
	artifact: ArtifactHash,
	build_step: BuildStepId,
	attributes: Attributes,

	inputs: { [Format]: { ArtifactHash } },

	tool: ArtifactHash,
	tool_dependencies: { [ArtifactHash]: true? },
}

export type SourceArtifact = {
	kind: "source",
	hash: ArtifactHash,
	crate: CrateId,
	format: Format,
	location: path.Pathlike,
}

export type BuiltArtifact = {
	kind: "built",
	hash: ArtifactHash,
	crate: CrateId,
	format: Format,
	step: Invocation,
}

export type Artifact = SourceArtifact | BuiltArtifact

export type BuildGraph = {
	artifacts: { [ArtifactHash]: Artifact },
	targets: { [CrateId]: { [ArtifactHash]: true? } },
}

return nil
