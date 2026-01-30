"""
Simple DAG that prints Hello World.
"""

from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.bash import BashOperator

with DAG(
    'hello_world_dag',
    default_args={
        'owner': 'airflow',
        'retries': 1,
        'retry_delay': timedelta(minutes=1),
    },
    description='A simple DAG that prints Hello World',
    schedule_interval=timedelta(days=1),
    start_date=datetime(2024, 1, 1),
    catchup=False,
    tags=['example', 'hello'],
) as dag:

    BashOperator(
        task_id='print_hello_world',
        bash_command='echo "Hello World"',
        dag=dag,
    )
