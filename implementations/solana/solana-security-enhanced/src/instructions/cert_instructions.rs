use borsh::{BorshDeserialize, BorshSerialize};
use solana_program::{
    account_info::{next_account_info, AccountInfo},
    entrypoint::ProgramResult,
    msg,
    program_error::ProgramError,
    pubkey::Pubkey,
    sysvar::{clock::Clock, Sysvar},
};
use crate::state::{CertificateMetadata, Certificate, CertificateStatus, AuthorityState, MAX_STRING_LENGTH};
use crate::error::CertificateError;
use crate::validation::*;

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
    msg!("Starting issue_certificate instruction - Security Enhanced");
    
    validate_certificate_id(&id)?;
    validate_string_length(&issued_to, MAX_STRING_LENGTH, "issued_to")?;
    validate_document_hash(&document_hash)?;
    validate_metadata(&metadata)?;
    
    let account_info_iter = &mut accounts.iter();

    let certificate_account = next_account_info(account_info_iter)?;
    let issuer_account = next_account_info(account_info_iter)?;
    let authority_account = next_account_info(account_info_iter)?;
    let clock_sysvar = next_account_info(account_info_iter)?;

    if !issuer_account.is_signer {
        msg!("Missing required signature from issuer");
        return Err(ProgramError::MissingRequiredSignature);
    }

    if certificate_account.owner != program_id {
        msg!("Invalid program owner for certificate account");
        return Err(ProgramError::IncorrectProgramId);
    }

    let authority_data = authority_account.try_borrow_data()?;
    let authority_state = AuthorityState::deserialize(&mut &authority_data[..])?;
    
    if !authority_state.is_initialized {
        msg!("Authority not initialized");
        return Err(CertificateError::AuthorityNotInitialized.into());
    }

    let is_authorized = authority_state.super_admin == *issuer_account.key ||
        authority_state.authorized_issuers.contains(issuer_account.key);
    
    if !is_authorized {
        msg!("Issuer {} is not authorized", issuer_account.key);
        return Err(CertificateError::UnauthorizedIssuer.into());
    }

    let clock = Clock::from_account_info(clock_sysvar)?;
    let current_timestamp = clock.unix_timestamp;
    
    validate_timestamps(current_timestamp, expiry_date, current_timestamp)?;

    let cert_data = certificate_account.try_borrow_data()?;
    if cert_data.len() > 0 && cert_data[0] != 0 {
        drop(cert_data);
        
        let existing_cert_data = certificate_account.try_borrow_data()?;
        if let Ok(existing_cert) = Certificate::deserialize(&mut &existing_cert_data[..]) {
            if existing_cert.id == id {
                msg!("Certificate with ID {} already exists", id);
                return Err(CertificateError::CertificateAlreadyExists.into());
            }
        }
        drop(existing_cert_data);
    } else {
        drop(cert_data);
    }

    let certificate = Certificate {
        id,
        issuer: *issuer_account.key,
        issued_to,
        document_hash,
        issue_date: current_timestamp,
        expiry_date,
        status: CertificateStatus::Valid,
        metadata,
        version: 1,
        revocation_timestamp: None,
    };

    msg!("Serializing certificate to account");
    certificate.serialize(&mut *certificate_account.try_borrow_mut_data()?)?;
    
    msg!("Certificate issued: ID={}, Issuer={}, IssuedTo={}, Hash={}", 
         certificate.id, certificate.issuer, certificate.issued_to, certificate.document_hash);

    Ok(())
}

// Handler for the RevokeCertificate instruction
pub fn revoke_certificate(
    program_id: &Pubkey,
    accounts: &[AccountInfo],
    id: String,
) -> ProgramResult {
    msg!("Starting revoke_certificate instruction - Security Enhanced");
    
    validate_certificate_id(&id)?;

    let account_info_iter = &mut accounts.iter();

    let certificate_account = next_account_info(account_info_iter)?;
    let issuer_account = next_account_info(account_info_iter)?;
    let clock_sysvar = next_account_info(account_info_iter)?;

    if !issuer_account.is_signer {
        msg!("Missing required signature from issuer");
        return Err(ProgramError::MissingRequiredSignature);
    }

    if certificate_account.owner != program_id {
        msg!("Invalid program owner for certificate account");
        return Err(ProgramError::IncorrectProgramId);
    }

    let mut certificate = {
        let data = certificate_account.try_borrow_data()?;
        Certificate::deserialize(&mut &data[..])
            .map_err(|_| CertificateError::CertificateNotFound)?
    };

    if certificate.id != id {
        msg!("Certificate ID mismatch");
        return Err(CertificateError::CertificateNotFound.into());
    }

    if certificate.issuer != *issuer_account.key {
        msg!("Only the original issuer can revoke the certificate");
        return Err(CertificateError::UnauthorizedIssuer.into());
    }

    if certificate.status == CertificateStatus::Revoked {
        msg!("Certificate is already revoked");
        return Err(CertificateError::CertificateAlreadyRevoked.into());
    }

    let clock = Clock::from_account_info(clock_sysvar)?;
    
    certificate.status = CertificateStatus::Revoked;
    certificate.revocation_timestamp = Some(clock.unix_timestamp);
    
    certificate.serialize(&mut *certificate_account.try_borrow_mut_data()?)?;
    
    msg!("Certificate revoked: ID={}, RevokedBy={}, Timestamp={}", 
         certificate.id, issuer_account.key, clock.unix_timestamp);

    Ok(())
}

// Handler for the VerifyCertificate instruction
pub fn verify_certificate(
    program_id: &Pubkey,
    accounts: &[AccountInfo],
    id: String,
) -> ProgramResult {
    msg!("Starting verify_certificate instruction - Security Enhanced");
    
    validate_certificate_id(&id)?;

    let account_info_iter = &mut accounts.iter();

    let certificate_account = next_account_info(account_info_iter)?;
    let clock_sysvar = next_account_info(account_info_iter)?;

    if certificate_account.owner != program_id {
        msg!("Invalid program owner for certificate account");
        return Err(ProgramError::IncorrectProgramId);
    }

    let certificate = {
        let data = certificate_account.try_borrow_data()?;
        Certificate::deserialize(&mut &data[..])
            .map_err(|_| CertificateError::CertificateNotFound)?
    };

    if certificate.id != id {
        msg!("Certificate ID mismatch");
        return Err(CertificateError::CertificateNotFound.into());
    }

    let clock = Clock::from_account_info(clock_sysvar)?;
    let current_timestamp = clock.unix_timestamp;

    let verification_result = match certificate.status {
        CertificateStatus::Valid => {
            if current_timestamp > certificate.expiry_date {
                "EXPIRED - Certificate validity period has ended"
            } else {
                "VALID - Certificate is active and not expired"
            }
        }
        CertificateStatus::Revoked => {
            if let Some(revocation_time) = certificate.revocation_timestamp {
                msg!("Certificate was revoked at timestamp: {}", revocation_time);
            }
            "REVOKED - Certificate has been revoked by issuer"
        }
        CertificateStatus::Expired => "EXPIRED - Certificate has been marked as expired"
    };

    msg!("Certificate verification complete:");
    msg!("  ID: {}", certificate.id);
    msg!("  Issuer: {}", certificate.issuer);
    msg!("  Issued To: {}", certificate.issued_to);
    msg!("  Status: {}", verification_result);
    msg!("  Issue Date: {}", certificate.issue_date);
    msg!("  Expiry Date: {}", certificate.expiry_date);
    msg!("  Document Hash: {}", certificate.document_hash);

    Ok(())
}

// New instruction for authority management
pub fn initialize_authority(
    program_id: &Pubkey,
    accounts: &[AccountInfo],
) -> ProgramResult {
    msg!("Starting initialize_authority instruction");
    
    let account_info_iter = &mut accounts.iter();
    
    let authority_account = next_account_info(account_info_iter)?;
    let super_admin = next_account_info(account_info_iter)?;
    
    if !super_admin.is_signer {
        return Err(ProgramError::MissingRequiredSignature);
    }
    
    if authority_account.owner != program_id {
        return Err(ProgramError::IncorrectProgramId);
    }
    
    let authority_state = AuthorityState {
        super_admin: *super_admin.key,
        authorized_issuers: vec![*super_admin.key],
        max_issuers: AuthorityState::MAX_AUTHORIZED_ISSUERS,
        is_initialized: true,
    };
    
    authority_state.serialize(&mut *authority_account.try_borrow_mut_data()?)?;
    
    msg!("Authority initialized with super admin: {}", super_admin.key);
    
    Ok(())
}

pub fn add_authorized_issuer(
    program_id: &Pubkey,
    accounts: &[AccountInfo],
    new_issuer: Pubkey,
) -> ProgramResult {
    msg!("Starting add_authorized_issuer instruction");
    
    let account_info_iter = &mut accounts.iter();
    
    let authority_account = next_account_info(account_info_iter)?;
    let super_admin = next_account_info(account_info_iter)?;
    
    if !super_admin.is_signer {
        return Err(ProgramError::MissingRequiredSignature);
    }
    
    if authority_account.owner != program_id {
        return Err(ProgramError::IncorrectProgramId);
    }
    
    let mut authority_state = {
        let data = authority_account.try_borrow_data()?;
        AuthorityState::deserialize(&mut &data[..])?
    };
    
    if authority_state.super_admin != *super_admin.key {
        msg!("Only super admin can add issuers");
        return Err(CertificateError::UnauthorizedIssuer.into());
    }
    
    if authority_state.authorized_issuers.len() >= authority_state.max_issuers as usize {
        return Err(CertificateError::MaxIssuersReached.into());
    }
    
    if !authority_state.authorized_issuers.contains(&new_issuer) {
        authority_state.authorized_issuers.push(new_issuer);
        authority_state.serialize(&mut *authority_account.try_borrow_mut_data()?)?;
        msg!("Added authorized issuer: {}", new_issuer);
    }
    
    Ok(())
}