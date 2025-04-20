use anchor_lang::prelude::*;

declare_id!("3SoLhM2AtQdAfs4PT4UrJ4ZaNqZFjKWY3VozAXWATVdZ");

#[program]
pub mod certificate_program {
    use super::*;

    pub fn initialize(ctx: Context<Initialize>) -> Result<()> {
        Ok(())
    }

    pub fn issue_certificate(
        ctx: Context<IssueCertificate>,
        cert_id: String,
        issued_to: String,
        document_hash: String,
        expiry_date: i64,
        signature: Vec<u8>,
        metadata: String,
    ) -> Result<()> {
        let certificate = &mut ctx.accounts.certificate;
        let issuer = &ctx.accounts.issuer;

        certificate.id = cert_id;
        certificate.issuer = *issuer.key;
        certificate.issued_to = issued_to;
        certificate.document_hash = document_hash;
        certificate.issue_date = Clock::get()?.unix_timestamp;
        certificate.expiry_date = expiry_date;
        certificate.signature = signature;
        certificate.status = "valid".to_string();
        certificate.metadata = metadata;

        Ok(())
    }

    pub fn revoke_certificate(ctx: Context<RevokeCertificate>) -> Result<()> {
        let certificate = &mut ctx.accounts.certificate;

        // Check, that sender is issuer
        require!(
            certificate.issuer == *ctx.accounts.issuer.key,
            CertificateError::NotIssuer
        );

        certificate.status = "revoked".to_string();

        Ok(())
    }

    pub fn verify_certificate(ctx: Context<VerifyCertificate>) -> Result<bool> {
        let certificate = &ctx.accounts.certificate;

        // Validity check
        let is_valid = certificate.status == "valid" &&
                       (certificate.expiry_date == 0 ||
                        certificate.expiry_date > Clock::get()?.unix_timestamp);

        Ok(is_valid)
    }
}

#[derive(Accounts)]
pub struct Initialize {}

#[derive(Accounts)]
pub struct IssueCertificate<'info> {
    #[account(init, payer = issuer, space = 8 + 500)]
    pub certificate: Account<'info, Certificate>,
    #[account(mut)]
    pub issuer: Signer<'info>,
    pub system_program: Program<'info, System>,
}

#[derive(Accounts)]
pub struct RevokeCertificate<'info> {
    #[account(mut)]
    pub certificate: Account<'info, Certificate>,
    pub issuer: Signer<'info>,
}

#[derive(Accounts)]
pub struct VerifyCertificate<'info> {
    pub certificate: Account<'info, Certificate>,
}

#[account]
pub struct Certificate {
    pub id: String,
    pub issuer: Pubkey,
    pub issued_to: String,
    pub document_hash: String,
    pub issue_date: i64,
    pub expiry_date: i64,
    pub signature: Vec<u8>,
    pub status: String,
    pub metadata: String,
}

#[error_code]
pub enum CertificateError {
    #[msg("Only the issuer can revoke this certificate")]
    NotIssuer,
}
