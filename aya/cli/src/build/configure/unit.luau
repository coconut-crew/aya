const tys = require("@src/build/configure/tys")

const function hash_at(self: tys.Unit, reader: tys.BuildStepId, format: tys.Format): tys.ArtifactHash
	for index = #self.artifacts, 1, -1 do
		const artifact = self.artifacts[index]
		if artifact.format == format then
			return artifact.hash
		end
	end

	const crate = self.subject.crate
	error(`{reader} reads {crate} at {format}, but {crate} never reaches {format}`, 0)
end

const function dependencies_of(self: tys.Unit, array: { tys.Unit }?, seen: { [tys.Unit]: true? }?): { tys.Unit }
	seen, array = seen or {}, array or {}

	for _, dependency in self.dependencies do
		if seen[dependency] then
			continue
		end

		seen[dependency] = true
		dependencies_of(dependency, array, seen)

		table.insert(array, dependency)
	end

	return array
end

const unit = {}

function unit.dependency_hashes(self: tys.Unit, seen: { [tys.ArtifactHash]: true? }?): { [tys.ArtifactHash]: true? }
	seen = seen or {}

	for _, dependency in self.dependencies do
		seen[unit.latest(dependency).hash] = true
		unit.dependency_hashes(dependency, seen)
	end

	return seen
end

function unit.latest(self: tys.Unit): tys.Artifact
	return self.artifacts[#self.artifacts]
end

function unit.inputs(
	self: tys.Unit,
	reader: tys.BuildStepId,
	format: tys.Format,
	include_transitives: boolean?
): { tys.ArtifactHash }
	const hashes: { tys.ArtifactHash } = {}
	const crate_hashes: { [tys.CrateId]: tys.ArtifactHash } = {}

	if include_transitives then
		const dependencies = dependencies_of(self)

		for idx = #dependencies, 1, -1 do
			const dependency = dependencies[idx]

			const crate = dependency.subject.crate
			const hash = hash_at(dependency, reader, format)

			const artifact = crate_hashes[crate]
			if not artifact then
				crate_hashes[crate] = hash
				table.insert(hashes, hash)
			elseif artifact ~= hash then
				error(`{reader} depends on {crate} built two different ways`)
			end
		end

		return hashes
	else
		for _, dependency in self.dependencies do
			table.insert(hashes, hash_at(dependency, reader, format))
		end

		return hashes
	end
end

return table.freeze(unit)
