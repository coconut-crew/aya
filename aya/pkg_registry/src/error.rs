use rocket::{data::ByteUnit, http::Status};

use crate::providers::PackageId;
use thiserror::Error;

#[derive(Responder, Error, Debug)]
pub enum ProviderError {
    #[response(status = 404)]
    #[error("package {package} is not downloadable")]
    Missing { package: String }, // missing what?

    #[response(status = 500)]
    #[error("package failed to be uploaded due to an error at the provider")]
    FailedUpload { package: String },

    #[response(status = 400)]
    #[error("unable to upload because body is too large, expected max {max}")]
    TooLarge { max: String },
}
