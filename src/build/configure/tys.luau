export type Term =
	| { kind: "is", crate: string }
	| { kind: "dependency_of", crate: string }
	| { kind: "flag", flag: string }
	| { kind: "all", terms: { Term } }
	| { kind: "any", terms: { Term } }
	| { kind: "not", term: Term }

export type Subject = {
	crate: string,
	ancestors: { [string]: true },
	flags: { [string]: true },
}

return nil
