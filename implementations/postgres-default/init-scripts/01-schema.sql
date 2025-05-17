-- Create schema for default certificate system
CREATE SCHEMA IF NOT EXISTS certificate_default;

-- Users table
CREATE TABLE IF NOT EXISTS certificate_default.users (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    role VARCHAR(50) NOT NULL CHECK (role IN ('issuer', 'verifier', 'admin'))
);

-- Certificates table
CREATE TABLE IF NOT EXISTS certificate_default.certificates (
    id VARCHAR(255) PRIMARY KEY,
    issuer_id INTEGER REFERENCES certificate_default.users(id),
    issued_to_id INTEGER REFERENCES certificate_default.users(id),
    document_hash VARCHAR(64) NOT NULL,
    issue_date TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    expiry_date TIMESTAMP WITH TIME ZONE,
    status VARCHAR(20) NOT NULL CHECK (status IN ('valid', 'revoked', 'expired')),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Minimal log table for tracking changes
CREATE TABLE IF NOT EXISTS certificate_default.certificate_log (
    id SERIAL PRIMARY KEY,
    certificate_id VARCHAR(255) REFERENCES certificate_default.certificates(id),
    action VARCHAR(50) NOT NULL,
    action_by INTEGER REFERENCES certificate_default.users(id),
    action_date TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    old_status VARCHAR(20),
    new_status VARCHAR(20),
    old_document_hash VARCHAR(64),
    new_document_hash VARCHAR(64)
); 