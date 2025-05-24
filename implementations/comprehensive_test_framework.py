#!/usr/bin/env python3
"""
Comprehensive Testing Framework for Digital Certification Comparison

This framework measures:
1. Security Models (Immutability, Access Control, Audit Trails)
2. Concurrent Processing (Throughput, Latency under load)
3. Cost Efficiency (Resource usage, Storage costs)
4. Query Performance (Read/Write operations, Complex queries)
"""

import subprocess
import time
import json
import threading
import statistics
from datetime import datetime, timedelta
from concurrent.futures import ThreadPoolExecutor, as_completed
import sys
import os

class PostgreSQLTester:
    def __init__(self, container_name, db_name, schema_prefix, port):
        self.container_name = container_name
        self.db_name = db_name
        self.schema_prefix = schema_prefix
        self.port = port
        self.results = {
            'security': {},
            'performance': {},
            'cost': {},
            'query_performance': {}
        }

    def execute_sql(self, query, return_output=True):
        """Execute SQL query and return result"""
        cmd = [
            'docker', 'exec', self.container_name,
            'psql', '-U', 'certadmin', '-d', self.db_name,
            '-c', query
        ]
        
        try:
            if return_output:
                result = subprocess.run(cmd, capture_output=True, text=True, timeout=30)
                return result.stdout, result.stderr, result.returncode
            else:
                subprocess.run(cmd, capture_output=True, timeout=30)
                return None, None, 0
        except subprocess.TimeoutExpired:
            return None, "Timeout", 1

    def test_security_model(self):
        """Test security features: access control, immutability, audit trails"""
        print(f"Testing security model for {self.schema_prefix}...")
        
        # Test 1: Access Control
        print("  - Testing access control...")
        unauthorized_query = f"SELECT {self.schema_prefix}.revoke_certificate('test-unauthorized', 999)"
        stdout, stderr, returncode = self.execute_sql(unauthorized_query)
        
        self.results['security']['access_control'] = {
            'unauthorized_access_blocked': returncode != 0,
            'error_message': stderr if stderr else None
        }

        # Test 2: Audit Trail Completeness
        print("  - Testing audit trail...")
        audit_query = f"""
        SELECT COUNT(*) as log_entries 
        FROM {self.schema_prefix}.certificate_{'log' if 'default' in self.schema_prefix else 'history'}
        """
        stdout, stderr, returncode = self.execute_sql(audit_query)
        
        if returncode == 0 and stdout:
            log_count = int(stdout.split('\n')[2].strip()) if len(stdout.split('\n')) > 2 else 0
            self.results['security']['audit_trail'] = {
                'log_entries_count': log_count,
                'audit_trail_exists': log_count > 0
            }

        # Test 3: Data Integrity (for security-enhanced version)
        if 'security' in self.schema_prefix:
            print("  - Testing hash chain integrity...")
            integrity_query = f"SELECT * FROM {self.schema_prefix}.verify_hash_chain_integrity()"
            stdout, stderr, returncode = self.execute_sql(integrity_query)
            
            if returncode == 0 and stdout:
                lines = stdout.strip().split('\n')
                if len(lines) > 2:
                    data_line = lines[2].strip()
                    is_valid = 't' in data_line.split('|')[0]
                    self.results['security']['hash_chain_integrity'] = {
                        'is_valid': is_valid,
                        'verification_available': True
                    }

    def test_concurrent_processing(self, num_threads=10, operations_per_thread=20):
        """Test concurrent processing capabilities"""
        print(f"Testing concurrent processing ({num_threads} threads, {operations_per_thread} ops each)...")
        
        def create_certificate_worker(thread_id):
            """Worker function for concurrent certificate creation"""
            thread_times = []
            for i in range(operations_per_thread):
                cert_id = f"concurrent-{thread_id}-{i}-{int(time.time())}"
                
                if 'default' in self.schema_prefix:
                    query = f"""
                    SELECT {self.schema_prefix}.create_certificate(
                        '{cert_id}', 1, 2, 
                        'hash{i}{thread_id}', 
                        CURRENT_TIMESTAMP + INTERVAL '1 year'
                    )
                    """
                else:
                    query = f"""
                    SELECT {self.schema_prefix}.create_certificate(
                        '{cert_id}', 1, 2, 
                        'hash{i}{thread_id}', 
                        CURRENT_TIMESTAMP + INTERVAL '1 year',
                        'sig{i}{thread_id}',
                        '{{"thread": {thread_id}, "op": {i}}}'::jsonb
                    )
                    """
                
                start_time = time.time()
                self.execute_sql(query, return_output=False)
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
            query = f"SELECT COUNT(*) FROM {self.schema_prefix}.certificates"
            start_time = time.time()
            self.execute_sql(query, return_output=False)
            read_times.append(time.time() - start_time)
        
        # Test 2: Complex join queries
        complex_query_times = []
        for i in range(20):
            if 'default' in self.schema_prefix:
                query = f"""
                SELECT c.id, u1.name as issuer, u2.name as recipient, c.status
                FROM {self.schema_prefix}.certificates c
                JOIN {self.schema_prefix}.users u1 ON c.issuer_id = u1.id
                JOIN {self.schema_prefix}.users u2 ON c.issued_to_id = u2.id
                WHERE c.status = 'valid'
                """
            else:
                query = f"""
                SELECT c.id, u1.name as issuer, u2.name as recipient, c.status, c.metadata
                FROM {self.schema_prefix}.certificates c
                JOIN {self.schema_prefix}.users u1 ON c.issuer_id = u1.id
                JOIN {self.schema_prefix}.users u2 ON c.issued_to_id = u2.id
                WHERE c.status = 'valid' AND c.metadata IS NOT NULL
                """
            
            start_time = time.time()
            self.execute_sql(query, return_output=False)
            complex_query_times.append(time.time() - start_time)
        
        self.results['query_performance'] = {
            'simple_read_avg_ms': statistics.mean(read_times) * 1000,
            'simple_read_median_ms': statistics.median(read_times) * 1000,
            'complex_query_avg_ms': statistics.mean(complex_query_times) * 1000,
            'complex_query_median_ms': statistics.median(complex_query_times) * 1000
        }

    def test_cost_efficiency(self):
        """Test resource usage and storage costs"""
        print("Testing cost efficiency...")
        
        # Get database size
        size_query = f"""
        SELECT 
            pg_size_pretty(pg_total_relation_size('{self.schema_prefix}.certificates')) as cert_size,
            pg_size_pretty(pg_total_relation_size('{self.schema_prefix}.users')) as users_size,
            pg_size_pretty(pg_database_size('{self.db_name}')) as total_db_size
        """
        stdout, stderr, returncode = self.execute_sql(size_query)
        
        if returncode == 0 and stdout:
            lines = stdout.strip().split('\n')
            if len(lines) > 2:
                data_line = lines[2].strip().split('|')
                if len(data_line) >= 3:
                    self.results['cost']['storage'] = {
                        'certificates_table_size': data_line[0].strip(),
                        'users_table_size': data_line[1].strip(),
                        'total_database_size': data_line[2].strip()
                    }

        # Count total records
        count_query = f"SELECT COUNT(*) FROM {self.schema_prefix}.certificates"
        stdout, stderr, returncode = self.execute_sql(count_query)
        
        if returncode == 0 and stdout:
            lines = stdout.strip().split('\n')
            if len(lines) > 2:
                cert_count = int(lines[2].strip())
                self.results['cost']['record_count'] = cert_count

    def run_all_tests(self):
        """Run all test suites"""
        print(f"\n=== Testing {self.schema_prefix.upper()} Implementation ===")
        
        self.test_security_model()
        self.test_concurrent_processing()
        self.test_query_performance()
        self.test_cost_efficiency()
        
        return self.results

def generate_comparison_report(default_results, enhanced_results):
    """Generate a comprehensive comparison report"""
    report = {
        'timestamp': datetime.now().isoformat(),
        'comparison': {
            'security': {},
            'performance': {},
            'cost': {},
            'query_performance': {}
        }
    }
    
    # Security comparison
    report['comparison']['security'] = {
        'default_has_access_control': default_results.get('security', {}).get('access_control', {}).get('unauthorized_access_blocked', False),
        'enhanced_has_access_control': enhanced_results.get('security', {}).get('access_control', {}).get('unauthorized_access_blocked', False),
        'enhanced_has_hash_chain': enhanced_results.get('security', {}).get('hash_chain_integrity', {}).get('verification_available', False),
        'audit_trail_comparison': {
            'default_entries': default_results.get('security', {}).get('audit_trail', {}).get('log_entries_count', 0),
            'enhanced_entries': enhanced_results.get('security', {}).get('audit_trail', {}).get('log_entries_count', 0)
        }
    }
    
    # Performance comparison
    default_perf = default_results.get('performance', {}).get('concurrent_processing', {})
    enhanced_perf = enhanced_results.get('performance', {}).get('concurrent_processing', {})
    
    if default_perf and enhanced_perf:
        report['comparison']['performance'] = {
            'throughput_comparison': {
                'default_ops_per_sec': default_perf.get('throughput_ops_per_second', 0),
                'enhanced_ops_per_sec': enhanced_perf.get('throughput_ops_per_second', 0),
                'performance_overhead_ratio': enhanced_perf.get('throughput_ops_per_second', 1) / default_perf.get('throughput_ops_per_second', 1)
            },
            'latency_comparison': {
                'default_avg_latency_ms': default_perf.get('average_latency_ms', 0),
                'enhanced_avg_latency_ms': enhanced_perf.get('average_latency_ms', 0),
                'latency_overhead_ms': enhanced_perf.get('average_latency_ms', 0) - default_perf.get('average_latency_ms', 0)
            }
        }
    
    # Query performance comparison
    default_query = default_results.get('query_performance', {})
    enhanced_query = enhanced_results.get('query_performance', {})
    
    if default_query and enhanced_query:
        report['comparison']['query_performance'] = {
            'simple_read_overhead_ms': enhanced_query.get('simple_read_avg_ms', 0) - default_query.get('simple_read_avg_ms', 0),
            'complex_query_overhead_ms': enhanced_query.get('complex_query_avg_ms', 0) - default_query.get('complex_query_avg_ms', 0)
        }
    
    return report

def main():
    """Main testing function"""
    print("=== Digital Certification Comparison Framework ===")
    print("Thesis: Empirische Evaluation von Solana-Smart-Contracts gegenüber PostgreSQL")
    print("Testing PostgreSQL implementations...\n")
    
    # Initialize testers
    default_tester = PostgreSQLTester(
        'postgres-default-postgres-1',
        'certificates_default',
        'certificate_default',
        '5433'
    )
    
    enhanced_tester = PostgreSQLTester(
        'postgres-security-enhanced-postgres-1',
        'certificates',
        'certificate_system',
        '5432'
    )
    
    # Run tests
    default_results = default_tester.run_all_tests()
    enhanced_results = enhanced_tester.run_all_tests()
    
    # Generate comparison report
    comparison_report = generate_comparison_report(default_results, enhanced_results)
    
    # Save results
    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    
    with open(f'test_results_{timestamp}.json', 'w') as f:
        json.dump({
            'default_implementation': default_results,
            'security_enhanced_implementation': enhanced_results,
            'comparison_report': comparison_report
        }, f, indent=2)
    
    # Print summary
    print("\n=== COMPARISON SUMMARY ===")
    print(f"Results saved to: test_results_{timestamp}.json")
    
    # Security summary
    print("\n1. SECURITY MODEL COMPARISON:")
    print(f"   Default - Access Control: {default_results.get('security', {}).get('access_control', {}).get('unauthorized_access_blocked', 'N/A')}")
    print(f"   Enhanced - Access Control: {enhanced_results.get('security', {}).get('access_control', {}).get('unauthorized_access_blocked', 'N/A')}")
    print(f"   Enhanced - Hash Chain Integrity: {enhanced_results.get('security', {}).get('hash_chain_integrity', {}).get('is_valid', 'N/A')}")
    
    # Performance summary
    if 'performance' in default_results and 'performance' in enhanced_results:
        default_throughput = default_results['performance']['concurrent_processing']['throughput_ops_per_second']
        enhanced_throughput = enhanced_results['performance']['concurrent_processing']['throughput_ops_per_second']
        overhead = (enhanced_throughput / default_throughput) if default_throughput > 0 else 0
        
        print(f"\n2. PERFORMANCE COMPARISON:")
        print(f"   Default Throughput: {default_throughput:.2f} ops/sec")
        print(f"   Enhanced Throughput: {enhanced_throughput:.2f} ops/sec")
        print(f"   Security Overhead: {(1-overhead)*100:.1f}% performance reduction")
    
    print(f"\n3. NEXT STEPS FOR SOLANA COMPARISON:")
    print(f"   - Use similar metrics for Solana smart contract testing")
    print(f"   - Measure transaction costs in SOL")
    print(f"   - Compare consensus mechanisms vs database ACID properties")
    print(f"   - Analyze decentralization vs centralized database trade-offs")

if __name__ == "__main__":
    main() 