use anyhow::{Context, anyhow};
use rocket::{
    Data, State,
    data::{ByteUnit, ToByteUnit},
    http::ContentType,
    response::stream::ReaderStream,
};

use crate::{
    error::ProviderError,
    providers::{PackageId, Provider, StorageOutput, StorageProvider},
};

#[macro_use]
extern crate rocket;

mod error;
mod manifest;
mod providers;

#[get("/v1/package/<name>/<version>")]
async fn download_package(
    name: &str,
    version: &str,
    provider: &State<StorageProvider>,
) -> Result<(ContentType, ReaderStream![StorageOutput]), error::ProviderError> {
    let semver_ver = semver::Version::parse(version).unwrap();
    let id = PackageId {
        name: name.to_string(),
        version: semver_ver,
    };
    let package = provider.download(&id).await;

    match package.map(ReaderStream::one) {
        Ok(value) => Ok((ContentType::GZIP, value)),
        Err(e) => Err(e),
    }
}

// #[get("/v1/package/<name>/<version>/manifest")]
// async fn download_manifest(name: &str, version: &str) {

// }

#[post("/v1/publish/<name>/<version>", data = "<data>")]
async fn publish_package(
    name: &str,
    version: &str,
    data: Data<'_>,
    provider: &State<StorageProvider>,
) -> Result<(), ProviderError> {
    let max_size: ByteUnit = 5.megabytes();

    let contents = data
        .open(max_size)
        .into_bytes()
        .await
        .map_err(|_| ProviderError::TooLarge {
            max: max_size.to_string(),
        })?;

    if !contents.is_complete() {
        return Err(ProviderError::FailedUpload {
            package: name.to_string(),
        }); // todo: error handling
    }

    let semver_ver = semver::Version::parse(version).unwrap();
    let id = PackageId {
        name: name.to_string(),
        version: semver_ver,
    };

    provider.upload(&id, &contents[..]).await?;

    Ok(())
}

#[launch]
fn launch() -> _ {
    rocket::build()
        .mount("/", routes![download_package, publish_package])
        .manage(StorageProvider::from_env())
}
