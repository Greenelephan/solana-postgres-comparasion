use borsh::{BorshDeserialize, BorshSerialize};
use solana_program::{
    account_info::{next_account_info, AccountInfo},
    entrypoint::ProgramResult,
    msg,
    program_error::ProgramError,
    pubkey::Pubkey,
    sysvar::{clock::Clock, Sysvar},
};
use crate::state::{CertificateMetadata, Certificate, CertificateStatus};


// Handler for the IssueCertificate instruction
pub fn issue_certificate(
    program_id: &Pubkey,
    accounts: &[AccountInfo],
    id: String,
    issued_to: String,
    document_hash: String,
    expiry_date: i64,
    metadata: CertificateMetadata,
) -> ProgramResult {
    msg!("Starting issue_certificate instruction");
    msg!("Input data - id: {}, issued_to: {}, document_hash: {}, expiry_date: {}", 
         id, issued_to, document_hash, expiry_date);
    msg!("Metadata - degree: {}, grade: {}", metadata.degree, metadata.grade);

    let account_info_iter = &mut accounts.iter();

    // Get the account that will store the certificate
    let certificate_account = next_account_info(account_info_iter)?;
    msg!("Certificate account: {}", certificate_account.key);
    
    // Get the issuer account (must be the signer)
    let issuer_account = next_account_info(account_info_iter)?;
    msg!("Issuer account: {}", issuer_account.key);

    // Check if the issuer signed the transaction
    if !issuer_account.is_signer {
        msg!("Certificate issuance requires issuer signature");
        return Err(ProgramError::MissingRequiredSignature);
    }

    // Check if the certificate account is owned by the program
    if certificate_account.owner != program_id {
        msg!("Certificate account does not have the correct program id");
        return Err(ProgramError::IncorrectProgramId);
    }

    let clock = Clock::get()?;
    let current_timestamp = clock.unix_timestamp;
    msg!("Current timestamp: {}", current_timestamp);

    // Create the new certificate
    let certificate = Certificate {
        id,
        issuer: issuer_account.key.to_string(),
        issued_to,
        document_hash,
        issue_date: current_timestamp,
        expiry_date,
        status: CertificateStatus::Valid,
        metadata,
    };

    msg!("Attempting to serialize certificate");
    // Serialize the certificate data to the account
    certificate.serialize(&mut *certificate_account.data.borrow_mut())?;
    msg!("Certificate serialization successful");

    msg!("Certificate issued successfully!");
    Ok(())
}

// Handler for the RevokeCertificate instruction
pub fn revoke_certificate(
    program_id: &Pubkey,
    accounts: &[AccountInfo],
    id: String,
) -> ProgramResult {
    msg!("Starting revoke_certificate instruction");
    msg!("Input data - id: {}", id);

    let account_info_iter = &mut accounts.iter();

    // Get the account that stores the certificate
    let certificate_account = next_account_info(account_info_iter)?;
    msg!("Certificate account: {}", certificate_account.key);
    
    // Get the issuer account (must be the signer)
    let issuer_account = next_account_info(account_info_iter)?;
    msg!("Issuer account: {}", issuer_account.key);

    if !issuer_account.is_signer {
        msg!("Certificate revocation requires issuer signature");
        return Err(ProgramError::MissingRequiredSignature);
    }

    if certificate_account.owner != program_id {
        msg!("Certificate account does not have the correct program id");
        return Err(ProgramError::IncorrectProgramId);
    }

    msg!("Attempting to deserialize certificate");
    let data = certificate_account.data.borrow();
    msg!("Account data length: {}", data.len());
    msg!("Account data (first 32 bytes): {:?}", &data[..32]);
    
    // Deserialize the certificate data - FIX: Use a mutable slice reference
    let mut certificate = match Certificate::deserialize(&mut &data[..]) {
        Ok(cert) => {
            msg!("Certificate deserialization successful");
            cert
        },
        Err(e) => {
            msg!("Certificate deserialization failed: {:?}", e);
            return Err(ProgramError::InvalidAccountData);
        }
    };

    msg!("Current certificate - id: {}, issuer: {}, status: {:?}", 
         certificate.id, certificate.issuer, certificate.status);

    if certificate.id != id {
        msg!("Certificate ID mismatch - expected: {}, got: {}", id, certificate.id);
        return Err(ProgramError::InvalidArgument);
    }

    // Verify that the issuer is the original certificate issuer
    if certificate.issuer != issuer_account.key.to_string() {
        msg!("Only the original issuer can revoke the certificate");
        return Err(ProgramError::InvalidArgument);
    }

    certificate.status = CertificateStatus::Revoked;
    msg!("Updating certificate status to Revoked");

    msg!("Attempting to serialize updated certificate");
    // Serialize the updated certificate data back to the account
    certificate.serialize(&mut *certificate_account.data.borrow_mut())?;
    msg!("Certificate serialization successful");

    msg!("Certificate revoked successfully!");
    Ok(())
}

// Handler for the VerifyCertificate instruction
pub fn verify_certificate(
    program_id: &Pubkey,
    accounts: &[AccountInfo],
    id: String,
) -> ProgramResult {
    msg!("Starting verify_certificate instruction");
    msg!("Input data - id: {}", id);

    let account_info_iter = &mut accounts.iter();

    // Get the account that stores the certificate
    let certificate_account = next_account_info(account_info_iter)?;
    msg!("Certificate account: {}", certificate_account.key);

    // Check if the certificate account is owned by our program
    if certificate_account.owner != program_id {
        msg!("Certificate account does not have the correct program id");
        return Err(ProgramError::IncorrectProgramId);
    }

    msg!("Attempting to deserialize certificate");
    let data = certificate_account.data.borrow();
    msg!("Account data length: {}", data.len());
    msg!("Account data (first 32 bytes): {:?}", &data[..32]);
    
    // Deserialize the certificate data - FIX: Use a mutable slice reference
    let certificate = match Certificate::deserialize(&mut &data[..]) {
        Ok(cert) => {
            msg!("Certificate deserialization successful");
            cert
        },
        Err(e) => {
            msg!("Certificate deserialization failed: {:?}", e);
            return Err(ProgramError::InvalidAccountData);
        }
    };

    msg!("Certificate data - id: {}, issuer: {}, status: {:?}", 
         certificate.id, certificate.issuer, certificate.status);

    if certificate.id != id {
        msg!("Certificate ID mismatch - expected: {}, got: {}", id, certificate.id);
        return Err(ProgramError::InvalidArgument);
    }

    let clock = Clock::get()?;
    let current_timestamp = clock.unix_timestamp;
    msg!("Current timestamp: {}", current_timestamp);

    match certificate.status {
        CertificateStatus::Valid => {
            if current_timestamp > certificate.expiry_date {
                msg!("Certificate has expired");
            } else {
                msg!("Certificate is valid");
            }
        }
        CertificateStatus::Revoked => {
            msg!("Certificate has been revoked");
        }
        CertificateStatus::Expired => {
            msg!("Certificate has expired");
        }
    }

    msg!("Certificate verification complete");
    Ok(())
}