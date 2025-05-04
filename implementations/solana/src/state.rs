use borsh::{BorshDeserialize, BorshSerialize};

#[derive(BorshSerialize, BorshDeserialize, Debug, Clone)]
pub struct Certificate {
    pub id: String,
    pub issuer: String,
    pub issued_to: String,
    pub document_hash: String,
    pub issue_date: i64,
    pub expiry_date: i64,
    pub status: CertificateStatus,
    pub metadata: CertificateMetadata,
}

#[derive(BorshSerialize, BorshDeserialize, Debug, Clone)]
pub struct CertificateMetadata {
    pub degree: String,
    pub grade: String,
}

#[derive(BorshSerialize, BorshDeserialize, Debug, PartialEq, Clone)]
pub enum CertificateStatus {
    Valid,
    Revoked,
    Expired,
}
