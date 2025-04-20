CREATE OR REPLACE FUNCTION create_certificate(
    p_id VARCHAR(100),
    p_issuer_id INTEGER,
    p_issued_to_id INTEGER,
    p_document_hash VARCHAR(255),
    p_expiry_date TIMESTAMP,
    p_signature VARCHAR(255),
    p_metadata JSONB
) RETURNS VARCHAR(100) AS $$
DECLARE
    v_result VARCHAR(100);
BEGIN
    -- Check if a cert with this id already exists
    IF EXISTS (SELECT 1 FROM certificates WHERE id = p_id) THEN
        RAISE EXCEPTION 'Certificate with the ID % already exists', p_id;
    END IF;

    -- Certificate insertion
    INSERT INTO certificates (
        id, issuer_id, issued_to_id, document_hash,
        issue_date, expiry_date, signature, metadata
    ) VALUES (
        p_id, p_issuer_id, p_issued_to_id, p_document_hash,
        CURRENT_TIMESTAMP, p_expiry_date, p_signature, p_metadata
    ) RETURNING id INTO v_result;

    RETURN v_result;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION verify_certificate(
    p_certificate_id VARCHAR(100)
) RETURNS TABLE (
    exists_flag BOOLEAN,
    is_valid BOOLEAN,
    issuer_id INTEGER,
    issued_to_id INTEGER,
    document_hash VARCHAR(255),
    issue_date TIMESTAMP,
    expiry_date TIMESTAMP,
    status VARCHAR(50)
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        TRUE as exists_flag,
        (status = 'valid' AND (expiry_date IS NULL OR expiry_date > CURRENT_TIMESTAMP)) as is_valid,
        c.issuer_id,
        c.issued_to_id,
        c.document_hash,
        c.issue_date,
        c.expiry_date,
        c.status
    FROM certificates c
    WHERE c.id = p_certificate_id;

    -- If the record not found, return a single line with exists_flag = FALSE
    IF NOT FOUND THEN
        RETURN QUERY SELECT
            FALSE, FALSE, NULL, NULL, NULL, NULL, NULL, NULL;
    END IF;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION revoke_certificate(
    p_certificate_id VARCHAR(100),
    p_revoked_by INTEGER
) RETURNS BOOLEAN AS $$
DECLARE
    v_issuer_id INTEGER;
BEGIN
    -- Get ID of an issuer
    SELECT issuer_id INTO v_issuer_id FROM certificates WHERE id = p_certificate_id;

    -- Check if a cert already exists
    IF v_issuer_id IS NULL THEN
        RAISE EXCEPTION 'Certificate with ID % does not exists', p_certificate_id;
    END IF;

    -- Check revocation rights (only an issuer can revoke)
    IF v_issuer_id != p_revoked_by THEN
        RAISE EXCEPTION 'Only an issuer can revoke a certificate';
    END IF;

    -- Check if a cert is already revoked
    IF EXISTS (SELECT 1 FROM certificates WHERE id = p_certificate_id AND status = 'revoked') THEN
        RAISE EXCEPTION 'A certificate is already revoked';
    END IF;

    -- Refresh a certificate status
    UPDATE certificates SET
        status = 'revoked',
        last_updated = CURRENT_TIMESTAMP
    WHERE id = p_certificate_id;

    RETURN TRUE;
END;
$$ LANGUAGE plpgsql;
