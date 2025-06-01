use borsh::{BorshDeserialize, BorshSerialize};
use solana_program::{
    account_info::AccountInfo,
    entrypoint,
    entrypoint::ProgramResult,
    program_error::ProgramError,
    pubkey::Pubkey,
    msg,
};
use crate::state::CertificateMetadata;
use crate::instructions::cert_instructions::*;

entrypoint!(process_instruction);

#[derive(BorshSerialize, BorshDeserialize, Debug)]
pub enum CertificateInstruction {
    /// Initialize the authority account
    /// Accounts expected:
    /// 0. `[writable]` Authority account
    /// 1. `[signer]` Super admin
    InitializeAuthority,
    
    /// Add an authorized issuer
    /// Accounts expected:
    /// 0. `[writable]` Authority account  
    /// 1. `[signer]` Super admin
    AddAuthorizedIssuer {
        new_issuer: Pubkey,
    },
    
    /// Issue a new certificate
    /// Accounts expected:
    /// 0. `[writable]` Certificate account
    /// 1. `[signer]` Issuer account
    /// 2. `[]` Authority account
    /// 3. `[]` Clock sysvar
    IssueCertificate {
        id: String,
        issued_to: String,
        document_hash: String,
        expiry_date: i64,
        metadata: CertificateMetadata,
    },
    
    /// Revoke an existing certificate
    /// Accounts expected:
    /// 0. `[writable]` Certificate account
    /// 1. `[signer]` Original issuer account
    /// 2. `[]` Clock sysvar
    RevokeCertificate {
        id: String,
    },
    
    /// Verify a certificate
    /// Accounts expected:
    /// 0. `[]` Certificate account
    /// 1. `[]` Clock sysvar
    VerifyCertificate {
        id: String,
    },
}

pub fn process_instruction(
    program_id: &Pubkey,
    accounts: &[AccountInfo],
    instruction_data: &[u8],
) -> ProgramResult {
    msg!("Certificate Program - Processing instruction");
    
    // Validate instruction data is not empty
    if instruction_data.is_empty() {
        msg!("Instruction data is empty");
        return Err(ProgramError::InvalidInstructionData);
    }
    
    // Deserialize with error handling
    let instruction = CertificateInstruction::try_from_slice(instruction_data)
        .map_err(|e| {
            msg!("Failed to deserialize instruction: {:?}", e);
            ProgramError::InvalidInstructionData
        })?;
    
    msg!("Processing instruction: {:?}", instruction);
    
    // Route to appropriate handler with validation
    match instruction {
        CertificateInstruction::InitializeAuthority => {
            msg!("Routing to initialize_authority");
            initialize_authority(program_id, accounts)
        }
        
        CertificateInstruction::AddAuthorizedIssuer { new_issuer } => {
            msg!("Routing to add_authorized_issuer");
            add_authorized_issuer(program_id, accounts, new_issuer)
        }
        
        CertificateInstruction::IssueCertificate {
            id,
            issued_to,
            document_hash,
            expiry_date,
            metadata,
        } => {
            msg!("Routing to issue_certificate");
            // Additional validation for account count
            if accounts.len() < 4 {
                msg!("Insufficient accounts provided");
                return Err(ProgramError::NotEnoughAccountKeys);
            }
            issue_certificate(program_id, accounts, id, issued_to, document_hash, expiry_date, metadata)
        }
        
        CertificateInstruction::RevokeCertificate { id } => {
            msg!("Routing to revoke_certificate");
            if accounts.len() < 3 {
                msg!("Insufficient accounts provided");
                return Err(ProgramError::NotEnoughAccountKeys);
            }
            revoke_certificate(program_id, accounts, id)
        }
        
        CertificateInstruction::VerifyCertificate { id } => {
            msg!("Routing to verify_certificate");
            if accounts.len() < 2 {
                msg!("Insufficient accounts provided");
                return Err(ProgramError::NotEnoughAccountKeys);
            }
            verify_certificate(program_id, accounts, id)
        }
    }
}