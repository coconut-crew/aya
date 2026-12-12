const crypto = require("@lute/crypto")
const to_hex = require("@src/common/utils/to_hex")

const table_hashing = {}

function table_hashing.hash_str_array(input: { string }): string
	const concatenated = table.concat(input, "\0")

	return to_hex.string(crypto.digest(crypto.hash.blake2b256, concatenated))
end

function table_hashing.hash_str_dictionary(input: { [string]: string }): string
	const keys = {}

	for key in input do
		table.insert(keys, key)
	end

	table.sort(keys)

	const contents = {}

	for _, key in keys do
		table.insert(contents, key)
		table.insert(contents, input[key])
	end

	const concatenated = table.concat(contents, "\0")

	return to_hex.string(crypto.digest(crypto.hash.blake2b256, concatenated))
end

return table.freeze(table_hashing)
