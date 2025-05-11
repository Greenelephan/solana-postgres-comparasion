-- Create schema for certificate system
CREATE SCHEMA IF NOT EXISTS certificate_system;

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Create users table
CREATE TABLE IF NOT EXISTS certificate_system.users (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    public_key VARCHAR(255) NOT NULL UNIQUE,
    role VARCHAR(50) NOT NULL CHECK (role IN ('issuer', 'verifier', 'admin')),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create certificates table
CREATE TABLE IF NOT EXISTS certificate_system.certificates (
    id VARCHAR(255) PRIMARY KEY,
    issuer_id INTEGER REFERENCES certificate_system.users(id),
    issued_to_id INTEGER REFERENCES certificate_system.users(id),
    document_hash VARCHAR(64) NOT NULL,
    issue_date TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    expiry_date TIMESTAMP WITH TIME ZONE,
    status VARCHAR(20) NOT NULL CHECK (status IN ('valid', 'revoked', 'expired')),
    signature VARCHAR(255) NOT NULL,
    metadata JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create certificate_history table for audit trail
CREATE TABLE IF NOT EXISTS certificate_system.certificate_history (
    id SERIAL PRIMARY KEY,
    certificate_id VARCHAR(255) REFERENCES certificate_system.certificates(id),
    action VARCHAR(50) NOT NULL,
    action_by INTEGER REFERENCES certificate_system.users(id),
    action_date TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    previous_status VARCHAR(20),
    new_status VARCHAR(20),
    metadata JSONB
);

-- Create hash_chain table for immutability
CREATE TABLE IF NOT EXISTS certificate_system.hash_chain (
    id SERIAL PRIMARY KEY,
    previous_hash VARCHAR(64),
    current_hash VARCHAR(64) NOT NULL,
    certificate_id VARCHAR(255) REFERENCES certificate_system.certificates(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_certificates_issuer ON certificate_system.certificates(issuer_id);
CREATE INDEX IF NOT EXISTS idx_certificates_issued_to ON certificate_system.certificates(issued_to_id);
CREATE INDEX IF NOT EXISTS idx_certificates_status ON certificate_system.certificates(status);
CREATE INDEX IF NOT EXISTS idx_certificates_dates ON certificate_system.certificates(issue_date, expiry_date);
CREATE INDEX IF NOT EXISTS idx_certificate_history_cert_id ON certificate_system.certificate_history(certificate_id);
CREATE INDEX IF NOT EXISTS idx_hash_chain_cert_id ON certificate_system.hash_chain(certificate_id);

-- Create function to update updated_at timestamp
CREATE OR REPLACE FUNCTION certificate_system.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Create triggers for updated_at
CREATE TRIGGER update_users_updated_at
    BEFORE UPDATE ON certificate_system.users
    FOR EACH ROW
    EXECUTE FUNCTION certificate_system.update_updated_at_column();

CREATE TRIGGER update_certificates_updated_at
    BEFORE UPDATE ON certificate_system.certificates
    FOR EACH ROW
    EXECUTE FUNCTION certificate_system.update_updated_at_column();
