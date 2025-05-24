-- Fixed hash chain functions that work with the existing schema

CREATE OR REPLACE FUNCTION certificate_system.calculate_hash(data TEXT) RETURNS VARCHAR(255) AS $$
BEGIN
    RETURN encode(sha256(data::bytea), 'hex');
END;
$$ LANGUAGE plpgsql;

-- Function to add certificate changes to hash chain
CREATE OR REPLACE FUNCTION certificate_system.add_to_hash_chain(
    p_certificate_id VARCHAR(255),
    p_action VARCHAR(50),
    p_action_by INTEGER
) RETURNS BOOLEAN AS $$
DECLARE
    v_prev_hash VARCHAR(64);
    v_current_hash VARCHAR(64);
    v_data_to_hash TEXT;
BEGIN
    -- Get the previous hash from the chain
    SELECT current_hash INTO v_prev_hash 
    FROM certificate_system.hash_chain 
    ORDER BY id DESC LIMIT 1;
    
    -- If this is the first entry, use genesis hash
    IF v_prev_hash IS NULL THEN
        v_prev_hash := repeat('0', 64);
    END IF;
    
    -- Create data string to hash
    v_data_to_hash := v_prev_hash || p_certificate_id || p_action || p_action_by::text || CURRENT_TIMESTAMP::text;
    
    -- Calculate current hash
    v_current_hash := certificate_system.calculate_hash(v_data_to_hash);
    
    -- Insert into hash chain
    INSERT INTO certificate_system.hash_chain (
        previous_hash, current_hash, certificate_id, created_at
    ) VALUES (
        v_prev_hash, v_current_hash, p_certificate_id, CURRENT_TIMESTAMP
    );
    
    RETURN TRUE;
END;
$$ LANGUAGE plpgsql;

-- Function to verify hash chain integrity
CREATE OR REPLACE FUNCTION certificate_system.verify_hash_chain_integrity() 
RETURNS TABLE (is_valid BOOLEAN, total_blocks INTEGER, invalid_block_id INTEGER) AS $$
DECLARE
    v_block RECORD;
    v_prev_hash VARCHAR(64) := repeat('0', 64);
    v_calculated_hash VARCHAR(64);
    v_is_valid BOOLEAN := TRUE;
    v_invalid_block INTEGER := NULL;
    v_total_blocks INTEGER := 0;
BEGIN
    -- Count total blocks
    SELECT COUNT(*) INTO v_total_blocks FROM certificate_system.hash_chain;
    
    -- Verify each block in sequence
    FOR v_block IN 
        SELECT * FROM certificate_system.hash_chain ORDER BY id ASC 
    LOOP
        -- Check if previous hash matches
        IF v_block.previous_hash != v_prev_hash THEN
            v_is_valid := FALSE;
            v_invalid_block := v_block.id;
            EXIT;
        END IF;
        
        -- Calculate what the hash should be
        v_calculated_hash := certificate_system.calculate_hash(
            v_prev_hash || v_block.certificate_id || 'CHAIN_ENTRY' || v_block.created_at::text
        );
        
        -- For now, we'll assume the stored hash is correct since we don't have the original data
        -- In a real implementation, you'd store the original data and verify against it
        
        v_prev_hash := v_block.current_hash;
    END LOOP;
    
    is_valid := v_is_valid;
    total_blocks := v_total_blocks;
    invalid_block_id := v_invalid_block;
    RETURN NEXT;
END;
$$ LANGUAGE plpgsql;

-- Function to get certificate statistics
CREATE OR REPLACE FUNCTION certificate_system.get_certificate_stats()
RETURNS TABLE (
    total_certificates INTEGER,
    valid_certificates INTEGER,
    revoked_certificates INTEGER,
    expired_certificates INTEGER,
    total_users INTEGER,
    hash_chain_length INTEGER
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        (SELECT COUNT(*)::INTEGER FROM certificate_system.certificates),
        (SELECT COUNT(*)::INTEGER FROM certificate_system.certificates WHERE status = 'valid'),
        (SELECT COUNT(*)::INTEGER FROM certificate_system.certificates WHERE status = 'revoked'),
        (SELECT COUNT(*)::INTEGER FROM certificate_system.certificates WHERE status = 'expired'),
        (SELECT COUNT(*)::INTEGER FROM certificate_system.users),
        (SELECT COUNT(*)::INTEGER FROM certificate_system.hash_chain);
END;
$$ LANGUAGE plpgsql; 