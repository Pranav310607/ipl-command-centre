import mysql.connector
from mysql.connector import Error
from dotenv import load_dotenv
import os

load_dotenv()

def get_connection():
    """Create and return a new MySQL connection."""
    try:
        conn = mysql.connector.connect(
            host=os.getenv("DB_HOST", "localhost"),
            port=int(os.getenv("DB_PORT", 3306)),
            user=os.getenv("DB_USER", "root"),
            password=os.getenv("DB_PASSWORD", ""),
            database=os.getenv("DB_NAME", "IPL_DB"),
            connection_timeout=10
        )
        return conn
    except Error as e:
        raise ConnectionError(f"Database connection failed: {str(e)}")


def query(sql, params=None, fetchone=False):
    """Run a SELECT query and return results as dicts."""
    conn = get_connection()
    cursor = conn.cursor(dictionary=True)
    try:
        cursor.execute(sql, params or ())
        if fetchone:
            return cursor.fetchone()
        return cursor.fetchall()
    finally:
        cursor.close()
        conn.close()


def execute(sql, params=None):
    """Run an INSERT / UPDATE / DELETE and return lastrowid."""
    conn = get_connection()
    cursor = conn.cursor()
    try:
        cursor.execute(sql, params or ())
        conn.commit()
        return cursor.lastrowid
    finally:
        cursor.close()
        conn.close()


def call_procedure(proc_name, args=()):
    """Call a stored procedure and return a list of result-sets."""
    conn = get_connection()
    cursor = conn.cursor(dictionary=True)
    results = []
    try:
        cursor.callproc(proc_name, args)
        for result in cursor.stored_results():
            results.append(result.fetchall())
        conn.commit()
        return results
    finally:
        cursor.close()
        conn.close()
