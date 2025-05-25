use borsh::{BorshDeserialize, BorshSerialize};
use solana_program::{
    account_info::AccountInfo,
    entrypoint,
    entrypoint::ProgramResult,
    program_error::ProgramError,
    pubkey::Pubkey
};
use crate::state::CertificateMetadata;
use crate::instructions::cert_instructions::*;

entrypoint!(process_instruction);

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
