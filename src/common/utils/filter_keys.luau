const function filter_keys<K, V>(input: { [K]: V }, filter: { [K]: true? }): { [K]: V }
	const out = table.clone(filter)

	for key in filter do
		out[key] = input[key]
	end

	return out
end

return filter_keys
