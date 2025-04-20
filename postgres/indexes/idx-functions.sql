CREATE INDEX idx_certificates_issuer_id ON certificates(issuer_id);
CREATE INDEX idx_certificates_issued_to_id ON certificates(issued_to_id);
CREATE INDEX idx_certificates_status ON certificates(status);
CREATE INDEX idx_certificates_issue_date ON certificates(issue_date);
CREATE INDEX idx_certificates_document_hash ON certificates(document_hash);
