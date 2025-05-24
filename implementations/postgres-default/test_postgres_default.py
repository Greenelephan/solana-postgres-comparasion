import psycopg2
import hashlib
import random
import time
from datetime import datetime, timedelta

class CertificateSystemDefaultTest:
    def __init__(self):
        self.conn = psycopg2.connect(
            dbname="certificates_default",
            user="certadmin",
            password="secure_password",
            host="localhost",
            port="5433"
        )
        self.setup_test_environment()

    def setup_test_environment(self):
        cursor = self.conn.cursor()
        # Create test users
        cursor.execute("""
            INSERT INTO certificate_default.users (name, role)
            VALUES 
                ('Test Issuer', 'issuer'),
                ('Test Admin', 'admin'),
                ('Test Verifier', 'verifier')
            ON CONFLICT DO NOTHING
            RETURNING id
        """)
        self.conn.commit()
        cursor.execute("SELECT id FROM certificate_default.users ORDER BY id")
        self.user_ids = [row[0] for row in cursor.fetchall()]

    def create_certificate(self, cert_id, issuer_id, issued_to_id, document_hash, expiry_date):
        cursor = self.conn.cursor()
        try:
            cursor.execute(
                "SELECT certificate_default.create_certificate(%s, %s, %s, %s, %s)",
                (cert_id, issuer_id, issued_to_id, document_hash, expiry_date)
            )
            self.conn.commit()
            return True
        except Exception as e:
            self.conn.rollback()
            print(f"Error creating certificate: {e}")
            return False

    def verify_certificate(self, cert_id):
        cursor = self.conn.cursor()
        cursor.execute(
            "SELECT * FROM certificate_default.verify_certificate(%s)",
            (cert_id,)
        )
        return cursor.fetchone()

    def revoke_certificate(self, cert_id, revoked_by):
        cursor = self.conn.cursor()
        try:
            cursor.execute(
                "SELECT certificate_default.revoke_certificate(%s, %s)",
                (cert_id, revoked_by)
            )
            self.conn.commit()
            return True
        except Exception as e:
            self.conn.rollback()
            print(f"Error revoking certificate: {e}")
            return False

    def show_logs(self, cert_id):
        cursor = self.conn.cursor()
        cursor.execute(
            "SELECT action, action_by, old_status, new_status, old_document_hash, new_document_hash, action_date FROM certificate_default.certificate_log WHERE certificate_id = %s ORDER BY action_date",
            (cert_id,)
        )
        for row in cursor.fetchall():
            print(row)

    def test_overwrite(self, cert_id):
        cursor = self.conn.cursor()
        # Overwrite document_hash directly (simulating tampering)
        cursor.execute(
            "UPDATE certificate_default.certificates SET document_hash = %s WHERE id = %s",
            (f"tampered_{random.randint(1000,9999)}", cert_id)
        )
        self.conn.commit()
        print(f"Certificate {cert_id} document_hash overwritten!")

    def run(self):
        print("\n=== Default Implementation Test ===")
        cert_id = f"cert-{int(time.time())}-{random.randint(1000,9999)}"
        issuer_id = self.user_ids[0]
        issued_to_id = self.user_ids[2]
        expiry_date = datetime.now() + timedelta(days=365)
        document_hash = hashlib.sha256(f"doc-{cert_id}".encode()).hexdigest()

        print("Creating certificate...")
        self.create_certificate(cert_id, issuer_id, issued_to_id, document_hash, expiry_date)
        print("Verifying certificate...")
        print(self.verify_certificate(cert_id))
        print("Revoking certificate...")
        self.revoke_certificate(cert_id, issuer_id)
        print("Certificate log:")
        self.show_logs(cert_id)
        print("Overwriting certificate data (simulating tampering)...")
        self.test_overwrite(cert_id)
        print("Certificate log after tampering:")
        self.show_logs(cert_id)

if __name__ == "__main__":
    test = CertificateSystemDefaultTest()
    test.run() 