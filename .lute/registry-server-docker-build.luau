const process = require("@std/process")

process.run({ "docker", "build", "-f", "aya/pkg-registry-server/Dockerfile", "-t", "aya-pkg-registry", "." })
