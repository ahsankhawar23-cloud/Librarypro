from werkzeug.security import generate_password_hash
from app import get_connection

print("Create the Admin account")
admin_user = input("Admin username: ")
admin_pass = input("Admin password: ")

print("\nCreate the Reader account (linked to member Ali Raza)")
reader_user = input("Reader username: ")
reader_pass = input("Reader password: ")

conn = get_connection()
cur = conn.cursor()

cur.execute(
    "INSERT INTO users (username, password_hash, role) VALUES (%s, %s, 'admin') "
    "ON CONFLICT (username) DO UPDATE SET password_hash = EXCLUDED.password_hash",
    (admin_user, generate_password_hash(admin_pass)))

cur.execute("SELECT member_id FROM members WHERE full_name = 'Ali Raza'")
row = cur.fetchone()
if row:
    cur.execute(
        "INSERT INTO users (username, password_hash, role, member_id) "
        "VALUES (%s, %s, 'reader', %s) "
        "ON CONFLICT (username) DO UPDATE SET password_hash = EXCLUDED.password_hash",
        (reader_user, generate_password_hash(reader_pass), row[0]))
    print("\nDone. Admin and Reader accounts created.")
else:
    print("\nAdmin created, but member Ali Raza was not found.")

conn.commit()
conn.close()