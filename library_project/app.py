from flask import Flask, render_template, request, redirect, url_for, flash, session
from werkzeug.security import check_password_hash, generate_password_hash
import psycopg2
from psycopg2.extras import RealDictCursor

app = Flask(__name__)
app.secret_key = "library-secret-key"   # needed for flash messages and login


# ---------- DATABASE HELPERS ----------
def get_connection():
    return psycopg2.connect(
        host="localhost", port=5432,
        database="library_db",
        user="postgres", password="12345678"
    )

def run_query(sql, params=None, fetch="all", commit=False):
    """Run one SQL query. fetch = 'all', 'one' or None."""
    conn = get_connection()
    try:
        cur = conn.cursor(cursor_factory=RealDictCursor)
        cur.execute(sql, params)
        result = None
        if fetch == "all":
            result = cur.fetchall()
        elif fetch == "one":
            result = cur.fetchone()
        if commit:
            conn.commit()
        return result
    except psycopg2.Error:
        conn.rollback()
        raise
    finally:
        conn.close()

def run_many(statements):
    """Run several queries together. All succeed or none do."""
    conn = get_connection()
    try:
        cur = conn.cursor()
        for sql, params in statements:
            cur.execute(sql, params)
        conn.commit()
    except psycopg2.Error:
        conn.rollback()
        raise
    finally:
        conn.close()


# ---------- LOGIN SYSTEM ----------
READER_PAGES = {"login", "logout", "static", "list_books", "my_books"}

@app.before_request
def check_login():
    page = request.endpoint
    if page in ("login", "register", "static"):
        return
    if "user_id" not in session:
        return redirect(url_for("login"))
    if session["role"] == "reader" and page not in READER_PAGES:
        flash("You do not have permission to open that page.", "error")
        return redirect(url_for("list_books"))

@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        username = request.form["username"].strip()
        password = request.form["password"]
        role = request.form["role"]
        user = run_query(
            "SELECT * FROM users WHERE username=%s AND role=%s",
            (username, role), "one")
        if user and check_password_hash(user["password_hash"], password):
            session["user_id"] = user["user_id"]
            session["username"] = user["username"]
            session["role"] = user["role"]
            session["member_id"] = user["member_id"]
            if user["role"] == "admin":
                return redirect(url_for("dashboard"))
            return redirect(url_for("list_books"))
        flash("Wrong username, password or role.", "error")
    return render_template("login.html")

@app.route("/register", methods=["GET", "POST"])
def register():
    if request.method == "POST":
        full_name = request.form["full_name"].strip()
        phone = request.form["phone"].strip()
        student_id = request.form["student_id"].strip()
        password = request.form["password"]
        confirm = request.form["confirm"]

        if len(password) < 6:
            flash("Password must be at least 6 characters.", "error")
        elif password != confirm:
            flash("The two passwords do not match.", "error")
        else:
            try:
                # one query that saves the member AND the login account together
                run_query(
                    "WITH new_member AS ("
                    "  INSERT INTO members (full_name, phone, student_id) "
                    "  VALUES (%s, %s, %s) RETURNING member_id) "
                    "INSERT INTO users (username, password_hash, role, member_id) "
                    "SELECT %s, %s, 'reader', member_id FROM new_member",
                    (full_name, phone, student_id,
                     student_id, generate_password_hash(password)),
                    fetch=None, commit=True)
                flash("Registration successful. You can now log in.", "success")
                return redirect(url_for("login"))
            except psycopg2.Error:
                flash("This Student ID is already registered.", "error")
    return render_template("register.html")

@app.route("/logout")
def logout():
    session.clear()
    flash("You have been logged out.", "success")
    return redirect(url_for("login"))

@app.route("/my_books")
def my_books():
    rows = run_query(
        "SELECT * FROM v_issue_report WHERE member_id=%s ORDER BY issue_id DESC",
        (session.get("member_id"),))
    return render_template("my_books.html", issues=rows)


# ---------- DASHBOARD ----------
@app.route("/")
def dashboard():
    summary = run_query("SELECT * FROM v_library_summary", fetch="one")
    recent = run_query("SELECT * FROM v_issue_report ORDER BY issue_id DESC LIMIT 5")
    return render_template("dashboard.html", summary=summary, recent=recent)


# ---------- BOOKS ----------
@app.route("/books")
def list_books():
    q = request.args.get("q", "")
    rows = run_query(
        "SELECT * FROM books WHERE title ILIKE %s OR author ILIKE %s "
        "OR category ILIKE %s ORDER BY book_id",
        (f"%{q}%", f"%{q}%", f"%{q}%"))
    return render_template("books.html", books=rows, q=q)

@app.route("/books/add", methods=["GET", "POST"])
def add_book():
    if request.method == "POST":
        f = request.form
        copies = int(f.get("copies", 1))
        try:
            run_query(
                "INSERT INTO books (title, author, isbn, category, total_copies, available_copies) "
                "VALUES (%s,%s,%s,%s,%s,%s)",
                (f["title"], f["author"], f["isbn"] or None, f["category"], copies, copies),
                fetch=None, commit=True)
            flash("Book added successfully.", "success")
            return redirect(url_for("list_books"))
        except psycopg2.Error:
            flash("Could not add the book. The ISBN may already exist.", "error")
    return render_template("book_form.html", book=None)

@app.route("/books/edit/<int:book_id>", methods=["GET", "POST"])
def edit_book(book_id):
    if request.method == "POST":
        f = request.form
        copies = int(f.get("copies", 1))
        try:
            # available copies change by the same amount as the total
            run_query(
                "UPDATE books SET title=%s, author=%s, isbn=%s, category=%s, "
                "available_copies = available_copies + (%s - total_copies), "
                "status = CASE WHEN available_copies + (%s - total_copies) > 0 "
                "THEN 'Available' ELSE 'Issued' END, "
                "total_copies = %s "
                "WHERE book_id=%s",
                (f["title"], f["author"], f["isbn"] or None, f["category"],
                 copies, copies, copies, book_id),
                fetch=None, commit=True)
            flash("Book updated successfully.", "success")
            return redirect(url_for("list_books"))
        except psycopg2.Error:
            flash("Could not update the book. The ISBN may already exist, or the total "
                  "is lower than the number of copies currently issued.", "error")
    book = run_query("SELECT * FROM books WHERE book_id=%s", (book_id,), "one")
    return render_template("book_form.html", book=book)

@app.route("/books/delete/<int:book_id>", methods=["POST"])
def delete_book(book_id):
    pending = run_query(
        "SELECT COUNT(*) AS n FROM issues WHERE book_id=%s AND return_date IS NULL",
        (book_id,), "one")
    if pending["n"] > 0:
        flash("Some copies of this book are currently issued, so it cannot be deleted.", "error")
    else:
        run_query("DELETE FROM books WHERE book_id=%s", (book_id,), fetch=None, commit=True)
        flash("Book deleted.", "success")
    return redirect(url_for("list_books"))


# ---------- MEMBERS ----------
@app.route("/members")
def list_members():
    rows = run_query(
        "SELECT m.*, u.username FROM members m "
        "LEFT JOIN users u ON u.member_id = m.member_id "
        "ORDER BY m.member_id")
    return render_template("members.html", members=rows)

@app.route("/members/add", methods=["GET", "POST"])
def add_member():
    if request.method == "POST":
        f = request.form
        try:
            run_query(
                "INSERT INTO members (full_name, email, phone) VALUES (%s,%s,%s)",
                (f["full_name"], f["email"] or None, f["phone"]),
                fetch=None, commit=True)
            flash("Member added successfully.", "success")
            return redirect(url_for("list_members"))
        except psycopg2.Error:
            flash("Could not add the member. The email may already exist.", "error")
    return render_template("member_form.html", member=None)

@app.route("/members/edit/<int:member_id>", methods=["GET", "POST"])
def edit_member(member_id):
    if request.method == "POST":
        f = request.form
        try:
            run_query(
                "UPDATE members SET full_name=%s, email=%s, phone=%s WHERE member_id=%s",
                (f["full_name"], f["email"] or None, f["phone"], member_id),
                fetch=None, commit=True)
            flash("Member updated successfully.", "success")
            return redirect(url_for("list_members"))
        except psycopg2.Error:
            flash("Could not update the member. The email may already exist.", "error")
    member = run_query("SELECT * FROM members WHERE member_id=%s", (member_id,), "one")
    return render_template("member_form.html", member=member)

@app.route("/members/delete/<int:member_id>", methods=["POST"])
def delete_member(member_id):
    pending = run_query(
        "SELECT COUNT(*) AS n FROM issues WHERE member_id=%s AND return_date IS NULL",
        (member_id,), "one")
    if pending["n"] > 0:
        flash("This member has unreturned books and cannot be deleted.", "error")
    else:
        run_query("DELETE FROM members WHERE member_id=%s", (member_id,), fetch=None, commit=True)
        flash("Member deleted.", "success")
    return redirect(url_for("list_members"))


# ---------- ISSUE AND RETURN ----------
@app.route("/issue", methods=["GET", "POST"])
def issue_book():
    if request.method == "POST":
        book_id = request.form["book_id"]
        member_id = request.form["member_id"]
        days = int(request.form.get("days", 14))
        book = run_query("SELECT available_copies FROM books WHERE book_id=%s", (book_id,), "one")
        if not book or book["available_copies"] < 1:
            flash("No copies of this book are available.", "error")
        else:
            run_many([
                ("INSERT INTO issues (book_id, member_id, due_date) "
                 "VALUES (%s, %s, CURRENT_DATE + %s)", (book_id, member_id, days)),
                ("UPDATE books SET available_copies = available_copies - 1, "
                 "status = CASE WHEN available_copies - 1 > 0 THEN 'Available' ELSE 'Issued' END "
                 "WHERE book_id=%s", (book_id,)),
            ])
            flash("Book issued successfully.", "success")
            return redirect(url_for("list_issues"))
    books = run_query("SELECT * FROM v_available_books ORDER BY title")
    members = run_query("SELECT member_id, full_name FROM members ORDER BY full_name")
    return render_template("issue.html", books=books, members=members)

@app.route("/issues")
def list_issues():
    rows = run_query("SELECT * FROM v_issue_report ORDER BY issue_id DESC")
    return render_template("issues.html", issues=rows)

@app.route("/return/<int:issue_id>", methods=["POST"])
def return_book(issue_id):
    issue = run_query(
        "SELECT book_id FROM issues WHERE issue_id=%s AND return_date IS NULL",
        (issue_id,), "one")
    if issue:
        run_many([
            ("UPDATE issues SET return_date=CURRENT_DATE WHERE issue_id=%s", (issue_id,)),
            ("UPDATE books SET available_copies = available_copies + 1, status = 'Available' "
             "WHERE book_id=%s", (issue["book_id"],)),
        ])
        flash("Book returned successfully.", "success")
    else:
        flash("This book was already returned.", "error")
    return redirect(url_for("list_issues"))

@app.route("/pay_fine/<int:issue_id>", methods=["POST"])
def pay_fine(issue_id):
    run_query("UPDATE issues SET fine_paid=TRUE WHERE issue_id=%s",
              (issue_id,), fetch=None, commit=True)
    flash("Fine marked as paid.", "success")
    return redirect(url_for("list_issues"))


# ---------- REPORTS ----------
@app.route("/reports")
def reports():
    return render_template(
        "reports.html",
        summary=run_query("SELECT * FROM v_library_summary", fetch="one"),
        available=run_query("SELECT * FROM v_available_books"),
        issued=run_query("SELECT * FROM v_currently_issued"),
        returned=run_query("SELECT * FROM v_returned_books"),
        fined=run_query("SELECT * FROM v_fined_returned"),
        overdue=run_query("SELECT * FROM v_overdue_not_returned"),
    )


# ---------- START THE APP (must always be the LAST lines) ----------
if __name__ == "__main__":
    app.run(debug=True)