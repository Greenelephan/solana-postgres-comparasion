import psycopg2
import json
import hashlib
import random
import time
import statistics
import threading
import queue
from datetime import datetime, timedelta
from concurrent.futures import ThreadPoolExecutor
import matplotlib.pyplot as plt
import seaborn as sns
import pandas as pd

class CertificateSystemTest:
    def __init__(self):
        self.conn = self.connect_to_db()
        self.results = {
            'performance': {},
            'security': {},
            'costs': {},
            'query_performance': {}
        }
        self.setup_test_environment()

    def connect_to_db(self):
        return psycopg2.connect(
            dbname="certificates",
            user="certadmin",
            password="secure_password",
            host="localhost",
            port="5432"
        )

    def setup_test_environment(self):
        cursor = self.conn.cursor()
        # Create test users with different roles
        cursor.execute("""
            INSERT INTO certificate_system.users (name, public_key, role)
            VALUES 
                ('Test Issuer', 'pk_issuer', 'issuer'),
                ('Test Admin', 'pk_admin', 'admin'),
                ('Test Verifier', 'pk_verifier', 'verifier')
            ON CONFLICT (public_key) DO NOTHING
            RETURNING id
        """)
        self.conn.commit()
        self.user_ids = cursor.fetchall()

    def create_certificate(self, cert_id, issuer_id, issued_to_id, document_hash, expiry_date, signature, metadata):
        cursor = self.conn.cursor()
        try:
            cursor.execute(
                "SELECT certificate_system.create_certificate(%s, %s, %s, %s, %s, %s, %s)",
                (cert_id, issuer_id, issued_to_id, document_hash, expiry_date, signature, json.dumps(metadata))
            )
            result = cursor.fetchone()[0]
            self.conn.commit()
            return result
        except Exception as e:
            self.conn.rollback()
            print(f"Error creating certificate: {e}")
            return None

    def verify_certificate(self, cert_id):
        cursor = self.conn.cursor()
        cursor.execute(
            "SELECT * FROM certificate_system.verify_certificate(%s)",
            (cert_id,)
        )
        return cursor.fetchone()

    def revoke_certificate(self, cert_id, revoked_by):
        cursor = self.conn.cursor()
        try:
            cursor.execute(
                "SELECT certificate_system.revoke_certificate(%s, %s)",
                (cert_id, revoked_by)
            )
            result = cursor.fetchone()[0]
            self.conn.commit()
            return result
        except Exception as e:
            self.conn.rollback()
            print(f"Error revoking certificate: {e}")
            return False

    def verify_hash_chain(self):
        cursor = self.conn.cursor()
        cursor.execute("SELECT * FROM certificate_system.verify_hash_chain_integrity()")
        return cursor.fetchone()

    def get_certificate_stats(self):
        cursor = self.conn.cursor()
        cursor.execute("SELECT * FROM certificate_system.get_certificate_stats()")
        return cursor.fetchone()

    def run_performance_tests(self):
        print("\n=== Running Performance Tests ===")
        
        # Test 1: Basic Operation Performance
        operation_times = {
            'create': [],
            'verify': [],
            'revoke': []
        }

        for _ in range(100):
            # Create
            start_time = time.time()
            cert_id = f"cert-{int(time.time())}-{random.randint(1000, 9999)}"
            self.create_certificate(
                cert_id, self.user_ids[0][0], self.user_ids[1][0],
                hashlib.sha256(f"doc-{cert_id}".encode()).hexdigest(),
                datetime.now() + timedelta(days=365),
                hashlib.sha256(f"sig-{cert_id}".encode()).hexdigest(),
                {"test": "data"}
            )
            operation_times['create'].append(time.time() - start_time)

            # Verify
            start_time = time.time()
            self.verify_certificate(cert_id)
            operation_times['verify'].append(time.time() - start_time)

            # Revoke
            start_time = time.time()
            self.revoke_certificate(cert_id, self.user_ids[0][0])
            operation_times['revoke'].append(time.time() - start_time)

        # Calculate statistics
        for operation, times in operation_times.items():
            self.results['performance'][operation] = {
                'mean': statistics.mean(times),
                'median': statistics.median(times),
                'std_dev': statistics.stdev(times) if len(times) > 1 else 0
            }

        # Test 2: Concurrent Operations
        def concurrent_operation():
            cert_id = f"cert-{int(time.time())}-{random.randint(1000, 9999)}"
            return self.create_certificate(
                cert_id, self.user_ids[0][0], self.user_ids[1][0],
                hashlib.sha256(f"doc-{cert_id}".encode()).hexdigest(),
                datetime.now() + timedelta(days=365),
                hashlib.sha256(f"sig-{cert_id}".encode()).hexdigest(),
                {"test": "data"}
            )

        concurrent_times = []
        for num_threads in [1, 2, 4, 8, 16]:
            start_time = time.time()
            with ThreadPoolExecutor(max_workers=num_threads) as executor:
                list(executor.map(lambda _: concurrent_operation(), range(100)))
            concurrent_times.append((num_threads, time.time() - start_time))

        self.results['performance']['concurrent'] = concurrent_times

    def run_security_tests(self):
        print("\n=== Running Security Tests ===")
        
        # Test 1: Unauthorized Access
        cert_id = f"cert-{int(time.time())}-{random.randint(1000, 9999)}"
        self.create_certificate(
            cert_id, self.user_ids[0][0], self.user_ids[1][0],
            hashlib.sha256(f"doc-{cert_id}".encode()).hexdigest(),
            datetime.now() + timedelta(days=365),
            hashlib.sha256(f"sig-{cert_id}".encode()).hexdigest(),
            {"test": "data"}
        )

        # Try to revoke with unauthorized user
        try:
            self.revoke_certificate(cert_id, self.user_ids[2][0])  # Verifier trying to revoke
            self.results['security']['unauthorized_revoke'] = False
        except Exception as e:
            self.results['security']['unauthorized_revoke'] = True

        # Test 2: Data Tampering Detection
        cursor = self.conn.cursor()
        try:
            cursor.execute(
                "UPDATE certificate_system.certificates SET document_hash = %s WHERE id = %s",
                (f"tampered_{random.randint(1000, 9999)}", cert_id)
            )
            self.conn.commit()
            self.results['security']['tampering_detected'] = False
        except Exception as e:
            self.results['security']['tampering_detected'] = True

        # Test 3: Hash Chain Integrity
        self.results['security']['hash_chain_integrity'] = self.verify_hash_chain()[0]

    def run_cost_analysis(self):
        print("\n=== Running Cost Analysis ===")
        
        # Calculate storage costs
        cursor = self.conn.cursor()
        cursor.execute("""
            SELECT pg_size_pretty(pg_total_relation_size('certificate_system.certificates')),
                   pg_size_pretty(pg_total_relation_size('certificate_system.hash_chain')),
                   pg_size_pretty(pg_total_relation_size('certificate_system.certificate_history'))
        """)
        storage_sizes = cursor.fetchone()

        # Estimate costs (example values)
        storage_cost_per_gb = 0.10  # $0.10 per GB per month
        compute_cost_per_hour = 0.50  # $0.50 per hour
        network_cost_per_gb = 0.09  # $0.09 per GB

        self.results['costs'] = {
            'storage_sizes': storage_sizes,
            'estimated_monthly_costs': {
                'storage': sum(float(size.split()[0]) for size in storage_sizes if size) * storage_cost_per_gb / 1024,
                'compute': compute_cost_per_hour * 24 * 30,
                'network': network_cost_per_gb * 100  # Assuming 100GB monthly transfer
            }
        }

    def run_query_performance_tests(self):
        print("\n=== Running Query Performance Tests ===")
        
        # Create test data
        for i in range(1000):
            cert_id = f"cert-{int(time.time())}-{i}"
            self.create_certificate(
                cert_id, self.user_ids[0][0], self.user_ids[1][0],
                hashlib.sha256(f"doc-{cert_id}".encode()).hexdigest(),
                datetime.now() + timedelta(days=365),
                hashlib.sha256(f"sig-{cert_id}".encode()).hexdigest(),
                {"degree": f"Computer Science {i % 5}", "grade": chr(65 + (i % 5))}
            )

        # Test different query patterns
        cursor = self.conn.cursor()
        query_times = {}

        # Test 1: Simple lookup
        start_time = time.time()
        cursor.execute("SELECT * FROM certificate_system.certificates WHERE id = %s", (cert_id,))
        query_times['simple_lookup'] = time.time() - start_time

        # Test 2: Complex query with joins
        start_time = time.time()
        cursor.execute("""
            SELECT c.*, u.name as issuer_name
            FROM certificate_system.certificates c
            JOIN certificate_system.users u ON c.issuer_id = u.id
            WHERE c.status = 'valid'
            AND c.issue_date > %s
        """, (datetime.now() - timedelta(days=30),))
        query_times['complex_query'] = time.time() - start_time

        # Test 3: Aggregation query
        start_time = time.time()
        cursor.execute("""
            SELECT status, COUNT(*)
            FROM certificate_system.certificates
            GROUP BY status
        """)
        query_times['aggregation'] = time.time() - start_time

        self.results['query_performance'] = query_times

    def generate_report(self):
        print("\n=== Generating Test Report ===")
        
        # Create performance plots
        plt.figure(figsize=(15, 10))
        
        # Operation times
        plt.subplot(2, 2, 1)
        operations = list(self.results['performance'].keys())[:3]
        times = [self.results['performance'][op]['mean'] for op in operations]
        plt.bar(operations, times)
        plt.title('Average Operation Times')
        plt.ylabel('Time (seconds)')

        # Concurrent operations
        plt.subplot(2, 2, 2)
        threads, times = zip(*self.results['performance']['concurrent'])
        plt.plot(threads, times, marker='o')
        plt.title('Concurrent Operations Performance')
        plt.xlabel('Number of Threads')
        plt.ylabel('Total Time (seconds)')

        # Query performance
        plt.subplot(2, 2, 3)
        queries = list(self.results['query_performance'].keys())
        times = list(self.results['query_performance'].values())
        plt.bar(queries, times)
        plt.title('Query Performance')
        plt.ylabel('Time (seconds)')
        plt.xticks(rotation=45)

        # Cost breakdown
        plt.subplot(2, 2, 4)
        costs = self.results['costs']['estimated_monthly_costs']
        plt.pie(costs.values(), labels=costs.keys(), autopct='%1.1f%%')
        plt.title('Monthly Cost Breakdown')

        plt.tight_layout()
        plt.savefig('postgres_test_results.png')

        # Print summary
        print("\n=== Test Results Summary ===")
        print("\nPerformance Metrics:")
        for operation, metrics in self.results['performance'].items():
            if operation != 'concurrent':
                print(f"{operation}: {metrics['mean']:.4f}s (mean)")

        print("\nSecurity Test Results:")
        for test, result in self.results['security'].items():
            print(f"{test}: {'Passed' if result else 'Failed'}")

        print("\nCost Analysis:")
        print(f"Estimated Monthly Costs: ${sum(self.results['costs']['estimated_monthly_costs'].values()):.2f}")

        print("\nQuery Performance:")
        for query, time in self.results['query_performance'].items():
            print(f"{query}: {time:.4f}s")

    def cleanup(self):
        cursor = self.conn.cursor()
        cursor.execute("""
            DELETE FROM certificate_system.certificate_history;
            DELETE FROM certificate_system.hash_chain;
            DELETE FROM certificate_system.certificates;
            DELETE FROM certificate_system.users;
        """)
        self.conn.commit()
        self.conn.close()

if __name__ == "__main__":
    test = CertificateSystemTest()
    try:
        test.run_performance_tests()
        test.run_security_tests()
        test.run_cost_analysis()
        test.run_query_performance_tests()
        test.generate_report()
    finally:
        test.cleanup()
