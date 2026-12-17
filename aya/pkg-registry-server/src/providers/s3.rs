use s3::creds::Credentials;
use std::{env, io::Cursor};

use super::PackageId;
use crate::error::*;
use crate::providers::Provider;

pub struct S3StorageProvider {
    bucket: Box<s3::Bucket>,
}

pub struct S3StorageProviderConfiguration {
    bucket_name: String,
    region: String,
    endpoint: Option<String>,
}

impl S3StorageProvider {
    pub fn new_from_env() -> anyhow::Result<Self> {
        let bucket_name = env::var("S3_BUCKET")?;
        let region_name = env::var("AWS_REGION")?;
        let endpoint = env::var("S3_ENDPOINT")
            .ok()
            .filter(|value| !value.is_empty());

        let region = match &endpoint {
            Some(endpoint) => s3::Region::Custom {
                region: region_name,
                endpoint: endpoint.clone(),
            },
            None => region_name.parse()?,
        };

        let credentials = Credentials::from_env()?;
        let mut bucket = s3::Bucket::new(&bucket_name, region, credentials)?;

        if endpoint.is_some() {
            bucket = bucket.with_path_style();
        }

        Ok(Self { bucket })
    }
}

fn get_key_for_package_id(id: &PackageId) -> String {
    return format!("packages/{}@{}", id.name, id.version);
}

impl Provider for S3StorageProvider {
    async fn download(&self, id: &super::PackageId) -> Result<super::StorageOutput, ProviderError> {
        let key = get_key_for_package_id(id);
        let object = self
            .bucket
            .get_object(&key)
            .await
            .map_err(|_| ProviderError::Missing {
                package: id.name.clone(),
            })?;

        Ok(Box::new(Cursor::new(object.to_vec())))
    }

    async fn upload(&self, id: &super::PackageId, contents: &[u8]) -> Result<(), ProviderError> {
        let key = get_key_for_package_id(id);

        self.bucket
            .put_object_builder(key, contents)
            .with_content_type("application/octet-stream")
            .execute()
            .await
            .map_err(|_| ProviderError::FailedUpload {
                package: id.name.clone(),
            })?;

        Ok(())
    }
}
