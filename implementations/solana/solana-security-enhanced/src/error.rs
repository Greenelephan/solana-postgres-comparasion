use solana_program::program_error::ProgramError;
use thiserror::Error;

#[derive(Error, Debug, Copy, Clone)]
pub enum CertificateError {
    #[error("Invalid string length")]
    InvalidStringLength,
    
    #[error("Invalid document hash format")]
    InvalidDocumentHash,
    
    #[error("Invalid timestamp")]
    InvalidTimestamp,
    
    #[error("Certificate already exists")]
    CertificateAlreadyExists,
    
    #[error("Certificate not found")]
    CertificateNotFound,
    
    #[error("Unauthorized issuer")]
    UnauthorizedIssuer,
    
    #[error("Certificate already revoked")]
    CertificateAlreadyRevoked,
    
    #[error("Invalid certificate ID format")]
    InvalidCertificateId,
    
    #[error("Authority not initialized")]
    AuthorityNotInitialized,
    
    #[error("Maximum issuers reached")]
    MaxIssuersReached,
    
    #[error("Invalid metadata")]
    InvalidMetadata,
    
    #[error("Arithmetic overflow")]
    ArithmeticOverflow,
}

impl From<CertificateError> for ProgramError {
    fn from(e: CertificateError) -> Self {
        ProgramError::Custom(e as u32)
    }
}