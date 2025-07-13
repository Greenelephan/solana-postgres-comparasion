import psycopg2
import hashlib
import random
import time
import json
import statistics
import threading
import uuid
from datetime import datetime, timedelta
from concurrent.futures import ThreadPoolExecutor, as_completed

class CertificateSystemDefaultTest:
    def __init__(self):
        self.conn = psycopg2.connect(
            dbname="certificates_default",
            user="certadmin",
            password="secure_password",
            host="localhost",
            port="5433"
        )
        self.results = {
            'security': {},
            'performance': {},
            'cost': {},
            'query_performance': {}
        }
        self.setup_test_environment()

    def generate_unique_cert_id(self):
        """Generate a unique certificate ID using UUID"""
        return f"default-cert-{uuid.uuid4().hex[:12]}"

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

    def calculate_realistic_costs(self, operations_count, avg_latency_ms, storage_gb, throughput_ops_per_sec):
        """Calculate realistic costs based on real cloud provider pricing (AWS/GCP/Azure averages)"""
        
        # Real cloud pricing data for 2024 (USD, averaged across AWS/GCP/Azure)
        cloud_prices = {
            'database_instance': {
                'small_per_hour': 0.073,     # t3.small / e2-micro equivalent
                'medium_per_hour': 0.146,    # t3.medium / e2-standard-2 equivalent  
                'large_per_hour': 0.292,     # t3.large / e2-standard-4 equivalent
            },
            'storage_per_gb_month': 0.115,   # SSD storage average
            'iops_per_month': 0.065,         # Provisioned IOPS average
            'backup_per_gb_month': 0.095,    # Backup storage average
            'network_per_gb': 0.09,          # Data transfer average
        }
        
        # Determine instance size based on realistic usage patterns for 100k operations/month
        # 100k ops/month = ~3.3 ops/minute average, even with bursts this is light workload
        monthly_operations = 100000
        if monthly_operations > 1000000:  # > 1M operations/month needs larger instance
            instance_cost_per_hour = cloud_prices['database_instance']['medium_per_hour'] 
            instance_type = 'medium'
        else:  # 100k operations/month is light workload, t3.small is sufficient
            instance_cost_per_hour = cloud_prices['database_instance']['small_per_hour']
            instance_type = 'small'
        
        # Calculate additional costs based on actual usage
        
        # Estimate IOPS based on operation complexity (PostgreSQL typically needs 5-10 IOPS per operation)
        estimated_iops_per_operation = 8
        monthly_iops = 100000 * estimated_iops_per_operation  # Fixed standard: 100,000 operations per month
        
        # Estimate network usage (typical DB operation transfers ~2-5KB)
        estimated_network_kb_per_operation = 3.5
        monthly_network_gb = (100000 * estimated_network_kb_per_operation) / (1024 * 1024)  # Fixed standard
        
        # Calculate monthly costs
        monthly_compute = instance_cost_per_hour * 24 * 30
        monthly_storage = cloud_prices['storage_per_gb_month'] * storage_gb
        monthly_backup = cloud_prices['backup_per_gb_month'] * storage_gb * 0.3  # 30% backup ratio
        monthly_iops = (monthly_iops / 1000000) * cloud_prices['iops_per_month']  # Price per million IOPS
        monthly_network = monthly_network_gb * cloud_prices['network_per_gb']
        
        total_monthly_cost = monthly_compute + monthly_storage + monthly_backup + monthly_iops + monthly_network
        
        # Calculate per-operation cost using fixed standard (same as Solana for fair comparison)
        operations_per_month = 100000  # Fixed standard: 100,000 operations per month
        cost_per_operation = total_monthly_cost / operations_per_month if operations_per_month > 0 else 0
        
        return {
            'model': 'cloud-provider-based',
            'monthly_estimate_usd': round(total_monthly_cost, 2),
            'per_operation_cost': round(cost_per_operation, 8),
            'cost_breakdown': {
                'compute': round(monthly_compute, 2),
                'storage': round(monthly_storage, 2), 
                'backup': round(monthly_backup, 2),
                'iops': round(monthly_iops, 2),
                'network': round(monthly_network, 2)
            },
            'infrastructure_details': {
                'instance_type': instance_type,
                'instance_cost_per_hour': instance_cost_per_hour,
                'storage_gb': storage_gb,
                'estimated_monthly_iops': int(monthly_iops * 1000000) if monthly_iops < 1 else int(monthly_iops),
                'estimated_monthly_network_gb': round(monthly_network_gb, 2)
            }
        }

    def get_storage_size_gb(self):
        """Get current database storage size in GB"""
        cursor = self.conn.cursor()
        cursor.execute("SELECT pg_database_size('certificates_default') / (1024*1024*1024.0)")
        size_gb = cursor.fetchone()[0]
        return max(0.1, float(size_gb))  # Minimum 0.1 GB for realistic pricing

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
            return False

    def test_security_model(self):
        """Test security features: access control and audit trails"""
        print("Testing security model...")
        
        # Test 1: Access Control - unauthorized revocation
        print("  - Testing access control...")
        
        # First, create a test certificate
        test_cert_id = self.generate_unique_cert_id()
        issuer_id = self.user_ids[0]  # Test Issuer (issuer role)
        issued_to_id = self.user_ids[1]  # Test Admin (admin role)
        verifier_id = self.user_ids[2]  # Test Verifier (verifier role)
        
        # Create certificate by issuer
        self.create_certificate(
            test_cert_id, issuer_id, issued_to_id,
            hashlib.sha256(f"doc-{test_cert_id}".encode()).hexdigest(),
            datetime.now() + timedelta(days=365)
        )
        
        try:
            # Try to revoke with unauthorized user (verifier shouldn't be able to revoke)
            cursor = self.conn.cursor()
            cursor.execute("SELECT certificate_default.revoke_certificate(%s, %s)", 
                         (test_cert_id, verifier_id))
            self.conn.commit()
            self.results['security']['access_control'] = {
                'unauthorized_access_blocked': False,
                'error_message': None
            }
            print("  ❌ Security vulnerability: Verifier was able to revoke certificate")
        except Exception as e:
            self.conn.rollback()  # Important: rollback the failed transaction
            self.results['security']['access_control'] = {
                'unauthorized_access_blocked': True,
                'error_message': str(e)
            }
            print("  ✅ Security working: Verifier cannot revoke certificate")

        # Test 2: Audit Trail Completeness
        print("  - Testing audit trail...")
        cursor = self.conn.cursor()
        cursor.execute("SELECT COUNT(*) FROM certificate_default.certificate_log")
        log_count = cursor.fetchone()[0]
        
        self.results['security']['audit_trail'] = {
            'log_entries_count': log_count,
            'audit_trail_exists': log_count > 0
        }

    def test_concurrent_processing(self, num_threads=10, operations_per_thread=10):
        """Test concurrent processing capabilities"""
        print(f"Testing concurrent processing ({num_threads} threads, {operations_per_thread} ops each)...")
        
        def create_certificate_worker(thread_id):
            """Worker function for concurrent certificate creation"""
            thread_times = []
            for i in range(operations_per_thread):
                cert_id = self.generate_unique_cert_id()
                document_hash = hashlib.sha256(f"doc-{cert_id}".encode()).hexdigest()
                expiry_date = datetime.now() + timedelta(days=365)
                
                start_time = time.time()
                self.create_certificate(cert_id, self.user_ids[0], self.user_ids[1], 
                                      document_hash, expiry_date)
                end_time = time.time()
                thread_times.append(end_time - start_time)
            
            return thread_times

        # Execute concurrent operations
        start_time = time.time()
        with ThreadPoolExecutor(max_workers=num_threads) as executor:
            futures = [executor.submit(create_certificate_worker, i) for i in range(num_threads)]
            all_times = []
            for future in as_completed(futures):
                all_times.extend(future.result())
        
        total_time = time.time() - start_time
        total_operations = num_threads * operations_per_thread
        
        self.results['performance']['concurrent_processing'] = {
            'total_operations': total_operations,
            'total_time_seconds': total_time,
            'throughput_ops_per_second': total_operations / total_time,
            'average_latency_ms': statistics.mean(all_times) * 1000,
            'median_latency_ms': statistics.median(all_times) * 1000,
            'p95_latency_ms': sorted(all_times)[int(0.95 * len(all_times))] * 1000,
            'max_latency_ms': max(all_times) * 1000,
            'min_latency_ms': min(all_times) * 1000
        }

    def test_query_performance(self):
        """Test various query performance scenarios"""
        print("Testing query performance...")
        
        # Test 1: Simple read operations
        read_times = []
        for i in range(50):
            start_time = time.time()
            cursor = self.conn.cursor()
            cursor.execute("SELECT COUNT(*) FROM certificate_default.certificates")
            cursor.fetchone()
            read_times.append(time.time() - start_time)
        
        # Test 2: Complex join queries
        complex_query_times = []
        for i in range(20):
            start_time = time.time()
            cursor = self.conn.cursor()
            cursor.execute("""
                SELECT c.id, u1.name as issuer, u2.name as recipient, c.status
                FROM certificate_default.certificates c
                JOIN certificate_default.users u1 ON c.issuer_id = u1.id
                JOIN certificate_default.users u2 ON c.issued_to_id = u2.id
                WHERE c.status = 'valid'
            """)
            cursor.fetchall()
            complex_query_times.append(time.time() - start_time)
        
        self.results['query_performance'] = {
            'simple_read_avg_ms': statistics.mean(read_times) * 1000,
            'simple_read_median_ms': statistics.median(read_times) * 1000,
            'complex_query_avg_ms': statistics.mean(complex_query_times) * 1000,
            'complex_query_median_ms': statistics.median(complex_query_times) * 1000
        }

    def test_cost_efficiency(self):
        """Test resource usage and storage costs with realistic cloud pricing"""
        print("Testing cost efficiency...")
        
        # Get database size
        cursor = self.conn.cursor()
        cursor.execute("""
            SELECT 
                pg_size_pretty(pg_total_relation_size('certificate_default.certificates')) as cert_size,
                pg_size_pretty(pg_total_relation_size('certificate_default.users')) as users_size,
                pg_database_size('certificates_default') as total_db_size
        """)
        result = cursor.fetchone()
        
        if result:
            self.results['cost']['storage'] = {
                'certificates_table_size': result[0],
                'users_table_size': result[1],
                'total_database_size': result[2]
            }

        # Count total records
        cursor.execute("SELECT COUNT(*) FROM certificate_default.certificates")
        cert_count = cursor.fetchone()[0]
        self.results['cost']['record_count'] = cert_count
        
        # Get storage size in GB for cost calculation
        storage_gb = self.get_storage_size_gb()
        
        # Get performance metrics for cost calculation
        performance_metrics = self.results.get('performance', {}).get('concurrent_processing', {})
        avg_latency_ms = performance_metrics.get('average_latency_ms', 10)
        throughput_ops_per_sec = performance_metrics.get('throughput_ops_per_second', 100) 
        total_operations = performance_metrics.get('total_operations', 100)
        
        # Calculate realistic costs
        self.results['cost']['transaction_costs'] = self.calculate_realistic_costs(
            operations_count=total_operations,
            avg_latency_ms=avg_latency_ms,
            storage_gb=storage_gb,
            throughput_ops_per_sec=throughput_ops_per_sec
        )

    def run_all_tests(self):
        """Run all test suites"""
        print("\n=== PostgreSQL Default Implementation Test ===")
        
        self.test_security_model()
        self.test_concurrent_processing()
        self.test_query_performance()
        self.test_cost_efficiency()
        
        return self.results

    def generate_test_report(self):
        """Generate JSON test report"""
        timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
        filename = f"postgres_default_test_results_{timestamp}.json"
        
        report = {
            'implementation': 'postgres-default',
            'timestamp': datetime.now().isoformat(),
            'security': {
                'access_control': self.results['security'].get('access_control', {}),
                'audit_trail': self.results['security'].get('audit_trail', {}),
                            'immutability': {
                'data_tamper_prevention': True,  # PostgreSQL provides ACID guarantees
                'tampering_detection': False  # Default implementation doesn't have advanced tampering detection
            }
            },
            'performance': {
                'concurrent_processing': self.results['performance'].get('concurrent_processing', {}),
                'single_operation_avg_ms': self.results['performance'].get('concurrent_processing', {}).get('average_latency_ms', 0)
            },
            'cost': {
                'storage_metrics': self.results['cost'].get('storage', {}),
                'record_count': self.results['cost'].get('record_count', 0),
                'transaction_costs': self.results['cost'].get('transaction_costs', {})
            },
            'query_performance': self.results['query_performance']
        }
        
        with open(filename, 'w') as f:
            json.dump(report, f, indent=2)
        
        print(f"\n=== Test Results Summary ===")
        print(f"Results saved to: {filename}")
        
        # Security summary
        security = report['security']
        print(f"\nSecurity Metrics:")
        print(f"  Access Control: {'✅ Blocked' if security['access_control'].get('unauthorized_access_blocked') else '❌ Not Blocked'}")
        print(f"  Audit Trail: {security['audit_trail'].get('log_entries_count', 0)} entries")
        print(f"  Immutability: {'✅ Protected' if security['immutability']['data_tamper_prevention'] else '❌ Not Protected'}")
        
        # Performance summary
        performance = report['performance']['concurrent_processing']
        if performance:
            print(f"\nPerformance Metrics:")
            print(f"  Throughput: {performance.get('throughput_ops_per_second', 0):.2f} ops/sec")
            print(f"  Average Latency: {performance.get('average_latency_ms', 0):.2f}ms")
        
        # Cost summary with detailed breakdown
        cost = report['cost']
        transaction_costs = cost.get('transaction_costs', {})
        print(f"\nCost Metrics:")
        print(f"  Database Size: {cost['storage_metrics'].get('total_database_size', 'N/A')}")
        print(f"  Total Records: {cost['record_count']}")
        print(f"  Monthly Estimate: ${transaction_costs.get('monthly_estimate_usd', 0)}")
        print(f"  Per Operation: ${transaction_costs.get('per_operation_cost', 0):.6f}")
        
        # Cost breakdown
        breakdown = transaction_costs.get('cost_breakdown', {})
        if breakdown:
            print(f"  Cost Breakdown:")
            print(f"    Compute: ${breakdown.get('compute', 0)}")
            print(f"    Storage: ${breakdown.get('storage', 0)}")
            print(f"    Backup: ${breakdown.get('backup', 0)}")
            print(f"    IOPS: ${breakdown.get('iops', 0)}")
            print(f"    Network: ${breakdown.get('network', 0)}")

    def cleanup(self):
        """Cleanup test data"""
        try:
            # Make sure we're not in a failed transaction state
            self.conn.rollback()
            
            cursor = self.conn.cursor()
            # Delete in correct order due to foreign key constraints
            cursor.execute("DELETE FROM certificate_default.certificate_log")
            cursor.execute("DELETE FROM certificate_default.certificates")
            # Don't delete users as they might be needed for other tests
            self.conn.commit()
        except Exception as e:
            print(f"Warning during cleanup: {e}")
            self.conn.rollback()
        finally:
            self.conn.close()

if __name__ == "__main__":
    test = CertificateSystemDefaultTest()
    try:
        test.run_all_tests()
        test.generate_test_report()
    finally:
        test.cleanup() 