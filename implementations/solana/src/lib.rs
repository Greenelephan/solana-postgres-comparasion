use borsh::{BorshDeserialize, BorshSerialize};
use solana_program::{
    account_info::{next_account_info, AccountInfo},
    entrypoint,
    entrypoint::ProgramResult,
    msg,
    program_error::ProgramError,
    pubkey::Pubkey,
    sysvar::{clock::Clock, Sysvar},
};
use std::str::FromStr;

entrypoint!(process_instruction);

#[derive(BorshSerialize, BorshDeserialize, Debug, PartialEq, Clone)]
pub enum CertificateStatus {
    Valid,
    Revoked,
    Expired,
}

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

#[derive(BorshSerialize, BorshDeserialize, Debug)]
pub enum CertificateInstruction {
    IssueCertificate {
        id: String,
        issued_to: String,
        document_hash: String,
        expiry_date: i64,
        metadata: CertificateMetadata,
    },
    RevokeCertificate {
        id: String,
    },
    VerifyCertificate {
        id: String,
    },
}

// Program entrypoint implementation
pub fn process_instruction(
    program_id: &Pubkey,
    accounts: &[AccountInfo],
    instruction_data: &[u8],
) -> ProgramResult {
    // Deserialize the instruction data
    let instruction = CertificateInstruction::try_from_slice(instruction_data)
        .map_err(|_| ProgramError::InvalidInstructionData)?;

    // Route to the appropriate instruction handler
    match instruction {
        CertificateInstruction::IssueCertificate {
            id,
            issued_to,
            document_hash,
            expiry_date,
            metadata,
        } => {
            issue_certificate(program_id, accounts, id, issued_to, document_hash, expiry_date, metadata)
        }
        CertificateInstruction::RevokeCertificate { id } => {
            revoke_certificate(program_id, accounts, id)
        }
        CertificateInstruction::VerifyCertificate { id } => {
            verify_certificate(program_id, accounts, id)
        }
    }
}

// Handler for the IssueCertificate instruction
fn issue_certificate(
    program_id: &Pubkey,
    accounts: &[AccountInfo],
    id: String,
    issued_to: String,
    document_hash: String,
    expiry_date: i64,
    metadata: CertificateMetadata,
) -> ProgramResult {
    let account_info_iter = &mut accounts.iter();

    // Get the account that will store the certificate
    let certificate_account = next_account_info(account_info_iter)?;
    // Get the issuer account (must be the signer)
    let issuer_account = next_account_info(account_info_iter)?;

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

    // Serialize the certificate data to the account
    certificate.serialize(&mut *certificate_account.data.borrow_mut())?;

    msg!("Certificate issued successfully!");
    Ok(())
}

// Handler for the RevokeCertificate instruction
fn revoke_certificate(
    program_id: &Pubkey,
    accounts: &[AccountInfo],
    id: String,
) -> ProgramResult {
    let account_info_iter = &mut accounts.iter();

    // Get the account that stores the certificate
    let certificate_account = next_account_info(account_info_iter)?;
    // Get the issuer account (must be the signer)
    let issuer_account = next_account_info(account_info_iter)?;

    if !issuer_account.is_signer {
        msg!("Certificate revocation requires issuer signature");
        return Err(ProgramError::MissingRequiredSignature);
    }

    if certificate_account.owner != program_id {
        msg!("Certificate account does not have the correct program id");
        return Err(ProgramError::IncorrectProgramId);
    }

    // Deserialize the certificate data
    let mut certificate = Certificate::try_from_slice(&certificate_account.data.borrow())?;

    if certificate.id != id {
        msg!("Certificate ID mismatch");
        return Err(ProgramError::InvalidArgument);
    }

    // Verify that the issuer is the original certificate issuer
    if certificate.issuer != issuer_account.key.to_string() {
        msg!("Only the original issuer can revoke the certificate");
        return Err(ProgramError::InvalidArgument);
    }

    certificate.status = CertificateStatus::Revoked;

    // Serialize the updated certificate data back to the account
    certificate.serialize(&mut *certificate_account.data.borrow_mut())?;

    msg!("Certificate revoked successfully!");
    Ok(())
}

// Handler for the VerifyCertificate instruction
fn verify_certificate(
    program_id: &Pubkey,
    accounts: &[AccountInfo],
    id: String,
) -> ProgramResult {
    let account_info_iter = &mut accounts.iter();

    // Get the account that stores the certificate
    let certificate_account = next_account_info(account_info_iter)?;

    // Check if the certificate account is owned by our program
    if certificate_account.owner != program_id {
        msg!("Certificate account does not have the correct program id");
        return Err(ProgramError::IncorrectProgramId);
    }

    // Deserialize the certificate data
    let certificate = Certificate::try_from_slice(&certificate_account.data.borrow())?;

    if certificate.id != id {
        msg!("Certificate ID mismatch");
        return Err(ProgramError::InvalidArgument);
    }

    let clock = Clock::get()?;
    let current_timestamp = clock.unix_timestamp;

    match certificate.status {
        CertificateStatus::Valid => {
            if current_timestamp > certificate.expiry_date {
                msg!("Certificate has expired");
                // The status here will not be updated, because this is just a view operation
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

    msg!("Certificate ID: {}", certificate.id);
    msg!("Issued to: {}", certificate.issued_to);
    msg!("Issuer: {}", certificate.issuer);
    msg!("Document hash: {}", certificate.document_hash);
    msg!("Issue date: {}", certificate.issue_date);
    msg!("Expiry date: {}", certificate.expiry_date);

    Ok(())
}
