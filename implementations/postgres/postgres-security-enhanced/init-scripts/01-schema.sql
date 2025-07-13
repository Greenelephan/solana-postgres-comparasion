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

-- =============================================================================
-- TAMPER PROTECTION SYSTEM
-- =============================================================================

-- Function to manage system operation context
CREATE OR REPLACE FUNCTION certificate_system.set_system_context(operation_type VARCHAR(50))
RETURNS VOID AS $$
BEGIN
    -- Set a session variable to indicate this is a legitimate system operation
    PERFORM set_config('certificate_system.operation_context', operation_type, true);
END;
$$ LANGUAGE plpgsql;

-- Function to clear system context
CREATE OR REPLACE FUNCTION certificate_system.clear_system_context()
RETURNS VOID AS $$
BEGIN
    PERFORM set_config('certificate_system.operation_context', '', true);
END;
$$ LANGUAGE plpgsql;

-- Function to check if current operation is authorized
CREATE OR REPLACE FUNCTION certificate_system.is_system_operation()
RETURNS BOOLEAN AS $$
BEGIN
    RETURN COALESCE(current_setting('certificate_system.operation_context', true), '') != '';
END;
$$ LANGUAGE plpgsql;

-- Tamper protection trigger function for certificates table
CREATE OR REPLACE FUNCTION certificate_system.protect_certificate_integrity()
RETURNS TRIGGER AS $$
BEGIN
    -- Allow system operations (through our functions)
    IF certificate_system.is_system_operation() THEN
        RETURN COALESCE(NEW, OLD);
    END IF;
    
    -- Block all direct modifications
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'SECURITY VIOLATION: Direct deletion of certificates is not allowed. Use certificate_system.revoke_certificate() function.';
    END IF;
    
    IF TG_OP = 'UPDATE' THEN
        -- Allow only updated_at changes for system maintenance
        IF OLD.id != NEW.id OR 
           OLD.issuer_id != NEW.issuer_id OR 
           OLD.issued_to_id != NEW.issued_to_id OR 
           OLD.document_hash != NEW.document_hash OR 
           OLD.signature != NEW.signature OR 
           (OLD.status != NEW.status AND NEW.status != 'expired') THEN
            RAISE EXCEPTION 'SECURITY VIOLATION: Direct modification of certificate data is not allowed. Use certificate_system functions for legitimate operations.';
        END IF;
    END IF;
    
    IF TG_OP = 'INSERT' THEN
        RAISE EXCEPTION 'SECURITY VIOLATION: Direct insertion to certificates table is not allowed. Use certificate_system.create_certificate() function.';
    END IF;
    
    RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

-- Tamper protection trigger function for hash_chain table
CREATE OR REPLACE FUNCTION certificate_system.protect_hash_chain_integrity()
RETURNS TRIGGER AS $$
BEGIN
    -- Allow system operations only
    IF certificate_system.is_system_operation() THEN
        RETURN COALESCE(NEW, OLD);
    END IF;
    
    -- Block all direct modifications to hash chain
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'SECURITY VIOLATION: Direct deletion from hash_chain is not allowed.';
    END IF;
    
    IF TG_OP = 'UPDATE' THEN
        RAISE EXCEPTION 'SECURITY VIOLATION: Direct modification of hash_chain is not allowed.';
    END IF;
    
    IF TG_OP = 'INSERT' THEN
        RAISE EXCEPTION 'SECURITY VIOLATION: Direct insertion to hash_chain is not allowed.';
    END IF;
    
    RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

-- Create tamper protection triggers
CREATE TRIGGER protect_certificates_integrity
    BEFORE INSERT OR UPDATE OR DELETE ON certificate_system.certificates
    FOR EACH ROW
    EXECUTE FUNCTION certificate_system.protect_certificate_integrity();

CREATE TRIGGER protect_hash_chain_integrity
    BEFORE INSERT OR UPDATE OR DELETE ON certificate_system.hash_chain
    FOR EACH ROW
    EXECUTE FUNCTION certificate_system.protect_hash_chain_integrity();

-- Function to update updated_at timestamp
CREATE OR REPLACE FUNCTION certificate_system.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Create triggers for updated_at (these run after tamper protection)
CREATE TRIGGER update_users_updated_at
    BEFORE UPDATE ON certificate_system.users
    FOR EACH ROW
    EXECUTE FUNCTION certificate_system.update_updated_at_column();

CREATE TRIGGER update_certificates_updated_at
    BEFORE UPDATE ON certificate_system.certificates
    FOR EACH ROW
    EXECUTE FUNCTION certificate_system.update_updated_at_column();
