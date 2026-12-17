const path = require("@std/path")

export type NirSource = {
	stat: "source",

	stamp: path.Path,
	files: { path.Path },
}

export type NirInvocation = {
	stat: "invocation",

	tool: path.Pathlike,
	src: path.Pathlike,
	dst: path.Pathlike,

	rsp: path.Path,
	rsp_content: string,

	stamp: path.Path,
	needs: { path.Path },
}

export type NirTarget = {
	stat: "target",

	crate: string,
	needs: { path.Path },
}

export type NirStat = NirSource | NirInvocation | NirTarget

return nil
