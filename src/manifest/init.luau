const fs = require("@std/fs")
const log = require("@src/common/log")
const manifest_parser = require("@src/manifest/manifest_parser")
const manifest_tys = require("@src/manifest/manifest_tys")
const path = require("@std/path")
const semver = require("@src/pkg/utils/semver")
const semver_range = require("@src/pkg/utils/semver_range")
const yaml_luau = require("@pkg/yaml_luau")

const CONFIG_FILE_NAME = ".aya.yaml"

const manifest = {
	CONFIG_FILE_NAME = CONFIG_FILE_NAME,
}

function manifest.resolve(root_manifest_path: path.Pathlike)
	log.trace("bringing manifest in")

	const root_manifest_str = fs.readFileToString(root_manifest_path)
	const deserialized = yaml_luau.deserialize(root_manifest_str)

	manifest_parser.project_file(deserialized)
end

function manifest.find_closest_config(location: path.Pathlike): path.Pathlike?
	-- relative locations have to be made absolute, or the walk stops at the working directory
	local cursor = path.resolve(location)

	while true do
		const potential_config_path = path.join(cursor, CONFIG_FILE_NAME)
		if fs.exists(potential_config_path) then
			return potential_config_path
		end

		if #cursor.parts == 0 then
			return nil
		end

		cursor = path.resolve(cursor, "..")
	end
end

return table.freeze(manifest)
