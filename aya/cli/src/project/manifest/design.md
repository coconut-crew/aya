# Manifest Files

## Goals

- User-supported project structure. you should be able to import rulesets, crate configurations, whatever.
- Expressiveness and intuitiveness without losing machine readability

## Root file

~

- The root file must be named `ayafile`
- It is where the project root is. The build directory will go alongside it.
- The root file can specify package declarations.

```yaml
workspace:
	members: [src/server, src/client]
```

## Imports

- Wherever a value is accepted, you can use an import

src/client/package.aya

```yaml
package:
	name: client

	rules:
		# Expands
		- { import: "root:misc/optimize.aya#rules" }

	dependencies:
		# Expands
		- { import: "root:misc/optimize.aya#dependencies" }
```

/misc/optimize.aya

```yaml
rules:
	- when: { is: client, use: anticheat/obfuscate }

dependencies:
	- optimizer: { version: "0.1.0" }
	- minifier: { version: "0.2.0" }
```

### Paths

- A leading `/` is relative to the closest `ayafile` **regardless of whether or not that is the ayafile the build system has loaded**
- Any path without a leading `/` is relative to that file
