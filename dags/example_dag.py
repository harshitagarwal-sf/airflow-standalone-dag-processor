"""
Example DAG for Airflow Standalone Demo
Analogous to: airflow-example-dags/ and health-check-dags/
"""

from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.bash import BashOperator
from airflow.operators.python import PythonOperator

default_args = {
    'owner': 'airflow',
    'depends_on_past': False,
    'email_on_failure': False,
    'email_on_retry': False,
    'retries': 1,
    'retry_delay': timedelta(minutes=5),
}

def print_context(**context):
    """Print the Airflow context."""
    print(f"Execution Date: {context['execution_date']}")
    print(f"DAG Run: {context['dag_run']}")
    print(f"Task Instance: {context['ti']}")
    return "Context printed successfully"

with DAG(
    'example_dag',
    default_args=default_args,
    description='A simple example DAG',
    schedule_interval=timedelta(days=1),
    start_date=datetime(2024, 1, 1),
    catchup=False,
    tags=['example', 'demo'],
) as dag:

    t1 = BashOperator(
        task_id='print_date',
        bash_command='date',
    )

    t2 = PythonOperator(
        task_id='print_context',
        python_callable=print_context,
    )

    t3 = BashOperator(
        task_id='sleep',
        depends_on_past=False,
        bash_command='sleep 5',
        retries=3,
    )

    t1 >> [t2, t3]
