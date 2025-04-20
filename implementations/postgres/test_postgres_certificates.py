import psycopg2
import json
import hashlib
import random
import time
from datetime import datetime, timedelta

def connect_to_db():
    return psycopg2.connect(
        dbname="certificates",
        user="certadmin",
        password="secure_password",
        host="localhost",
        port="5432"
    )

def create_test_users(conn, num_users=5):
    cursor = conn.cursor()
    user_ids = []

    for i in range(num_users):
        name = f"Test User {i}"
        public_key = f"pk_{hashlib.sha256(name.encode()).hexdigest()[:16]}"

        cursor.execute(
            "INSERT INTO users (name, public_key) VALUES (%s, %s) RETURNING id",
            (name, public_key)
        )
        user_ids.append(cursor.fetchone()[0])

    conn.commit()
    return user_ids

def create_certificate(conn, cert_id, issuer_id, issued_to_id, document_hash, expiry_date, signature, metadata):
    cursor = conn.cursor()
    try:
        cursor.execute(
            "SELECT create_certificate(%s, %s, %s, %s, %s, %s, %s)",
            (cert_id, issuer_id, issued_to_id, document_hash, expiry_date, signature, json.dumps(metadata))
        )
        result = cursor.fetchone()[0]
        conn.commit()
        print(f"Сертификат создан с ID: {result}")
        return result
    except Exception as e:
        conn.rollback()
        print(f"Ошибка при создании сертификата: {e}")
        return None

def verify_certificate(conn, cert_id):
    cursor = conn.cursor()
    cursor.execute(
        "SELECT * FROM verify_certificate(%s)",
        (cert_id,)
    )
    result = cursor.fetchone()

    if result[0]:  # exists_flag
        print(f"Сертификат {cert_id} найден")
        print(f"Действителен: {'Да' if result[1] else 'Нет'}")
        print(f"Выдан: {result[2]} для: {result[3]}")
        print(f"Хеш документа: {result[4]}")
        print(f"Дата выдачи: {result[5]}")
        print(f"Срок действия до: {result[6] or 'Бессрочно'}")
        print(f"Статус: {result[7]}")
    else:
        print(f"Сертификат {cert_id} не найден")

    return result

def revoke_certificate(conn, cert_id, revoked_by):
    cursor = conn.cursor()
    try:
        cursor.execute(
            "SELECT revoke_certificate(%s, %s)",
            (cert_id, revoked_by)
        )
        result = cursor.fetchone()[0]
        conn.commit()
        print(f"Сертификат {cert_id} успешно отозван: {result}")
        return result
    except Exception as e:
        conn.rollback()
        print(f"Ошибка при отзыве сертификата: {e}")
        return False

def verify_blockchain_integrity(conn):
    cursor = conn.cursor()
    cursor.execute("SELECT * FROM verify_blockchain_integrity()")
    result = cursor.fetchone()

    if result[0]:  # is_valid
        print("Hash integrity is valid")
    else:
        print(f"Violation of hash chain integrity in a block {result[1]}")

    return result[0]

def simulate_data_tampering(conn, cert_id):
    cursor = conn.cursor()
    try:
        # Direct data modification bypassing functions
        cursor.execute(
            "UPDATE certificates SET document_hash = %s WHERE id = %s",
            (f"tampered_hash_{random.randint(1000, 9999)}", cert_id)
        )
        conn.commit()
        print(f"Attack simulation: data of a certificate {cert_id} has been changed directly")
        return True
    except Exception as e:
        conn.rollback()
        print(f"Error in attack simulation: {e}")
        return False

def run_tests():
    conn = connect_to_db()
    try:
        print("=== Test of functionality of digital certificates in PostgreSQL ===")

        print("\n1. Create test users")
        user_ids = create_test_users(conn)
        print(f"Users with ID: {user_ids} were created")

        print("\n2. Createa certificates")
        cert_ids = []
        for i in range(3):
            issuer_id = user_ids[0]  # First user as an issuer
            issued_to_id = user_ids[i+1] if i+1 < len(user_ids) else user_ids[1]
            cert_id = f"cert-{int(time.time())}-{i}"
            document_hash = hashlib.sha256(f"document-{i}".encode()).hexdigest()
            expiry_date = datetime.now() + timedelta(days=365) if i != 2 else None
            signature = hashlib.sha256(f"{issuer_id}-{issued_to_id}-{document_hash}".encode()).hexdigest()
            metadata = {
                "degree": f"Computer Science {i}",
                "grade": chr(65 + i),
                "university": "Tech University"
            }

            cert_id = create_certificate(
                conn, cert_id, issuer_id, issued_to_id, document_hash,
                expiry_date, signature, metadata
            )

            if cert_id:
                cert_ids.append(cert_id)

        print("\n3. Certificates verification")
        for cert_id in cert_ids:
            print(f"\nVerifying certificate {cert_id}")
            verify_certificate(conn, cert_id)

        print("\n4. Blockchain integrity verification")
        chain_valid = verify_blockchain_integrity(conn)
        assert chain_valid, "Blockchain integrity violation!"

        print("\n5. Certificate revocation")
        if cert_ids:
            revoke_certificate(conn, cert_ids[0], user_ids[0])
            verify_certificate(conn, cert_ids[0])

        print("\n6. Re-verifying hash chain integrity after revocation")
        chain_valid = verify_blockchain_integrity(conn)
        assert chain_valid, "Hash chain integrity violation after revocation!"

        print("\n7. Attack simulation")
        if cert_ids and len(cert_ids) > 1:
            simulate_data_tampering(conn, cert_ids[1])

            print("\n8. Verification of integrity violation detection")
            modified_cert = verify_certificate(conn, cert_ids[1])
            # The hash chain will not pick up this change, because the trigger was not triggered by a direct data change.
            print("I have seen nothing...")

            print("\n9. A proper way to change a certificate (commentar)")
            if cert_ids and len(cert_ids) > 2:
                revoke_certificate(conn, cert_ids[2], user_ids[0])
                verify_certificate(conn, cert_ids[2])

            print("\n10. Final hash-chain integrity verification")
            chain_valid = verify_blockchain_integrity(conn)
            print(f"Hash-chain is valid: {chain_valid}")
            # Direct manipulation is possible, this is a main disadvantage of cetralized systems

        print("\n=== Test is completed ===")

    finally:
        conn.close()

if __name__ == "__main__":
    run_tests()
