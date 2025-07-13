-- Function to create a new certificate (TAMPER-PROTECTED)
CREATE OR REPLACE FUNCTION certificate_system.create_certificate(
    p_cert_id VARCHAR(255),
    p_issuer_id INTEGER,
    p_issued_to_id INTEGER,
    p_document_hash VARCHAR(64),
    p_expiry_date TIMESTAMP WITH TIME ZONE,
    p_signature VARCHAR(255),
    p_metadata JSONB
) RETURNS VARCHAR(255) AS $$
DECLARE
    v_issuer_role VARCHAR(50);
    v_current_hash VARCHAR(64);
    v_previous_hash VARCHAR(64);
BEGIN
    -- Set system context to allow legitimate operations
    PERFORM certificate_system.set_system_context('CREATE_CERTIFICATE');
    
    BEGIN
        -- Check if issuer has proper role
        SELECT role INTO v_issuer_role
        FROM certificate_system.users
        WHERE id = p_issuer_id;

        IF v_issuer_role != 'issuer' AND v_issuer_role != 'admin' THEN
            RAISE EXCEPTION 'User does not have permission to issue certificates';
        END IF;

        -- Insert certificate
        INSERT INTO certificate_system.certificates (
            id, issuer_id, issued_to_id, document_hash,
            expiry_date, signature, metadata, status
        ) VALUES (
            p_cert_id, p_issuer_id, p_issued_to_id, p_document_hash,
            p_expiry_date, p_signature, p_metadata, 'valid'
        );

        -- Get the latest hash from the chain
        SELECT current_hash INTO v_previous_hash
        FROM certificate_system.hash_chain
        ORDER BY id DESC
        LIMIT 1;

        -- Calculate new hash
        v_current_hash := encode(
            digest(
                p_cert_id || p_document_hash || p_signature || COALESCE(v_previous_hash, ''),
                'sha256'
            ),
            'hex'
        );

        -- Add to hash chain
        INSERT INTO certificate_system.hash_chain (
            previous_hash, current_hash, certificate_id
        ) VALUES (
            v_previous_hash, v_current_hash, p_cert_id
        );

        -- Log the creation
        INSERT INTO certificate_system.certificate_history (
            certificate_id, action, action_by, new_status, metadata
        ) VALUES (
            p_cert_id, 'CREATE', p_issuer_id, 'valid', p_metadata
        );

        -- Clear system context
        PERFORM certificate_system.clear_system_context();
        
        RETURN p_cert_id;
    EXCEPTION
        WHEN OTHERS THEN
            -- Ensure context is cleared on error
            PERFORM certificate_system.clear_system_context();
            RAISE;
    END;
END;
$$ LANGUAGE plpgsql;

-- Function to verify a certificate
CREATE OR REPLACE FUNCTION certificate_system.verify_certificate(
    p_cert_id VARCHAR(255)
) RETURNS TABLE (
    exists_flag BOOLEAN,
    is_valid BOOLEAN,
    issuer_name VARCHAR(255),
    issued_to_name VARCHAR(255),
    document_hash VARCHAR(64),
    issue_date TIMESTAMP WITH TIME ZONE,
    expiry_date TIMESTAMP WITH TIME ZONE,
    status VARCHAR(20),
    metadata JSONB
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        TRUE,
        CASE 
            WHEN c.status = 'valid' AND 
                 (c.expiry_date IS NULL OR c.expiry_date > CURRENT_TIMESTAMP)
            THEN TRUE
            ELSE FALSE
        END,
        i.name,
        r.name,
        c.document_hash,
        c.issue_date,
        c.expiry_date,
        c.status,
        c.metadata
    FROM certificate_system.certificates c
    JOIN certificate_system.users i ON c.issuer_id = i.id
    JOIN certificate_system.users r ON c.issued_to_id = r.id
    WHERE c.id = p_cert_id;
END;
$$ LANGUAGE plpgsql;

-- Function to revoke a certificate (TAMPER-PROTECTED)
CREATE OR REPLACE FUNCTION certificate_system.revoke_certificate(
    p_cert_id VARCHAR(255),
    p_revoked_by INTEGER
) RETURNS BOOLEAN AS $$
DECLARE
    v_issuer_id INTEGER;
    v_revoker_role VARCHAR(50);
    v_current_hash VARCHAR(64);
    v_previous_hash VARCHAR(64);
BEGIN
    -- Set system context to allow legitimate operations
    PERFORM certificate_system.set_system_context('REVOKE_CERTIFICATE');
    
    BEGIN
        -- Get certificate issuer
        SELECT issuer_id INTO v_issuer_id
        FROM certificate_system.certificates
        WHERE id = p_cert_id;

        -- Check if revoker has permission
        SELECT role INTO v_revoker_role
        FROM certificate_system.users
        WHERE id = p_revoked_by;

        IF v_revoker_role != 'admin' AND p_revoked_by != v_issuer_id THEN
            RAISE EXCEPTION 'User does not have permission to revoke this certificate';
        END IF;

        -- Update certificate status
        UPDATE certificate_system.certificates
        SET status = 'revoked'
        WHERE id = p_cert_id;

        -- Get the latest hash
        SELECT current_hash INTO v_previous_hash
        FROM certificate_system.hash_chain
        ORDER BY id DESC
        LIMIT 1;

        -- Calculate new hash for revocation
        v_current_hash := encode(
            digest(
                p_cert_id || 'revoked' || CURRENT_TIMESTAMP::TEXT || COALESCE(v_previous_hash, ''),
                'sha256'
            ),
            'hex'
        );

        -- Add to hash chain
        INSERT INTO certificate_system.hash_chain (
            previous_hash, current_hash, certificate_id
        ) VALUES (
            v_previous_hash, v_current_hash, p_cert_id
        );

        -- Log the revocation
        INSERT INTO certificate_system.certificate_history (
            certificate_id, action, action_by, previous_status, new_status
        ) VALUES (
            p_cert_id, 'REVOKE', p_revoked_by, 'valid', 'revoked'
        );

        -- Clear system context
        PERFORM certificate_system.clear_system_context();
        
        RETURN TRUE;
    EXCEPTION
        WHEN OTHERS THEN
            -- Ensure context is cleared on error
            PERFORM certificate_system.clear_system_context();
            RAISE;
    END;
END;
$$ LANGUAGE plpgsql;


-- Function to get certificate statistics
CREATE OR REPLACE FUNCTION certificate_system.get_certificate_stats()
RETURNS TABLE (
    total_certificates BIGINT,
    valid_certificates BIGINT,
    revoked_certificates BIGINT,
    expired_certificates BIGINT,
    avg_issuance_time INTERVAL,
    total_issuers BIGINT
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        COUNT(*)::BIGINT,
        COUNT(*) FILTER (WHERE status = 'valid')::BIGINT,
        COUNT(*) FILTER (WHERE status = 'revoked')::BIGINT,
        COUNT(*) FILTER (WHERE status = 'expired')::BIGINT,
        AVG(updated_at - created_at),
        COUNT(DISTINCT issuer_id)::BIGINT
    FROM certificate_system.certificates;
END;
$$ LANGUAGE plpgsql;
