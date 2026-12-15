#[derive(Clone)]
pub struct Manifest {}

pub struct WorkspaceManifest {}

#[derive(Clone)]
pub struct Version {
    version: semver::Version,
}

#[derive(Clone)]
pub enum Dependency {
    GitHub { version: Version, github: String },
}

// this is honestly all we care about for the package.
#[derive(Clone)]
pub struct Configuration {
    name: String,
    version: String,
}
