CREATE TABLE users (
  id SERIAL PRIMARY KEY,
  name VARCHAR(255) NOT NULL,
  public_key VARCHAR(255) UNIQUE
);

CREATE TABLE certificates (
  id VARCHAR(100) PRIMARY KEY,
  issuer_id INTEGER REFERENCES users(id),
  issued_to_id INTEGER REFERENCES users(id),
  document_hash VARCHAR(255) NOT NULL,
  issue_date TIMESTAMP NOT NULL,
  expiry_date TIMESTAMP,
  signature VARCHAR(255) NOT NULL,
  status VARCHAR(50) DEFAULT 'valid',
  metadata JSONB,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Changelog to keep data unchangable
CREATE TABLE certificate_changes (
  id SERIAL PRIMARY KEY,
  certificate_id VARCHAR(100) REFERENCES certificates(id),
  change_type VARCHAR(50) NOT NULL,
  old_value JSONB,
  new_value JSONB,
  changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  changed_by INTEGER REFERENCES users(id)
);

-- Hash-chain for consistancy
CREATE TABLE blockchain_simulation (
  block_id SERIAL PRIMARY KEY,
  previous_hash VARCHAR(255),
  data_hash VARCHAR(255) NOT NULL,
  timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
