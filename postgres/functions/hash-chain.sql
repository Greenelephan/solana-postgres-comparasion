CREATE OR REPLACE FUNCTION calculate_hash(data TEXT) RETURNS VARCHAR(255) AS $$
BEGIN
    RETURN encode(sha256(data::bytea), 'hex');
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION add_to_blockchain(data_json JSONB) RETURNS INTEGER AS $$
DECLARE
    v_prev_hash VARCHAR(255);
    v_data_hash VARCHAR(255);
    v_block_id INTEGER;
BEGIN
    -- Get hash of a previous block
    SELECT previous_hash INTO v_prev_hash FROM blockchain_simulation
    ORDER BY block_id DESC LIMIT 1;

    -- If this is a first block, use zero-block hash
    IF v_prev_hash IS NULL THEN
        v_prev_hash := repeat('0', 64);
    END IF;

    -- Calculate a hash of actual data
    v_data_hash := calculate_hash(v_prev_hash || data_json::text);

    -- Add a new block to the chain
    INSERT INTO blockchain_simulation (previous_hash, data_hash)
    VALUES (v_prev_hash, v_data_hash)
    RETURNING block_id INTO v_block_id;

    RETURN v_block_id;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION log_certificate_changes() RETURNS TRIGGER AS $$
DECLARE
    v_old_data JSONB := NULL;
    v_new_data JSONB := NULL;
    v_change_type VARCHAR(50);
    v_change_id INTEGER;
BEGIN
    -- Determine a type of operation
    IF TG_OP = 'INSERT' THEN
        v_change_type := 'create';
        v_new_data := row_to_json(NEW)::jsonb;
    ELSIF TG_OP = 'UPDATE' THEN
        v_change_type := 'update';
        v_old_data := row_to_json(OLD)::jsonb;
        v_new_data := row_to_json(NEW)::jsonb;
    ELSIF TG_OP = 'DELETE' THEN
        v_change_type := 'delete';
        v_old_data := row_to_json(OLD)::jsonb;
    END IF;

    -- Write changes to the log
    INSERT INTO certificate_changes (
        certificate_id, change_type, old_value, new_value, changed_by
    ) VALUES (
        COALESCE(NEW.id, OLD.id),
        v_change_type,
        v_old_data,
        v_new_data,
        CASE
            WHEN v_change_type = 'create' THEN NEW.issuer_id
            WHEN v_change_type = 'update' THEN NEW.issuer_id
            ELSE OLD.issuer_id
        END
    ) RETURNING id INTO v_change_id;

    -- Add changes to the blockchain
    PERFORM add_to_blockchain(jsonb_build_object(
        'change_id', v_change_id,
        'certificate_id', COALESCE(NEW.id, OLD.id),
        'change_type', v_change_type,
        'timestamp', CURRENT_TIMESTAMP
    ));

    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER certificate_changes_trigger
AFTER INSERT OR UPDATE OR DELETE ON certificates
FOR EACH ROW EXECUTE FUNCTION log_certificate_changes();

CREATE OR REPLACE FUNCTION verify_blockchain_integrity() RETURNS TABLE (
    is_valid BOOLEAN,
    invalid_block_id INTEGER
) AS $$
DECLARE
    v_block RECORD;
    v_prev_hash VARCHAR(255) := repeat('0', 64);
    v_calculated_hash VARCHAR(255);
    v_is_valid BOOLEAN := TRUE;
    v_invalid_block INTEGER := NULL;
BEGIN
    -- Run through each block in the chain
    FOR v_block IN SELECT * FROM blockchain_simulation ORDER BY block_id ASC LOOP
        -- A previous_hash must be equal
        IF v_block.previous_hash != v_prev_hash THEN
            v_is_valid := FALSE;
            v_invalid_block := v_block.block_id;
            EXIT;
        END IF;

        -- Check hash of the data
        v_calculated_hash := calculate_hash(v_prev_hash ||
            (SELECT data_json::text FROM
                (SELECT jsonb_build_object(
                    'change_id', cc.id,
                    'certificate_id', cc.certificate_id,
                    'change_type', cc.change_type,
                    'timestamp', cc.changed_at
                ) as data_json FROM certificate_changes cc
                WHERE cc.id = v_block.block_id) as subq
            )
        );

        IF v_calculated_hash != v_block.data_hash THEN
            v_is_valid := FALSE;
            v_invalid_block := v_block.block_id;
            EXIT;
        END IF;

        -- Refresh previous_hash for the next iteration
        v_prev_hash := v_block.data_hash;
    END LOOP;

    is_valid := v_is_valid;
    invalid_block_id := v_invalid_block;
    RETURN NEXT;
END;
$$ LANGUAGE plpgsql;
