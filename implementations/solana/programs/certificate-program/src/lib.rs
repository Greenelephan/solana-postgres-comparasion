use anchor_lang::prelude::*;

declare_id!("5AD6y3FCcS9HTFvfcswLrwiCMuPZ9hSLCRZzWXDvm5bw");

#[program]
pub mod certificate_program {
    use super::*;

    pub fn initialize(ctx: Context<Initialize>) -> Result<()> {
        msg!("Greetings from: {:?}", ctx.program_id);
        Ok(())
    }
}

#[derive(Accounts)]
pub struct Initialize {}
