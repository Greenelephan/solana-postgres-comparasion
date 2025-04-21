import {
  Connection,
  Keypair,
  PublicKey,
  SystemProgram,
  TransactionInstruction,
  sendAndConfirmTransaction,
  Transaction,
  LAMPORTS_PER_SOL,
  TransactionSignature,
  ComputeBudgetProgram,
} from '@solana/web3.js';
import * as borsh from 'borsh';

enum CertificateStatus {
  Valid = 0,
  Revoked = 1,
  Expired = 2,
}

class CertificateMetadata {
  degree: string;
  grade: string;

  constructor(props: { degree: string; grade: string }) {
    this.degree = props.degree;
    this.grade = props.grade;
  }
}

class IssueCertificateInstruction {
  id: string;
  issued_to: string;
  document_hash: string;
  expiry_date: bigint;
  metadata: CertificateMetadata;

  constructor(props: {
    id: string;
    issued_to: string;
    document_hash: string;
    expiry_date: number;
    metadata: { degree: string; grade: string };
  }) {
    this.id = props.id;
    this.issued_to = props.issued_to;
    this.document_hash = props.document_hash;
    this.expiry_date = BigInt(props.expiry_date);
    this.metadata = new CertificateMetadata(props.metadata);
  }
}

class RevokeCertificateInstruction {
  id: string;

  constructor(props: { id: string }) {
    this.id = props.id;
  }
}

class VerifyCertificateInstruction {
  id: string;

  constructor(props: { id: string }) {
    this.id = props.id;
  }
}

const certificateInstructionSchema = {
  CertificateMetadata: {
    kind: 'struct',
    fields: [
      ['degree', 'string'],
      ['grade', 'string'],
    ],
  },
  IssueCertificateInstruction: {
    kind: 'struct',
    fields: [
      ['id', 'string'],
      ['issued_to', 'string'],
      ['document_hash', 'string'],
      ['expiry_date', 'u64'],
      ['metadata', { kind: 'struct', fields: [['degree', 'string'], ['grade', 'string']] }],
    ],
  },
  RevokeCertificateInstruction: {
    kind: 'struct',
    fields: [['id', 'string']],
  },
  VerifyCertificateInstruction: {
    kind: 'struct',
    fields: [['id', 'string']],
  },
};

// Helper function to serialize instruction with instruction type byte
function serializeInstruction(instruction: any, instructionType: number, schema: any): Buffer {
  const serializedInstruction = borsh.serialize(schema, instruction);
  return Buffer.concat([Buffer.from([instructionType]), serializedInstruction]);
}

// Helper function to log and execute a transaction
async function executeTransaction(
  connection: Connection,
  transaction: Transaction,
  signers: Keypair[],
  operationName: string
): Promise<TransactionSignature> {
  console.log(`Executing ${operationName}...`);
  try {
    transaction.add(
      ComputeBudgetProgram.setComputeUnitLimit({
        units: 200000,
      })
    );

    const signature = await sendAndConfirmTransaction(connection, transaction, signers, {
      commitment: 'confirmed',
      skipPreflight: false,
    });
    console.log(`${operationName} successful!`);
    console.log(`Transaction signature: ${signature}`);
    return signature;
  } catch (err) {
    console.error(`Error during ${operationName}:`, err);
    throw err;
  }
}

class CertificateTest {
  connection: Connection;
  payer: Keypair;
  programId: PublicKey;
  certificateAccounts: Map<string, Keypair>;

  constructor(connection: Connection, payer: Keypair, programIdString: string) {
    this.connection = connection;
    this.payer = payer;
    this.programId = new PublicKey(programIdString);
    this.certificateAccounts = new Map();
  }

  async issueCertificate(
    certId: string,
    issuedTo: string,
    documentHash: string,
    expiryDate: number,
    metadata: { degree: string; grade: string }
  ): Promise<string> {
    const certificateKeypair = Keypair.generate();
    this.certificateAccounts.set(certId, certificateKeypair);

    const CERTIFICATE_SPACE = 1000;

    const createAccountIx = SystemProgram.createAccount({
      fromPubkey: this.payer.publicKey,
      newAccountPubkey: certificateKeypair.publicKey,
      lamports: await this.connection.getMinimumBalanceForRentExemption(CERTIFICATE_SPACE),
      space: CERTIFICATE_SPACE,
      programId: this.programId,
    });

    const issueCertificateIx = new IssueCertificateInstruction({
      id: certId,
      issued_to: issuedTo,
      document_hash: documentHash,
      expiry_date: expiryDate,
      metadata: metadata,
    });

    // Serialize the instruction
    const issueInstructionData = serializeInstruction(
      issueCertificateIx,
      0, // 0 = IssueCertificate instruction
      { IssueCertificateInstruction: certificateInstructionSchema.IssueCertificateInstruction }
    );

    const issueIx = new TransactionInstruction({
      keys: [
        { pubkey: certificateKeypair.publicKey, isSigner: false, isWritable: true },
        { pubkey: this.payer.publicKey, isSigner: true, isWritable: false },
      ],
      programId: this.programId,
      data: issueInstructionData,
    });

    const tx = new Transaction().add(createAccountIx, issueIx);
    return await executeTransaction(
      this.connection,
      tx,
      [this.payer, certificateKeypair],
      `Issuing certificate ${certId}`
    );
  }

  async revokeCertificate(certId: string): Promise<string> {
    const certificateKeypair = this.certificateAccounts.get(certId);
    if (!certificateKeypair) {
      throw new Error(`Certificate with id ${certId} not found`);
    }

    const revokeCertificateIx = new RevokeCertificateInstruction({ id: certId });

    // Serialize the instruction
    const revokeInstructionData = serializeInstruction(
      revokeCertificateIx,
      1, // 1 = RevokeCertificate instruction
      { RevokeCertificateInstruction: certificateInstructionSchema.RevokeCertificateInstruction }
    );

    // Create the transaction instruction
    const revokeIx = new TransactionInstruction({
      keys: [
        { pubkey: certificateKeypair.publicKey, isSigner: false, isWritable: true },
        { pubkey: this.payer.publicKey, isSigner: true, isWritable: false },
      ],
      programId: this.programId,
      data: revokeInstructionData,
    });

    const tx = new Transaction().add(revokeIx);
    return await executeTransaction(
      this.connection,
      tx,
      [this.payer],
      `Revoking certificate ${certId}`
    );
  }

  async verifyCertificate(certId: string): Promise<string> {
    const certificateKeypair = this.certificateAccounts.get(certId);
    if (!certificateKeypair) {
      throw new Error(`Certificate with id ${certId} not found`);
    }

    const verifyCertificateIx = new VerifyCertificateInstruction({ id: certId });

    // Serialize the instruction
    const verifyInstructionData = serializeInstruction(
      verifyCertificateIx,
      2, // 2 = VerifyCertificate instruction
      { VerifyCertificateInstruction: certificateInstructionSchema.VerifyCertificateInstruction }
    );

    const verifyIx = new TransactionInstruction({
      keys: [
        { pubkey: certificateKeypair.publicKey, isSigner: false, isWritable: false },
      ],
      programId: this.programId,
      data: verifyInstructionData,
    });

    const tx = new Transaction().add(verifyIx);
    return await executeTransaction(
      this.connection,
      tx,
      [this.payer],
      `Verifying certificate ${certId}`
    );
  }

  async attemptUnauthorizedRevoke(certId: string): Promise<void> {
    const certificateKeypair = this.certificateAccounts.get(certId);
    if (!certificateKeypair) {
      throw new Error(`Certificate with id ${certId} not found`);
    }

    const unauthorizedUser = Keypair.generate();

    const airdropSignature = await this.connection.requestAirdrop(
      unauthorizedUser.publicKey,
      LAMPORTS_PER_SOL
    );
    await this.connection.confirmTransaction(airdropSignature);
    console.log(`Funded unauthorized user with 1 SOL`);

    const revokeCertificateIx = new RevokeCertificateInstruction({ id: certId });

    // Serialize the instruction
    const revokeInstructionData = serializeInstruction(
      revokeCertificateIx,
      1, // 1 = RevokeCertificate instruction
      { RevokeCertificateInstruction: certificateInstructionSchema.RevokeCertificateInstruction }
    );

    const revokeIx = new TransactionInstruction({
      keys: [
        { pubkey: certificateKeypair.publicKey, isSigner: false, isWritable: true },
        { pubkey: unauthorizedUser.publicKey, isSigner: true, isWritable: false }, // Using unauthorized user
      ],
      programId: this.programId,
      data: revokeInstructionData,
    });

    // this should fail
    const tx = new Transaction().add(revokeIx);
    try {
      await executeTransaction(
        this.connection,
        tx,
        [unauthorizedUser],
        `Unauthorized revocation attempt for certificate ${certId}`
      );
      console.error("❌ Security test failed: Unauthorized revocation succeeded when it should have failed!");
    } catch (err) {
      console.log("✅ Security test passed: Unauthorized revocation was correctly rejected");
    }
  }

  // Performance test: measure operation time
  async performanceTest(operations: number): Promise<void> {
    console.log(`\n--- Performance Test: ${operations} operations ---`);

    const startTime = Date.now();

    // Issue certificates in bulk
    for (let i = 0; i < operations; i++) {
      const certId = `perf-cert-${i}`;
      try {
        await this.issueCertificate(
          certId,
          `Student-${i}`,
          `document-hash-${i}`,
          Math.floor(Date.now() / 1000) + 365 * 24 * 60 * 60, // 1 year from now
          { degree: "Performance Testing", grade: "A" }
        );
      } catch (err) {
        console.error(`Failed at operation ${i}:`, err);
        break;
      }
    }

    const endTime = Date.now();
    const totalTime = (endTime - startTime) / 1000; // in seconds

    console.log(`Performance test completed in ${totalTime} seconds`);
    console.log(`Average time per operation: ${totalTime / operations} seconds`);
    console.log(`Operations per second: ${operations / totalTime}`);
  }
}

// Main function
async function main() {
  const connection = new Connection('http://localhost:8899', 'confirmed');

  const payer = Keypair.generate();

  console.log('Requesting airdrop for payer...');
  const airdropSignature = await connection.requestAirdrop(
    payer.publicKey,
    10 * LAMPORTS_PER_SOL // 10 SOL
  );
  await connection.confirmTransaction(airdropSignature);
  console.log('Airdrop confirmed. Payer funded with 10 SOL');

  const PROGRAM_ID = 'B5TQ6QXuA8Xmwc5jbhVZ5ZYssSxtiYgnqPLBF5MEk9HS';

  const certTest = new CertificateTest(connection, payer, PROGRAM_ID);

  // Test 1: Basic certificate lifecycle
  console.log("\n=== Test 1: Basic Certificate Lifecycle ===");
  try {
    // Issue a certificate
    const certId = 'cert-123456';
    await certTest.issueCertificate(
      certId,
      'John Doe',
      'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      Math.floor(Date.now() / 1000) + 5 * 365 * 24 * 60 * 60, // 5 years from now
      { degree: 'Computer Science', grade: 'A' }
    );

    // Verify the certificate
    await certTest.verifyCertificate(certId);

    // Revoke the certificate
    await certTest.revokeCertificate(certId);

    // Verify again (should show as revoked)
    await certTest.verifyCertificate(certId);

    console.log("✅ Test 1 completed successfully");
  } catch (err) {
    console.error("❌ Test 1 failed:", err);
  }

  // Test 2: Security test - access control
  console.log("\n=== Test 2: Security Test - Access Control ===");
  try {
    // Issue a certificate
    const certId = 'cert-security';
    await certTest.issueCertificate(
      certId,
      'Jane Smith',
      'a1b2c3d4e5f6g7h8i9j0k1l2m3n4o5p6q7r8s9t0u1v2w3x4y5z6a7b8c9d0e1f2',
      Math.floor(Date.now() / 1000) + 365 * 24 * 60 * 60, // 1 year from now
      { degree: 'Cybersecurity', grade: 'A+' }
    );

    // Attempt unauthorized revocation
    await certTest.attemptUnauthorizedRevoke(certId);

    console.log("✅ Test 2 completed successfully");
  } catch (err) {
    console.error("❌ Test 2 failed:", err);
  }

  // Test 3: Performance test (small scale)
  console.log("\n=== Test 3: Performance Test (Small Scale) ===");
  try {
    await certTest.performanceTest(5);
    console.log("✅ Test 3 completed successfully");
  } catch (err) {
    console.error("❌ Test 3 failed:", err);
  }

  console.log("\n=== All tests completed ===");
}

main().then(
  () => process.exit(0),
  (err) => {
    console.error("Fatal error:", err);
    process.exit(1);
  }
);
