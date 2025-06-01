use crate::error::CertificateError;
use crate::state::*;
use solana_program::{msg, clock::Clock};

pub fn validate_string_length(s: &str, max_length: usize, field_name: &str) -> Result<(), CertificateError> {
    if s.is_empty() || s.len() > max_length {
        msg!("Invalid {} length: {}", field_name, s.len());
        return Err(CertificateError::InvalidStringLength);
    }
    Ok(())
}

pub fn validate_certificate_id(id: &str) -> Result<(), CertificateError> {
    validate_string_length(id, MAX_ID_LENGTH, "certificate ID")?;
    
    // Check for valid characters (alphanumeric and hyphens)
    if !id.chars().all(|c| c.is_alphanumeric() || c == '-') {
        msg!("Invalid certificate ID format: {}", id);
        return Err(CertificateError::InvalidCertificateId);
    }
    Ok(())
}

pub fn validate_document_hash(hash: &str) -> Result<(), CertificateError> {
    if hash.len() < MIN_HASH_LENGTH || hash.len() > MAX_HASH_LENGTH {
        msg!("Invalid hash length: {}", hash.len());
        return Err(CertificateError::InvalidDocumentHash);
    }
    
    // Validate hex format
    if !hash.chars().all(|c| c.is_ascii_hexdigit()) {
        msg!("Invalid hash format - must be hexadecimal");
        return Err(CertificateError::InvalidDocumentHash);
    }
    Ok(())
}

pub fn validate_timestamps(issue_date: i64, expiry_date: i64, current_time: i64) -> Result<(), CertificateError> {
    // Check for reasonable timestamp values (not too far in past/future)
    const MAX_PAST_DAYS: i64 = 365; // 1 year
    const MAX_FUTURE_DAYS: i64 = 3650; // 10 years
    
    let min_timestamp = current_time.saturating_sub(MAX_PAST_DAYS * 86400);
    let max_timestamp = current_time.saturating_add(MAX_FUTURE_DAYS * 86400);
    
    if issue_date < min_timestamp || issue_date > current_time {
        msg!("Invalid issue date: {}", issue_date);
        return Err(CertificateError::InvalidTimestamp);
    }
    
    if expiry_date <= issue_date || expiry_date > max_timestamp {
        msg!("Invalid expiry date: {}", expiry_date);
        return Err(CertificateError::InvalidTimestamp);
    }
    
    Ok(())
}

pub fn validate_metadata(metadata: &CertificateMetadata) -> Result<(), CertificateError> {
    validate_string_length(&metadata.degree, MAX_STRING_LENGTH, "degree")?;
    validate_string_length(&metadata.grade, MAX_STRING_LENGTH, "grade")?;
    validate_string_length(&metadata.institution, MAX_STRING_LENGTH, "institution")?;
    Ok(())
}