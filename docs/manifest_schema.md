# manifest schema

## root manifest

named `project.aya` at repo root directory

```yaml
# workspace-level config
workspace:
    # paths to package manifests
    members:
        - "src/package.aya"

    lints:
        - lints

    dev_dependencies:
        lints: { version: 0.1.0, github: coconut-crew }

# packages can also be defined here
packages:
    # a directory containing a `package.aya`
    server:
		path: src/server

    # or inline
    client:
        version: 0.1.0
        dependencies:
            log: { version: 0.1.0, github: coconut-crew }
        crates:
            # a path
            other:
                path: src/meow
                visibility: private

            # or inline
            root:
                visibility: private
                exports:
                    - "**"
                needs:
                    - log/client
```

## package manifest

Package manifests should have the name `package.aya`

```yaml
name: server

# must be semver
version: 0.1.0

dependencies:
    log: { version: 0.1.0, github: coconut-crew }

crates:
    root:
        path: ""
        visibility: private
```

## crate manifest

`crate.aya`

```yaml
needs:
    # no package prefix means the current package
    - shared
    - richterm/styling

exports:
    # globs
    - "**"
    # exact files
    - src/main.luau
```

## git package invariants

- Only one package is allowed to be defined, and it must be defined in `project.aya`
