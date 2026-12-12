const tys = require("@src/build/configure/tys")
const type_fns = require("@vendor/type_fns")

const term = {}

const term_dispatch: type_fns.TaggedUnionDispatchTable<tys.Term, "kind", (subject: tys.Subject) -> boolean> = {
	is = function(condition, subject)
		return subject.crate == condition.crate
	end,

	dependency_of = function(condition, subject)
		return subject.ancestors[condition.crate] == true
	end,

	flag = function(condition, subject)
		return subject.flags[condition.flag] == true
	end,

	all = function(condition, subject)
		for _, inner_term in condition.terms do
			if not term.check(subject, inner_term) then
				return false
			end
		end

		return true
	end,

	any = function(condition, subject)
		for _, inner_term in condition.terms do
			if term.check(subject, inner_term) then
				return true
			end
		end

		return false
	end,

	["not"] = function(condition, subject)
		return not term.check(subject, condition.term)
	end,
}

function term.check(subject: tys.Subject, condition: tys.Term): boolean
	return (term_dispatch :: any)[condition.kind](condition, subject)
end

return table.freeze(term)
