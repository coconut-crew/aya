--[[
	AI-generated dev script
]]

const process = require("@std/process")

-- npm is a .cmd shim on windows, so it has to go through the shell
for _, command in { "npm install", "npm run compile" } do
	const res = process.system(command, { cwd = "editors/vscode", stdio = "inherit" })
	if not res.ok then
		process.exit(res.exitcode)
	end
end
