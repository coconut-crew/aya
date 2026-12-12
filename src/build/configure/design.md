# Components

## Crates

- The compilation unit

Fields:

- format: The format the crate is in. Defaults to luau, but can be something like .blink or whatever
- needs: dependencies of the crate. Perhaps should be renamed?

## Build step

- A build step gets a crate from A -> B
- Implementor is also built under the dependency graph!!

Fields:

- implementor: The crate implementing the build step
- input: An array of formats
- output: A singular format

## Rules

- "Use pass (insert pass name) when under: client"
- Rules define the set of build steps which run on a crate
- Also defines the order in which steps are ran
- Defined in package or project manifest

Fields:

- step: The build step
- when: A query. see below

## Querying

- Querying is built as a series of terms
- Decides when steps are ran

Example terms:

- `is: <crate>`: the crate is...
- `under: <crate>`: the crate is being built under...
- `all`, `any`, `not`: combine other terms

## Units

- Crate + context (ancestors, attributes)
- For example: a `utils` crate built under `client`, where `client` has an obfuscation pass under it, would produce a `utils & obfuscated` unit.
- **Important distinction:** This is NOT the output. You build units to get artifacts. Units are configure-only.

## Artifacts

- Building a unit gives you a series of artifacts.
- Building a root **crate** means building the final artifact of every **unit** under it

# end-to-end configure flow

1. Load all manifests relevant to the project (packages, crates, external dependencies)
2. Traverse the project from each root crate (e.g. game/server, game/client)
3. For each crate, match all the rules against that crate to build a chain of steps.
    - Validate the chain cuz it can be broken.
    - For each step in the chain, traverse the graph from the implementor's crate. important: this must be treated as a root crate to separate contexts.
    - Recursively visit each crate's dependencies. important note: **context must be passed in when visiting here**, as this is how the same dependency gets built multiple times for different roots/contexts.

Important note: The configure graph cannot have cyclical dependencies. To ensure there are no cyclical dependencies, upon each visit, check to make sure the unit isn't in the process of being configured.

# Output

- A hypergraph where nodes are artifacts and steps are hyperedges. Each step takes in the previous artifact and the implementor's artifact.
- The hypergraph gets turned into a ninja build graph
