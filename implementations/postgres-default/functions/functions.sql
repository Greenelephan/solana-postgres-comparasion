-- Create a new certificate (default, no immutability)
CREATE OR REPLACE FUNCTION certificate_default.create_certificate(
    p_cert_id VARCHAR(255),
    p_issuer_id INTEGER,
    p_issued_to_id INTEGER,
    p_document_hash VARCHAR(64),
    p_expiry_date TIMESTAMP WITH TIME ZONE
) RETURNS VARCHAR(255) AS $$
DECLARE
    v_issuer_role VARCHAR(50);
BEGIN
    -- Check if issuer has proper role
    SELECT role INTO v_issuer_role FROM certificate_default.users WHERE id = p_issuer_id;
    IF v_issuer_role != 'issuer' AND v_issuer_role != 'admin' THEN
        RAISE EXCEPTION 'User does not have permission to issue certificates';
    END IF;

    -- Insert certificate
    INSERT INTO certificate_default.certificates (
        id, issuer_id, issued_to_id, document_hash, expiry_date, status
    ) VALUES (
        p_cert_id, p_issuer_id, p_issued_to_id, p_document_hash, p_expiry_date, 'valid'
    );

    -- Log creation
    INSERT INTO certificate_default.certificate_log (
        certificate_id, action, action_by, new_status, new_document_hash
    ) VALUES (
        p_cert_id, 'CREATE', p_issuer_id, 'valid', p_document_hash
    );

    RETURN p_cert_id;
END;
$$ LANGUAGE plpgsql;

-- Verify a certificate (default)
CREATE OR REPLACE FUNCTION certificate_default.verify_certificate(
    p_cert_id VARCHAR(255)
) RETURNS TABLE (
    exists_flag BOOLEAN,
    is_valid BOOLEAN,
    issuer_id INTEGER,
    issued_to_id INTEGER,
    document_hash VARCHAR(64),
    issue_date TIMESTAMP WITH TIME ZONE,
    expiry_date TIMESTAMP WITH TIME ZONE,
    status VARCHAR(20)
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        TRUE,
        CASE 
            WHEN c.status = 'valid' AND (c.expiry_date IS NULL OR c.expiry_date > CURRENT_TIMESTAMP)
            THEN TRUE ELSE FALSE END,
        c.issuer_id, c.issued_to_id, c.document_hash, c.issue_date, c.expiry_date, c.status
    FROM certificate_default.certificates c
    WHERE c.id = p_cert_id;
END;
$$ LANGUAGE plpgsql;

-- Revoke a certificate (default, no immutability)
CREATE OR REPLACE FUNCTION certificate_default.revoke_certificate(
    p_cert_id VARCHAR(255),
    p_revoked_by INTEGER
) RETURNS BOOLEAN AS $$
DECLARE
    v_issuer_id INTEGER;
    v_revoker_role VARCHAR(50);
    v_old_status VARCHAR(20);
    v_old_hash VARCHAR(64);
BEGIN
    -- Get certificate issuer
    SELECT issuer_id, status, document_hash INTO v_issuer_id, v_old_status, v_old_hash
    FROM certificate_default.certificates WHERE id = p_cert_id;

    -- Check if revoker has permission
    SELECT role INTO v_revoker_role FROM certificate_default.users WHERE id = p_revoked_by;
    IF v_revoker_role != 'admin' AND p_revoked_by != v_issuer_id THEN
        RAISE EXCEPTION 'User does not have permission to revoke this certificate';
    END IF;

    -- Update certificate status
    UPDATE certificate_default.certificates
    SET status = 'revoked', updated_at = CURRENT_TIMESTAMP
    WHERE id = p_cert_id;

    -- Log revocation
    INSERT INTO certificate_default.certificate_log (
        certificate_id, action, action_by, old_status, new_status, old_document_hash, new_document_hash
    ) VALUES (
        p_cert_id, 'REVOKE', p_revoked_by, v_old_status, 'revoked', v_old_hash, v_old_hash
    );

    RETURN TRUE;
END;
$$ LANGUAGE plpgsql; 