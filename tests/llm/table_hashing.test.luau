const table_hashing = require("@src/common/utils/table_hashing")
const test = require("@std/test")

-- the same 32 entries, inserted first to last or last to first
const function numbered_entries(reversed: boolean): { [string]: string }
	const entries: { [string]: string } = {}
	for step = 1, 32 do
		const index = if reversed then 33 - step else step
		entries[`key{index}`] = `value{index}`
	end

	return entries
end

test.suite("table_hashing.hash_str_array", function(suite)
	suite:case("hashes equal arrays the same", function(t)
		t.eq(table_hashing.hash_str_array({ "a", "b" }), table_hashing.hash_str_array({ "a", "b" }))
	end)

	suite:case("depends on element order", function(t)
		t.neq(table_hashing.hash_str_array({ "a", "b" }), table_hashing.hash_str_array({ "b", "a" }))
	end)

	suite:case("keeps element boundaries apart", function(t)
		t.neq(table_hashing.hash_str_array({ "ab", "c" }), table_hashing.hash_str_array({ "a", "bc" }))
	end)
end)

test.suite("table_hashing.hash_dictionary", function(suite)
	suite:case("ignores insertion order", function(t)
		t.eq(
			table_hashing.hash_dictionary(numbered_entries(false)),
			table_hashing.hash_dictionary(numbered_entries(true))
		)
	end)

	suite:case("changes when a value changes", function(t)
		t.neq(table_hashing.hash_dictionary({ mode = "debug" }), table_hashing.hash_dictionary({ mode = "release" }))
	end)

	suite:case("changes when a key changes", function(t)
		t.neq(table_hashing.hash_dictionary({ mode = "debug" }), table_hashing.hash_dictionary({ kind = "debug" }))
	end)

	suite:case("keeps keys and string values apart", function(t)
		t.neq(table_hashing.hash_dictionary({ a = "bc" }), table_hashing.hash_dictionary({ ab = "c" }))
	end)

	suite:case("keeps keys and number values apart", function(t)
		t.neq(table_hashing.hash_dictionary({ a = 15 }), table_hashing.hash_dictionary({ a1 = 5 }))
	end)

	suite:case("distinguishes values of different types", function(t)
		t.neq(table_hashing.hash_dictionary({ a = "1" }), table_hashing.hash_dictionary({ a = 11 }))
		t.neq(table_hashing.hash_dictionary({ a = true }), table_hashing.hash_dictionary({ a = "true" }))
	end)

	suite:case("changes when a nested value changes", function(t)
		t.neq(
			table_hashing.hash_dictionary({ target = { os = "linux" } }),
			table_hashing.hash_dictionary({ target = { os = "windows" } })
		)
	end)

	suite:case("ignores insertion order in nested dictionaries", function(t)
		t.eq(
			table_hashing.hash_dictionary({ nested = numbered_entries(false) }),
			table_hashing.hash_dictionary({ nested = numbered_entries(true) })
		)
	end)
end)
