use anyhow::anyhow;
use rocket::{http::Header, response::Responder};
use std::env;
use tokio::io::AsyncRead;

use crate::error::ProviderError;

mod s3;

#[derive(Debug, Clone, PartialEq, Eq, Hash, PartialOrd, Ord)]
pub struct PackageId {
    pub name: String,
    pub version: semver::Version,
}

#[derive(Debug, Clone, PartialEq, Eq, Hash, PartialOrd, Ord)]
pub struct PackageName {
    pub name: String,
}

// From wally
pub type StorageOutput = Box<dyn AsyncRead + Unpin + Send + Sync + 'static>;

pub(crate) trait Provider {
    async fn download(&self, id: &PackageId) -> Result<StorageOutput, ProviderError>;
    async fn upload(&self, id: &PackageId, contents: &[u8]) -> Result<(), ProviderError>;
}

pub(crate) enum StorageProvider {
    S3(s3::S3StorageProvider),
}

impl Provider for StorageProvider {
    async fn download(&self, id: &PackageId) -> Result<StorageOutput, ProviderError> {
        match self {
            Self::S3(s3) => s3.download(id).await,
        }
    }
    async fn upload(&self, id: &PackageId, contents: &[u8]) -> Result<(), ProviderError> {
        match self {
            Self::S3(s3) => s3.upload(id, contents).await,
        }
    }
}

impl StorageProvider {
    pub fn from_env<'a>() -> anyhow::Result<Self> {
        let provider_type: String = env::var("PROVIDER")?;

        match provider_type.as_str() {
            "s3" => s3::S3StorageProvider::new_from_env().map(|v| StorageProvider::S3(v)),
            _ => Err(anyhow!(format!(
                "Unable to find provider type {}",
                provider_type
            ))),
        }
    }
}
