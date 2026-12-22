"""One MySQL transaction per request, including the matching audit records."""
import os
from contextlib import contextmanager
from flask import g, has_request_context, request
from werkzeug.exceptions import BadRequest
import mysql.connector
from dotenv import load_dotenv

load_dotenv()


def get_connection():
    return mysql.connector.connect(
        host=os.getenv("DB_HOST", "127.0.0.1"),
        port=int(os.getenv("DB_PORT", "3306")),
        user=os.getenv("DB_USER", "ipl_app"),
        password=os.getenv("DB_PASSWORD", ""),
        database=os.getenv("DB_NAME", "IPL_DB"),
        connection_timeout=6,
        charset="utf8mb4",
    )


def attach_transactions(app):
    @app.after_request
    def finish(response):
        conn = g.get("connection")
        if conn is not None:
            if response.status_code < 400:
                conn.commit()
            else:
                conn.rollback()
        return response

    @app.teardown_request
    def close(error):
        conn = g.pop("connection", None)
        if conn is not None:
            try:
                if error is not None:
                    conn.rollback()
            finally:
                conn.close()


@contextmanager
def cursor():
    standalone = not has_request_context()
    if standalone:
        conn = get_connection()
    else:
        if "connection" not in g:
            g.connection = get_connection()
        conn = g.connection
    try:
        with conn.cursor(dictionary=True, buffered=True) as cur:
            yield cur
        if standalone:
            conn.commit()
    finally:
        if standalone:
            conn.close()


def query(sql, params=None, fetchone=False):
    with cursor() as cur:
        cur.execute(sql, params or ())
        return cur.fetchone() if fetchone else cur.fetchall()


def execute(sql, params=None):
    with cursor() as cur:
        cur.execute(sql, params or ())
        return cur.lastrowid


def call_procedure(proc_name, args=()):
    with cursor() as cur:
        cur.callproc(proc_name, args)
        return [result.fetchall() for result in cur.stored_results()]


def positive_int(key, default, maximum=200):
    value = request.args.get(key, default, type=int)
    if key in request.args and request.args.get(key, type=int) is None:
        raise BadRequest(f"{key} must be an integer")
    if value is None or not 1 <= value <= maximum:
        raise BadRequest(f"{key} must be between 1 and {maximum}")
    return value


def paginate(sql, params, order):
    """Keep the original list response for callers that don't request pages."""
    if not {"page", "per_page"}.intersection(request.args):
        return query(sql + order, params)
    page = positive_int("page", 1, 1000000)
    size = positive_int("per_page", 20)
    n = query(f"SELECT COUNT(*) AS n FROM ({sql}) AS filtered", params, True)["n"]
    rows = query(sql + order + " LIMIT %s OFFSET %s", [*params, size, (page - 1) * size])
    return dict(data=rows, total=n, page=page, total_pages=(n + size - 1) // size)
