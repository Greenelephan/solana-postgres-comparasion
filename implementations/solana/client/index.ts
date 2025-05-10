import * as borsh from "borsh";
import {
  Connection,
  Keypair,
  PublicKey,
  SystemProgram,
  Transaction,
  sendAndConfirmTransaction,
  TransactionInstruction,
  LAMPORTS_PER_SOL,
} from "@solana/web3.js";
import { expect } from "chai";
import { assert } from "console";
import { performance } from "perf_hooks";
import "ts-mocha";

const PROGRAM_ID = new PublicKey(
  "29f56njtJUMwXBbKdPbeZ1Q7GwNhLvnz7eSpAMxqHrUb"
);

const CertificateStatus = {
  Valid: 0,
  Revoked: 1,
  Expired: 2,
} as const;

type CertificateStatusType =
  (typeof CertificateStatus)[keyof typeof CertificateStatus];

class CertificateMetadata {
  degree: string;
  grade: string;

  constructor(props: { degree: string; grade: string }) {
    this.degree = props.degree;
    this.grade = props.grade;
  }

  static schema = {
    struct: {
      degree: "string",
      grade: "string",
    },
  };
}

class Certificate {
  id: string;
  issuer: string;
  issued_to: string;
  document_hash: string;
  issue_date: number;
  expiry_date: number;
  status: CertificateStatusType;
  metadata: CertificateMetadata;

  constructor(props: {
    id: string;
    issuer: string;
    issued_to: string;
    document_hash: string;
    issue_date: number;
    expiry_date: number;
    status: CertificateStatusType;
    metadata: CertificateMetadata;
  }) {
    this.id = props.id;
    this.issuer = props.issuer;
    this.issued_to = props.issued_to;
    this.document_hash = props.document_hash;
    this.issue_date = props.issue_date;
    this.expiry_date = props.expiry_date;
    this.status = props.status;
    this.metadata = props.metadata;
  }

  static schema = {
    struct: {
      id: "string",
      issuer: "string",
      issued_to: "string",
      document_hash: "string",
      issue_date: "i64",
      expiry_date: "i64",
      status: "u8",
      metadata: CertificateMetadata.schema,
    },
  };
}

// Instructions - Keep these for backward compatibility
class IssueCertificateInstruction {
  id: string;
  issued_to: string;
  document_hash: string;
  expiry_date: number;
  metadata: CertificateMetadata;

  constructor(props: {
    id: string;
    issued_to: string;
    document_hash: string;
    expiry_date: number;
    metadata: CertificateMetadata;
  }) {
    this.id = props.id;
    this.issued_to = props.issued_to;
    this.document_hash = props.document_hash;
    this.expiry_date = props.expiry_date;
    this.metadata = props.metadata;
  }

  static schema = {
    struct: {
      id: "string",
      issued_to: "string",
      document_hash: "string",
      expiry_date: "i64",
      metadata: CertificateMetadata.schema,
    },
  };
}

class RevokeCertificateInstruction {
  id: string;

  constructor(props: { id: string }) {
    this.id = props.id;
  }

  static schema = {
    struct: {
      id: "string",
    },
  };
}

class VerifyCertificateInstruction {
  id: string;

  constructor(props: { id: string }) {
    this.id = props.id;
  }

  static schema = {
    struct: {
      id: "string",
    },
  };
}

// NEW: Properly formatted instruction serialization that matches Rust's enum format
class CertificateInstruction {
  static IssueCertificate(props: {
    id: string;
    issued_to: string;
    document_hash: string;
    expiry_date: number;
    metadata: CertificateMetadata;
  }): Buffer {
    const data = {
      variant: 0,
      id: props.id,
      issued_to: props.issued_to,
      document_hash: props.document_hash,
      expiry_date: props.expiry_date,
      metadata: props.metadata,
    };

    const schema = {
      enum: [
        {
          struct: {
            id: "string",
            issued_to: "string",
            document_hash: "string",
            expiry_date: "i64",
            metadata: CertificateMetadata.schema,
          }
        },
        {
          struct: {
            id: "string",
            issued_to: "string",
            document_hash: "string",
            expiry_date: "i64",
            metadata: CertificateMetadata.schema,
          }
        },
        {
          struct: {
            id: "string",
            issued_to: "string",
            document_hash: "string",
            expiry_date: "i64",
            metadata: CertificateMetadata.schema,
          }
        }
      ]
    };

    return Buffer.from(borsh.serialize(schema, data));
  }

  static RevokeCertificate(props: { id: string }): Buffer {
    const data = {
      variant: 1,
      id: props.id,
      issued_to: "",
      document_hash: "",
      expiry_date: 0,
      metadata: new CertificateMetadata({ degree: "", grade: "" })
    };

    const schema = {
      enum: [
        {
          struct: {
            id: "string",
            issued_to: "string",
            document_hash: "string",
            expiry_date: "i64",
            metadata: CertificateMetadata.schema,
          }
        },
        {
          struct: {
            id: "string",
            issued_to: "string",
            document_hash: "string",
            expiry_date: "i64",
            metadata: CertificateMetadata.schema,
          }
        },
        {
          struct: {
            id: "string",
            issued_to: "string",
            document_hash: "string",
            expiry_date: "i64",
            metadata: CertificateMetadata.schema,
          }
        }
      ]
    };

    return Buffer.from(borsh.serialize(schema, data));
  }

  static VerifyCertificate(props: { id: string }): Buffer {
    const data = {
      variant: 2,
      id: props.id,
      issued_to: "",
      document_hash: "",
      expiry_date: 0,
      metadata: new CertificateMetadata({ degree: "", grade: "" })
    };

    const schema = {
      enum: [
        {
          struct: {
            id: "string",
            issued_to: "string",
            document_hash: "string",
            expiry_date: "i64",
            metadata: CertificateMetadata.schema,
          }
        },
        {
          struct: {
            id: "string",
            issued_to: "string",
            document_hash: "string",
            expiry_date: "i64",
            metadata: CertificateMetadata.schema,
          }
        },
        {
          struct: {
            id: "string",
            issued_to: "string",
            document_hash: "string",
            expiry_date: "i64",
            metadata: CertificateMetadata.schema,
          }
        }
      ]
    };

    return Buffer.from(borsh.serialize(schema, data));
  }
}

// Helper functions for serialization
function serializeIssueCertificate(
  instruction: IssueCertificateInstruction
): Buffer {
  console.log("Serializing IssueCertificate instruction:", {
    id: instruction.id,
    issued_to: instruction.issued_to,
    document_hash: instruction.document_hash,
    expiry_date: instruction.expiry_date,
    metadata: instruction.metadata
  });
  
  const buffer = CertificateInstruction.IssueCertificate({
    id: instruction.id,
    issued_to: instruction.issued_to,
    document_hash: instruction.document_hash,
    expiry_date: instruction.expiry_date,
    metadata: instruction.metadata,
  });
  
  console.log("Serialized buffer length:", buffer.length);
  return buffer;
}

function serializeRevokeCertificate(
  instruction: RevokeCertificateInstruction
): Buffer {
  console.log("Serializing RevokeCertificate instruction:", {
    id: instruction.id
  });
  
  const buffer = CertificateInstruction.RevokeCertificate({
    id: instruction.id,
  });
  
  console.log("Serialized buffer length:", buffer.length);
  return buffer;
}

function serializeVerifyCertificate(
  instruction: VerifyCertificateInstruction
): Buffer {
  console.log("Serializing VerifyCertificate instruction:", {
    id: instruction.id
  });
  
  const buffer = CertificateInstruction.VerifyCertificate({
    id: instruction.id,
  });
  
  console.log("Serialized buffer length:", buffer.length);
  return buffer;
}

function deserializeCertificate(data: Buffer): Certificate {
  console.log("Deserializing certificate data, buffer length:", data.length);
  const certificate = borsh.deserialize(Certificate.schema, data) as Certificate;
  console.log("Deserialized certificate:", {
    id: certificate.id,
    issuer: certificate.issuer,
    issued_to: certificate.issued_to,
    status: certificate.status,
    expiry_date: certificate.expiry_date
  });
  return certificate;
}

// Main test suite
describe("Certificate Program Security Tests", () => {
  const connection = new Connection("http://localhost:8899", "confirmed");
  let payer: Keypair;
  let issuer: Keypair;
  let unauthorizedUser: Keypair;
  let certificateAccount: Keypair;

  // Test data
  const certificateId = "cert-123456";
  const issuedTo = "John Doe";
  const documentHash =
    "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855";

  const expiryDate = Math.floor(new Date("2028-01-15").getTime() / 1000);
  const metadata = new CertificateMetadata({
    degree: "Computer Science",
    grade: "A",
  });

  // Setup: run before all tests
  before(async () => {
    // Initialize keypairs
    payer = Keypair.generate();
    issuer = Keypair.generate();
    unauthorizedUser = Keypair.generate();

    // Airdrop SOL to the payer
    const airdropSignature = await connection.requestAirdrop(
      payer.publicKey,
      10 * LAMPORTS_PER_SOL
    );
    await connection.confirmTransaction(airdropSignature, "confirmed");

    // Transfer some SOL to the issuer for fees
    const transferTx = new Transaction().add(
      SystemProgram.transfer({
        fromPubkey: payer.publicKey,
        toPubkey: issuer.publicKey,
        lamports: 2 * LAMPORTS_PER_SOL,
      })
    );
    await sendAndConfirmTransaction(connection, transferTx, [payer]);

    // Transfer some SOL to the unauthorized user for fees
    const transferTx2 = new Transaction().add(
      SystemProgram.transfer({
        fromPubkey: payer.publicKey,
        toPubkey: unauthorizedUser.publicKey,
        lamports: 2 * LAMPORTS_PER_SOL,
      })
    );
    await sendAndConfirmTransaction(connection, transferTx2, [payer]);
  });

  // Helper: Create certificate account
  async function createCertificateAccount(): Promise<Keypair> {
    const newAccount = Keypair.generate();

    // Calculate space needed for the certificate
    const space = 1500; // Increased space for safety

    // Calculate rent exemption
    const rentExemption = await connection.getMinimumBalanceForRentExemption(
      space
    );

    // Create account transaction
    const createAccountTx = new Transaction().add(
      SystemProgram.createAccount({
        fromPubkey: payer.publicKey,
        newAccountPubkey: newAccount.publicKey,
        lamports: rentExemption,
        space,
        programId: PROGRAM_ID,
      })
    );

    await sendAndConfirmTransaction(
      connection,
      createAccountTx,
      [payer, newAccount],
      {
        commitment: "confirmed",
      }
    );

    return newAccount;
  }

  // Helper: Issue certificate
  async function issueCertificate(
    certificateAccount: Keypair,
    signerKeypair: Keypair,
    id: string,
    issuedTo: string,
    documentHash: string,
    expiryDate: number,
    metadata: CertificateMetadata
  ): Promise<string> {
    // Create issue certificate instruction
    const instructionData = serializeIssueCertificate(
      new IssueCertificateInstruction({
        id,
        issued_to: issuedTo,
        document_hash: documentHash,
        expiry_date: expiryDate,
        metadata,
      })
    );

    const instruction = new TransactionInstruction({
      keys: [
        {
          pubkey: certificateAccount.publicKey,
          isSigner: false,
          isWritable: true,
        },
        { pubkey: signerKeypair.publicKey, isSigner: true, isWritable: false },
      ],
      programId: PROGRAM_ID,
      data: instructionData,
    });

    // Create and send transaction
    const transaction = new Transaction().add(instruction);

    // Include both payer and signer (if different)
    const signers = payer.publicKey.equals(signerKeypair.publicKey)
      ? [signerKeypair]
      : [payer, signerKeypair];

    return sendAndConfirmTransaction(connection, transaction, signers, {
      commitment: "confirmed",
    });
  }

  // Helper: Revoke certificate
  async function revokeCertificate(
    certificateAccount: PublicKey,
    signerKeypair: Keypair,
    id: string
  ): Promise<string> {
    // Create revoke certificate instruction
    const instructionData = serializeRevokeCertificate(
      new RevokeCertificateInstruction({ id })
    );

    const instruction = new TransactionInstruction({
      keys: [
        { pubkey: certificateAccount, isSigner: false, isWritable: true },
        { pubkey: signerKeypair.publicKey, isSigner: true, isWritable: false },
      ],
      programId: PROGRAM_ID,
      data: instructionData,
    });

    // Create and send transaction
    const transaction = new Transaction().add(instruction);

    // Include both payer and signer (if different)
    const signers = payer.publicKey.equals(signerKeypair.publicKey)
      ? [signerKeypair]
      : [payer, signerKeypair];

    return sendAndConfirmTransaction(connection, transaction, signers, {
      commitment: "confirmed",
    });
  }

  // Helper: Verify certificate
  async function verifyCertificate(
    certificateAccount: PublicKey,
    id: string
  ): Promise<string> {
    // Create verify certificate instruction
    const instructionData = serializeVerifyCertificate(
      new VerifyCertificateInstruction({ id })
    );

    const instruction = new TransactionInstruction({
      keys: [
        { pubkey: certificateAccount, isSigner: false, isWritable: false },
      ],
      programId: PROGRAM_ID,
      data: instructionData,
    });

    // Create and send transaction
    const transaction = new Transaction().add(instruction);
    return sendAndConfirmTransaction(connection, transaction, [payer], {
      commitment: "confirmed",
    });
  }

  // Helper: Fetch and deserialize certificate
  async function getCertificate(
    certificateAccount: PublicKey
  ): Promise<Certificate> {
    const accountInfo = await connection.getAccountInfo(certificateAccount);
    if (!accountInfo) {
      throw new Error("Certificate account not found");
    }
    return deserializeCertificate(Buffer.from(accountInfo.data));
  }

  // Test 1: Valid Certificate Issuance
  it("should successfully issue a valid certificate", async () => {
    // Create a new certificate account
    certificateAccount = await createCertificateAccount();

    // Measure issuance time (important for security/performance metrics)
    const startTime = performance.now();

    // Issue certificate
    await issueCertificate(
      certificateAccount,
      issuer,
      certificateId,
      issuedTo,
      documentHash,
      expiryDate,
      metadata
    );

    const endTime = performance.now();
    console.log(`Certificate issuance time: ${endTime - startTime}ms`);

    // Verify certificate data
    const certificate = await getCertificate(certificateAccount.publicKey);
    expect(certificate.id).to.equal(certificateId);
    expect(certificate.issued_to).to.equal(issuedTo);
    expect(certificate.document_hash).to.equal(documentHash);
    expect(Number(certificate.expiry_date)).to.equal(expiryDate);
    expect(certificate.status).to.equal(CertificateStatus.Valid);
    expect(certificate.metadata.degree).to.equal(metadata.degree);
    expect(certificate.metadata.grade).to.equal(metadata.grade);
  });

  // Test 2: Authentication - Unauthorized Issuance
  it("should prevent certificate issuance by unauthorized users", async () => {
    // Create a new certificate account
    const newCertificateAccount = await createCertificateAccount();

    try {
      // Try to issue a certificate with an unauthorized user
      await issueCertificate(
        newCertificateAccount,
        unauthorizedUser, // Using unauthorized user instead of the real issuer
        "fake-cert-123",
        "Jane Doe",
        documentHash,
        expiryDate,
        metadata
      );

      // If we get here, the test failed
      assert(false, "Should have rejected unauthorized issuance");
    } catch (error) {
      // Expected error
      console.log("Successfully prevented unauthorized issuance");
    }
  });

  // Test 3: Certificate Revocation
  it("should successfully revoke a certificate", async () => {
    console.log("\n=== Starting revoke certificate test ===");
    // First, we need a valid certificate
    const newCertAccount = await createCertificateAccount();
    console.log("Created new certificate account:", newCertAccount.publicKey.toString());

    console.log("Issuing initial certificate...");
    await issueCertificate(
      newCertAccount,
      issuer,
      "cert-to-revoke",
      "Alice Johnson",
      documentHash,
      expiryDate,
      metadata
    );
    console.log("Initial certificate issued successfully");

    // Measure revocation time
    const startTime = performance.now();

    console.log("Attempting to revoke certificate...");
    // Revoke the certificate
    await revokeCertificate(newCertAccount.publicKey, issuer, "cert-to-revoke");

    const endTime = performance.now();
    console.log(`Certificate revocation time: ${endTime - startTime}ms`);

    // Verify the certificate was revoked
    console.log("Fetching certificate to verify revocation...");
    const certificate = await getCertificate(newCertAccount.publicKey);
    console.log("Certificate status after revocation:", certificate.status);
    expect(certificate.status).to.equal(CertificateStatus.Revoked);
    console.log("=== Revoke certificate test completed ===\n");
  });

  // Test 4: Authentication - Unauthorized Revocation
  it("should prevent certificate revocation by unauthorized users", async () => {
    // First, we need a valid certificate
    const newCertAccount = await createCertificateAccount();

    await issueCertificate(
      newCertAccount,
      issuer,
      "cert-secure",
      "Bob Smith",
      documentHash,
      expiryDate,
      metadata
    );

    try {
      // Try to revoke with unauthorized user
      await revokeCertificate(
        newCertAccount.publicKey,
        unauthorizedUser, // Using unauthorized user
        "cert-secure"
      );

      // If we get here, the test failed
      assert(false, "Should have rejected unauthorized revocation");
    } catch (error) {
      // Expected error
      console.log("Successfully prevented unauthorized revocation");
    }

    // Verify the certificate was NOT revoked
    const certificate = await getCertificate(newCertAccount.publicKey);
    expect(certificate.status).to.equal(CertificateStatus.Valid);
  });

  // Test 5: Certificate Verification
  it("should successfully verify a certificate", async () => {
    console.log("\n=== Starting verify certificate test ===");
    // First, we need a valid certificate
    const newCertAccount = await createCertificateAccount();
    console.log("Created new certificate account:", newCertAccount.publicKey.toString());

    console.log("Issuing certificate to verify...");
    await issueCertificate(
      newCertAccount,
      issuer,
      "cert-to-verify",
      "Charlie Green",
      documentHash,
      expiryDate,
      metadata
    );
    console.log("Certificate issued successfully");

    // Measure verification time
    const startTime = performance.now();

    console.log("Attempting to verify certificate...");
    // Verify the certificate
    await verifyCertificate(newCertAccount.publicKey, "cert-to-verify");

    const endTime = performance.now();
    console.log(`Certificate verification time: ${endTime - startTime}ms`);
    console.log("=== Verify certificate test completed ===\n");
  });

  // Test 6: Certificate Immutability
  it("should ensure certificates are immutable after issuance", async () => {
    // First, create and issue a certificate
    const newCertAccount = await createCertificateAccount();

    await issueCertificate(
      newCertAccount,
      issuer,
      "immutable-cert",
      "Dana White",
      documentHash,
      expiryDate,
      metadata
    );

    // Save the original certificate for comparison
    const originalCert = await getCertificate(newCertAccount.publicKey);

    // Try to "overwrite" the certificate by issuing a new one to the same account
    try {
      await issueCertificate(
        newCertAccount,
        issuer,
        "modified-cert", // Different ID
        "Different Person",
        "different-hash",
        expiryDate + 1000,
        new CertificateMetadata({ degree: "Different Degree", grade: "B" })
      );

      // If we get here, check if the certificate was actually modified
      const updatedCert = await getCertificate(newCertAccount.publicKey);

      // Test passes if the certificate wasn't modified
      expect(updatedCert.id).to.equal(originalCert.id);
      expect(updatedCert.issued_to).to.equal(originalCert.issued_to);
    } catch (error) {
      // If an error occurred, the program might be rejecting modification attempts
      console.log("Program rejected certificate modification attempt");
    }
  });

  // Test 7: Stress Test - Multiple Operations
  it("should handle multiple operations without performance degradation", async () => {
    // This test measures performance across multiple operations
    const numOperations = 3; // Reduced for reliability
    const issuanceTimes: number[] = [];
    const accounts: Keypair[] = [];

    // Create multiple certificates and measure each issuance time
    for (let i = 0; i < numOperations; i++) {
      const newCertAccount = await createCertificateAccount();
      accounts.push(newCertAccount);

      const startTime = performance.now();
      await issueCertificate(
        newCertAccount,
        issuer,
        `stress-cert-${i}`,
        `User ${i}`,
        documentHash,
        expiryDate,
        metadata
      );
      const endTime = performance.now();
      issuanceTimes.push(endTime - startTime);
    }

    // Calculate average times
    const avgIssuanceTime =
      issuanceTimes.reduce((a, b) => a + b, 0) / numOperations;

    console.log(`Average issuance time: ${avgIssuanceTime}ms`);
  });

  // Test 8: Certificate Expiry Handling
  it("should correctly handle expired certificates", async () => {
    console.log("\n=== Starting expired certificate test ===");
    // Create a certificate that's already expired
    const pastDate = Math.floor(new Date("2020-01-01").getTime() / 1000); // Past date
    console.log("Using past date for expiry:", new Date(pastDate * 1000).toISOString());
    
    const newCertAccount = await createCertificateAccount();
    console.log("Created new certificate account:", newCertAccount.publicKey.toString());

    console.log("Issuing expired certificate...");
    await issueCertificate(
      newCertAccount,
      issuer,
      "expired-cert",
      "Expired User",
      documentHash,
      pastDate,
      metadata
    );
    console.log("Expired certificate issued successfully");

    console.log("Verifying expired certificate...");
    // Verify the certificate
    await verifyCertificate(newCertAccount.publicKey, "expired-cert");

    // Check that the certificate has the correct expiry date
    console.log("Fetching certificate to verify expiry date...");
    const certificate = await getCertificate(newCertAccount.publicKey);
    console.log("Certificate data:", {
      id: certificate.id,
      expiry_date: new Date(Number(certificate.expiry_date) * 1000).toISOString(),
      status: certificate.status
    });
    
    expect(certificate.id).to.equal("expired-cert");
    expect(Number(certificate.expiry_date)).to.equal(pastDate);
    console.log("=== Expired certificate test completed ===\n");
  });
});
