import {
  Connection,
  Keypair,
  PublicKey,
  SystemProgram,
  TransactionInstruction,
  sendAndConfirmTransaction,
  Transaction,
} from '@solana/web3.js';
import fs from 'fs';
import path from 'path';
import * as borsh from 'borsh';

enum CertificateStatus {
  Valid,
  Revoked,
  Expired,
}

class CertificateMetadata {
    degree: string;
    grade: string;

    constructor(degree: string, grade: string) {
        this.degree = degree;
        this.grade = grade;
    }
}

const CertificateMetadataSchema = new Map([
  [
    CertificateMetadata,
    {
      kind: 'struct',
      fields: [
        ['degree', 'string'],
        ['grade', 'string'],
      ],
    },
  ],
]);

class IssueCertificateInstruction {
    id: string;
    issued_to: string;
    document_hash: string;
    expiry_date: number;
    metadata: CertificateMetadata;

    constructor(
        id: string,
        issued_to: string,
        document_hash: string,
        expiry_date: number,
        metadata: CertificateMetadata
    ) {
        this.id = id;
        this.issued_to = issued_to;
        this.document_hash = document_hash;
        this.expiry_date = expiry_date;
        this.metadata = metadata;
    }
}

class RevokeCertificateInstruction {
  id: string;

  constructor(id: string) {
    this.id = id;
  }
}

class VerifyCertificateInstruction {
  id: string;

  constructor(id: string) {
    this.id = id;
  }
}

const IssueCertificateSchema = new Map([
  [
    IssueCertificateInstruction,
    {
      kind: 'struct',
      fields: [
        ['id', 'string'],
        ['issued_to', 'string'],
        ['document_hash', 'string'],
        ['expiry_date', 'u64'],
        ['metadata', CertificateMetadata],
      ],
    },
  ],
  ...CertificateMetadataSchema,
]);

const RevokeCertificateSchema = new Map([
  [
    RevokeCertificateInstruction,
    {
      kind: 'struct',
      fields: [['id', 'string']],
    },
  ],
]);

const VerifyCertificateSchema = new Map([
  [
    VerifyCertificateInstruction,
    {
      kind: 'struct',
      fields: [['id', 'string']],
    },
  ],
]);

// Main function to run the client
async function main() {
  // Connection to the cluster
  const connection = new Connection('http://localhost:8899', 'confirmed');

  // Generate keypair for the payer
  const payer = Keypair.generate();

  // Fund the payer's account
  console.log('Requesting airdrop for payer...');
  const airdropSignature = await connection.requestAirdrop(
    payer.publicKey,
    1000000000 // 1 SOL
  );
  await connection.confirmTransaction(airdropSignature);
  console.log('Airdrop confirmed.');

  // Path to the program ID (can be generated from the compiled program)
  let programId: PublicKey;
  try {
    const PROGRAM_ID = 'HNFcECHf93UoXHKkSyDDmYeTcuT1x1CrZ3qV9kBKV9oF'; // Replace with your actual program ID
    programId = new PublicKey(PROGRAM_ID);
  } catch (err) {
    console.error('Failed to create program ID from file:', err);
    return;
  }

  // Generate a new keypair for the certificate account
  const certificateKeypair = Keypair.generate();
  const certificateAccountPubkey = certificateKeypair.publicKey;

  // Calculate the space required for the certificate account
  // This is an estimation; adjust based on your actual certificate size
  const CERTIFICATE_SPACE = 1000;

  // Create the certificate account
  const createAccountInstruction = SystemProgram.createAccount({
    fromPubkey: payer.publicKey,
    newAccountPubkey: certificateAccountPubkey,
    lamports: await connection.getMinimumBalanceForRentExemption(
      CERTIFICATE_SPACE
    ),
    space: CERTIFICATE_SPACE,
    programId: programId,
  });

  // Issue a new certificate
  const metadata = new CertificateMetadata('Computer Science', 'A');

  const issueCertificateInstruction = new IssueCertificateInstruction(
    'cert-123456',
    'John Doe',
    'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    Math.floor(Date.now() / 1000) + 5 * 365 * 24 * 60 * 60, // 5 years from now
    metadata
  );

  // Serialize the instruction data
  const issueBuffer = borsh.serialize(
    IssueCertificateSchema,
    issueCertificateInstruction
  );

  // Create a Buffer with a leading zero byte for the instruction type
  const issueInstructionData = Buffer.concat([
    Buffer.from([0]), // 0 = IssueCertificate instruction
    Buffer.from(issueBuffer),
  ]);

  // Create the instruction for issuing a certificate
  const issueInstruction = new TransactionInstruction({
    keys: [
      { pubkey: certificateAccountPubkey, isSigner: false, isWritable: true },
      { pubkey: payer.publicKey, isSigner: true, isWritable: false },
    ],
    programId: programId,
    data: issueInstructionData,
  });

  // Send transaction to issue certificate
  try {
    const tx = new Transaction().add(createAccountInstruction, issueInstruction);
    const signature = await sendAndConfirmTransaction(connection, tx, [
      payer,
      certificateKeypair,
    ]);
    console.log('Certificate issued successfully!');
    console.log('Transaction signature:', signature);
  } catch (err) {
    console.error('Error issuing certificate:', err);
  }

  // Wait a bit before verifying
  await new Promise((resolve) => setTimeout(resolve, 2000));

  // Verify the certificate
  const verifyCertificateInstruction = new VerifyCertificateInstruction(
    'cert-123456'
  );

  // Serialize the verify instruction data
  const verifyBuffer = borsh.serialize(
    VerifyCertificateSchema,
    verifyCertificateInstruction
  );

  // Create a Buffer with a leading 2 byte for the instruction type
  const verifyInstructionData = Buffer.concat([
    Buffer.from([2]), // 2 = VerifyCertificate instruction
    Buffer.from(verifyBuffer),
  ]);

  // Create the instruction for verifying a certificate
  const verifyInstruction = new TransactionInstruction({
    keys: [
      { pubkey: certificateAccountPubkey, isSigner: false, isWritable: false },
    ],
    programId: programId,
    data: verifyInstructionData,
  });

  // Send transaction to verify certificate
  try {
    const tx = new Transaction().add(verifyInstruction);
    const signature = await sendAndConfirmTransaction(connection, tx, [payer]);
    console.log('Certificate verified successfully!');
    console.log('Transaction signature:', signature);
  } catch (err) {
    console.error('Error verifying certificate:', err);
  }

  // Wait a bit before revoking
  await new Promise((resolve) => setTimeout(resolve, 2000));

  // Revoke the certificate
  const revokeCertificateInstruction = new RevokeCertificateInstruction(
    'cert-123456'
  );

  // Serialize the revoke instruction data
  const revokeBuffer = borsh.serialize(
    RevokeCertificateSchema,
    revokeCertificateInstruction
  );

  // Create a Buffer with a leading 1 byte for the instruction type
  const revokeInstructionData = Buffer.concat([
    Buffer.from([1]), // 1 = RevokeCertificate instruction
    Buffer.from(revokeBuffer),
  ]);

  // Create the instruction for revoking a certificate
  const revokeInstruction = new TransactionInstruction({
    keys: [
      { pubkey: certificateAccountPubkey, isSigner: false, isWritable: true },
      { pubkey: payer.publicKey, isSigner: true, isWritable: false },
    ],
    programId: programId,
    data: revokeInstructionData,
  });

  // Send transaction to revoke certificate
  try {
    const tx = new Transaction().add(revokeInstruction);
    const signature = await sendAndConfirmTransaction(connection, tx, [payer]);
    console.log('Certificate revoked successfully!');
    console.log('Transaction signature:', signature);
  } catch (err) {
    console.error('Error revoking certificate:', err);
  }

  // Wait a bit before verifying again
  await new Promise((resolve) => setTimeout(resolve, 2000));

  // Verify the certificate again (should show as revoked)
  try {
    const tx = new Transaction().add(verifyInstruction);
    const signature = await sendAndConfirmTransaction(connection, tx, [payer]);
    console.log('Certificate verified (should be revoked)!');
    console.log('Transaction signature:', signature);
  } catch (err) {
    console.error('Error verifying certificate:', err);
  }
}

// Run the main function
main().then(
  () => process.exit(),
  (err) => {
    console.error(err);
    process.exit(-1);
  }
);
