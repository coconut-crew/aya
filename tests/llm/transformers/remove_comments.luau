const query = require("@aya/build/transformer/query")

const function is_comment(trivia: any): boolean
	return trivia.tag == "comment" or trivia.tag == "blockcomment"
end

-- returns the trivia text without comments, and whether any comment was dropped
const function strip_comments(trivia_list: { any }): (string, boolean)
	local text = ""
	local dropped = false

	for _, trivia in trivia_list do
		if is_comment(trivia) then
			dropped = true
			continue
		end
		text ..= trivia.text
	end

	return text, dropped
end

-- the cst is frozen, so a token is rewritten through a printer replacement instead
const function replace_token(replacements: { [any]: any }, token: any)
	const leading, leading_dropped = strip_comments(token.leadingTrivia)
	const trailing, trailing_dropped = strip_comments(token.trailingTrivia)
	if not leading_dropped and not trailing_dropped then
		return
	end

	replacements[token] = {
		content = leading .. token.text .. trailing,
		preserveTrivia = false,
	}
end

return function()
	const replacements = {}

	-- comments after the last statement sit on the eof token, which has its own tag
	for _, token in query("token", "token.eof") do
		replace_token(replacements, token)
	end

	return replacements
end
