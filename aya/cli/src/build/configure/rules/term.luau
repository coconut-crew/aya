const configure_tys = require("@src/build/configure/configure_tys")
const type_fns = require("@vendor/type_fns")

const function collect_variables(
	condition: configure_tys.Term,
	variables: { [string]: configure_tys.TermVariable }
): { [string]: configure_tys.TermVariable }
	if condition.kind == "attribute_exists" or condition.kind == "attribute_eq" then
		variables[`attribute:{condition.attribute}`] = {
			kind = "attribute",
			attribute = condition.attribute,
		}
	elseif condition.kind == "descendant_of" then
		variables[`descendant:{condition.crate}`] = {
			kind = "descendant_of",
			crate = condition.crate,
		}
	elseif condition.kind == "not" then
		collect_variables(condition.term, variables)
	elseif condition.kind == "all" or condition.kind == "any" then
		for _, inner in condition.terms do
			collect_variables(inner, variables)
		end
	end

	return variables
end

const term = {}

const term_dispatch: type_fns.TaggedUnionDispatchTable<configure_tys.Term, "kind", (subject: configure_tys.Subject) -> boolean> =
	{
		is = function(condition, subject)
			return subject.crate == condition.crate
		end,

		descendant_of = function(condition, subject)
			return subject.ancestor_set[condition.crate] == true
		end,

		attribute_eq = function(condition, subject)
			return subject.attributes[condition.attribute] == condition.value
		end,

		attribute_exists = function(condition, subject)
			return subject.attributes[condition.attribute] ~= nil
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

function term.check(subject: configure_tys.Subject, condition: configure_tys.Term): boolean
	return (term_dispatch :: any)[condition.kind](condition, subject)
end

function term.variables(condition: configure_tys.Term): { [string]: configure_tys.TermVariable }
	return collect_variables(condition, {})
end

return table.freeze(term)
