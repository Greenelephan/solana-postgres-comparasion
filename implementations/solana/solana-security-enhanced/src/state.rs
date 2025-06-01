use borsh::{BorshDeserialize, BorshSerialize};
use solana_program::pubkey::Pubkey;

// Constants for validation
pub const MAX_ID_LENGTH: usize = 64;
pub const MAX_STRING_LENGTH: usize = 256;
pub const MAX_HASH_LENGTH: usize = 64;
pub const MIN_HASH_LENGTH: usize = 32;

#[derive(BorshSerialize, BorshDeserialize, Debug, Clone)]
pub struct Certificate {
    pub id: String,
    pub issuer: Pubkey,
    pub issued_to: String,
    pub document_hash: String,
    pub issue_date: i64,
    pub expiry_date: i64,
    pub status: CertificateStatus,
    pub metadata: CertificateMetadata,
    pub version: u8,
    pub revocation_timestamp: Option<i64>,
}

#[derive(BorshSerialize, BorshDeserialize, Debug, Clone)]
pub struct CertificateMetadata {
    pub degree: String,
    pub grade: String,
    pub institution: String,
}

#[derive(BorshSerialize, BorshDeserialize, Debug, PartialEq, Clone)]
pub enum CertificateStatus {
    Valid,
    Revoked,
    Expired,
}

#[derive(BorshSerialize, BorshDeserialize, Debug, Clone)]
pub struct AuthorityState {
    pub super_admin: Pubkey,
    pub authorized_issuers: Vec<Pubkey>,
    pub max_issuers: u8,
    pub is_initialized: bool,
}

impl AuthorityState {
    pub const MAX_AUTHORIZED_ISSUERS: u8 = 10;
}