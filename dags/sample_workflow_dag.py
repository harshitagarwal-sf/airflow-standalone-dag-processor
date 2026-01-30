"""
Sample Workflow DAG for Airflow Standalone Demo
This DAG demonstrates a more comprehensive workflow with multiple tasks
"""

from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.bash import BashOperator
from airflow.operators.python import PythonOperator
from airflow.operators.empty import EmptyOperator

default_args = {
    'owner': 'airflow',
    'depends_on_past': False,
    'email_on_failure': False,
    'email_on_retry': False,
    'retries': 2,
    'retry_delay': timedelta(minutes=1),
}

def process_data(**context):
    """Simulate data processing."""
    import time
    print(f"Processing data for execution date: {context['execution_date']}")
    print(f"Task instance: {context['ti'].task_id}")
    time.sleep(2)  # Simulate processing time
    return f"Data processed successfully at {datetime.now()}"

def validate_results(**context):
    """Validate processing results."""
    print("Validating results...")
    print(f"Previous task output: {context['ti'].xcom_pull(task_ids='process_data')}")
    return "Validation passed"

with DAG(
    'sample_workflow',
    default_args=default_args,
    description='A sample workflow DAG demonstrating task dependencies',
    schedule_interval=timedelta(hours=1),  # Run every hour
    start_date=datetime(2024, 1, 1),
    catchup=False,
    tags=['sample', 'workflow', 'demo'],
) as dag:

    # Start task
    start = EmptyOperator(
        task_id='start',
    )

    # Data extraction task
    extract_data = BashOperator(
        task_id='extract_data',
        bash_command='echo "Extracting data..." && sleep 3 && echo "Data extraction complete"',
    )

    # Data processing task
    process_data_task = PythonOperator(
        task_id='process_data',
        python_callable=process_data,
    )

    # Validation task
    validate = PythonOperator(
        task_id='validate_results',
        python_callable=validate_results,
    )

    # Multiple parallel tasks
    task_a = BashOperator(
        task_id='task_a',
        bash_command='echo "Task A completed"',
    )

    task_b = BashOperator(
        task_id='task_b',
        bash_command='echo "Task B completed"',
    )

    task_c = BashOperator(
        task_id='task_c',
        bash_command='echo "Task C completed"',
    )

    # Final task
    end = EmptyOperator(
        task_id='end',
    )

    # Define task dependencies
    start >> extract_data >> process_data_task >> validate
    validate >> [task_a, task_b, task_c] >> end
