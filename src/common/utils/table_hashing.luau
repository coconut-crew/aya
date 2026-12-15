const crypto = require("@lute/crypto")
const to_hex = require("@src/common/utils/to_hex")

type HashableValue = string | boolean | number | HashableTable
type HashableTable = { read [string]: HashableValue } | { read [number]: HashableValue }

const table_hashing = {}

function table_hashing.hash(input: HashableTable): string
	const entries: { [string | number]: HashableValue } = input :: any

	const keys: { string | number } = {}

	for key in entries do
		table.insert(keys, key)
	end

	table.sort(keys)

	const contents = {}

	for _, key in keys do
		table.insert(contents, type(key))
		table.insert(contents, tostring(key))

		const value = entries[key]

		table.insert(contents, type(value))

		if type(value) == "table" then
			table.insert(contents, table_hashing.hash(value))
		elseif type(value) == "string" then
			table.insert(contents, tostring(#value))
			table.insert(contents, value)
		elseif type(value) == "number" or type(value) == "boolean" then
			table.insert(contents, tostring(value))
		end
	end

	const concatenated = table.concat(contents, "\0")

	return to_hex.string(crypto.digest(crypto.hash.blake2b256, concatenated))
end

return table.freeze(table_hashing)
