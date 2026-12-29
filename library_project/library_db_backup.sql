--
-- PostgreSQL database dump
--

\restrict ULC4vE5FNJMMbVa1NfRNskNFKP1dxh5uucitFtsQkdrrNMFaYgcjxv4YEPl3285

-- Dumped from database version 19.0
-- Dumped by pg_dump version 19.0

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: books; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.books (
    book_id integer NOT NULL,
    title character varying(150) NOT NULL,
    author character varying(100) NOT NULL,
    isbn character varying(20),
    category character varying(50),
    status character varying(20) DEFAULT 'Available'::character varying,
    total_copies integer DEFAULT 1 NOT NULL,
    available_copies integer DEFAULT 1 NOT NULL,
    CONSTRAINT chk_copies CHECK (((available_copies >= 0) AND (available_copies <= total_copies)))
);


ALTER TABLE public.books OWNER TO postgres;

--
-- Name: books_book_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.books_book_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.books_book_id_seq OWNER TO postgres;

--
-- Name: books_book_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.books_book_id_seq OWNED BY public.books.book_id;


--
-- Name: issues; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.issues (
    issue_id integer NOT NULL,
    book_id integer NOT NULL,
    member_id integer NOT NULL,
    issue_date date DEFAULT CURRENT_DATE NOT NULL,
    due_date date NOT NULL,
    return_date date,
    fine_paid boolean DEFAULT false
);


ALTER TABLE public.issues OWNER TO postgres;

--
-- Name: issues_issue_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.issues_issue_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.issues_issue_id_seq OWNER TO postgres;

--
-- Name: issues_issue_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.issues_issue_id_seq OWNED BY public.issues.issue_id;


--
-- Name: members; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.members (
    member_id integer NOT NULL,
    full_name character varying(100) NOT NULL,
    email character varying(100),
    phone character varying(20),
    joined_on date DEFAULT CURRENT_DATE,
    student_id character varying(30)
);


ALTER TABLE public.members OWNER TO postgres;

--
-- Name: members_member_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.members_member_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.members_member_id_seq OWNER TO postgres;

--
-- Name: members_member_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.members_member_id_seq OWNED BY public.members.member_id;


--
-- Name: users; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.users (
    user_id integer NOT NULL,
    username character varying(50) NOT NULL,
    password_hash character varying(255) NOT NULL,
    role character varying(10) NOT NULL,
    member_id integer,
    CONSTRAINT users_role_check CHECK (((role)::text = ANY ((ARRAY['admin'::character varying, 'reader'::character varying])::text[])))
);


ALTER TABLE public.users OWNER TO postgres;

--
-- Name: users_user_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.users_user_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.users_user_id_seq OWNER TO postgres;

--
-- Name: users_user_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.users_user_id_seq OWNED BY public.users.user_id;


--
-- Name: v_available_books; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.v_available_books AS
 SELECT book_id,
    title,
    author,
    isbn,
    category,
    available_copies
   FROM public.books
  WHERE (available_copies > 0);


ALTER VIEW public.v_available_books OWNER TO postgres;

--
-- Name: v_issue_report; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.v_issue_report AS
 SELECT i.issue_id,
    b.book_id,
    b.title AS book_title,
    m.member_id,
    m.full_name AS member_name,
    m.phone,
    i.issue_date,
    i.due_date,
    i.return_date,
        CASE
            WHEN (i.return_date IS NULL) THEN 'Not Returned'::text
            ELSE 'Returned'::text
        END AS return_state,
    GREATEST((COALESCE(i.return_date, CURRENT_DATE) - i.due_date), 0) AS days_late,
    (GREATEST((COALESCE(i.return_date, CURRENT_DATE) - i.due_date), 0) * 10) AS fine_amount,
    i.fine_paid
   FROM ((public.issues i
     JOIN public.books b ON ((b.book_id = i.book_id)))
     JOIN public.members m ON ((m.member_id = i.member_id)));


ALTER VIEW public.v_issue_report OWNER TO postgres;

--
-- Name: v_currently_issued; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.v_currently_issued AS
 SELECT issue_id,
    book_title,
    member_name,
    phone,
    issue_date,
    due_date,
    days_late,
    fine_amount
   FROM public.v_issue_report
  WHERE (return_state = 'Not Returned'::text);


ALTER VIEW public.v_currently_issued OWNER TO postgres;

--
-- Name: v_fined_returned; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.v_fined_returned AS
 SELECT issue_id,
    book_title,
    member_name,
    due_date,
    return_date,
    days_late,
    fine_amount,
    fine_paid
   FROM public.v_issue_report
  WHERE ((return_state = 'Returned'::text) AND (days_late > 0));


ALTER VIEW public.v_fined_returned OWNER TO postgres;

--
-- Name: v_overdue_not_returned; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.v_overdue_not_returned AS
 SELECT issue_id,
    book_title,
    member_name,
    phone,
    due_date,
    days_late,
    fine_amount
   FROM public.v_issue_report
  WHERE ((return_state = 'Not Returned'::text) AND (days_late > 0));


ALTER VIEW public.v_overdue_not_returned OWNER TO postgres;

--
-- Name: v_returned_books; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.v_returned_books AS
 SELECT issue_id,
    book_title,
    member_name,
    issue_date,
    due_date,
    return_date,
    days_late,
    fine_amount
   FROM public.v_issue_report
  WHERE (return_state = 'Returned'::text);


ALTER VIEW public.v_returned_books OWNER TO postgres;

--
-- Name: v_library_summary; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.v_library_summary AS
 SELECT ( SELECT count(*) AS count
           FROM public.books) AS total_books,
    ( SELECT COALESCE(sum(books.available_copies), (0)::bigint) AS "coalesce"
           FROM public.books) AS books_available,
    ( SELECT COALESCE(sum((books.total_copies - books.available_copies)), (0)::bigint) AS "coalesce"
           FROM public.books) AS books_issued,
    ( SELECT count(*) AS count
           FROM public.members) AS total_members,
    ( SELECT count(*) AS count
           FROM public.v_returned_books) AS issues_returned,
    ( SELECT count(*) AS count
           FROM public.v_currently_issued) AS issues_not_returned,
    ( SELECT count(*) AS count
           FROM public.v_fined_returned) AS late_returns_fined,
    ( SELECT count(*) AS count
           FROM public.v_overdue_not_returned) AS overdue_not_returned,
    ( SELECT COALESCE(sum(v_issue_report.fine_amount), (0)::bigint) AS "coalesce"
           FROM public.v_issue_report
          WHERE (v_issue_report.fine_paid = false)) AS total_unpaid_fines_rs,
    ( SELECT COALESCE(sum(books.total_copies), (0)::bigint) AS "coalesce"
           FROM public.books) AS total_copies;


ALTER VIEW public.v_library_summary OWNER TO postgres;

--
-- Name: books book_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.books ALTER COLUMN book_id SET DEFAULT nextval('public.books_book_id_seq'::regclass);


--
-- Name: issues issue_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.issues ALTER COLUMN issue_id SET DEFAULT nextval('public.issues_issue_id_seq'::regclass);


--
-- Name: members member_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.members ALTER COLUMN member_id SET DEFAULT nextval('public.members_member_id_seq'::regclass);


--
-- Name: users user_id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.users ALTER COLUMN user_id SET DEFAULT nextval('public.users_user_id_seq'::regclass);


--
-- Data for Name: books; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.books VALUES (3, 'The Alchemist', 'Paulo Coelho', '9780062315007', 'Fiction', 'Available', 3, 3);
INSERT INTO public.books VALUES (8, 'Flask Web Development', 'Miguel Grinberg', '9781491991732', 'Web Development', 'Available', 3, 3);
INSERT INTO public.books VALUES (9, 'Hands-On Machine Learning', 'Aurelien Geron', '9781492032649', 'Data Science', 'Available', 3, 3);
INSERT INTO public.books VALUES (10, 'The Pragmatic Programmer', 'Andrew Hunt', '9780135957059', 'Programming', 'Available', 3, 3);
INSERT INTO public.books VALUES (4, 'Introduction to Algorithms', 'Thomas Cormen', '9780262033848', 'Computer Science', 'Available', 3, 2);
INSERT INTO public.books VALUES (5, 'Python Crash Course', 'Eric Matthes', '9781593279288', 'Programming', 'Available', 3, 2);
INSERT INTO public.books VALUES (6, 'Data Science from Scratch', 'Joel Grus', '9781492041139', 'Data Science', 'Available', 3, 2);
INSERT INTO public.books VALUES (7, 'Atomic Habits', 'James Clear', '9780735211292', 'Self-Help', 'Available', 3, 2);
INSERT INTO public.books VALUES (13, 'Database System Concepts', 'Silberschatz', '9780078022159', 'Database', 'Available', 3, 2);
INSERT INTO public.books VALUES (11, 'Harry Potter', 'William Carl', '23443223', 'Entertainment', 'Available', 3, 3);
INSERT INTO public.books VALUES (22, 'Nice Little Things', 'Mike Arnold', '95363662676726', 'Spiritual', 'Available', 6, 6);
INSERT INTO public.books VALUES (23, 'Trumble of Tride ', 'Hanging Drick', '92345433764', 'Entertainment', 'Available', 1, 1);
INSERT INTO public.books VALUES (1, 'Clean Code', 'Robert C. Martin', '9780132350884', 'Programming', 'Available', 5, 4);


--
-- Data for Name: issues; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.issues VALUES (1, 1, 1, '2026-11-29', '2026-12-13', '2026-12-11', false);
INSERT INTO public.issues VALUES (2, 3, 3, '2026-11-24', '2026-12-08', '2026-12-08', false);
INSERT INTO public.issues VALUES (4, 8, 6, '2026-11-14', '2026-11-28', '2026-12-04', true);
INSERT INTO public.issues VALUES (5, 4, 1, '2026-12-09', '2026-12-23', NULL, false);
INSERT INTO public.issues VALUES (6, 7, 2, '2026-12-14', '2026-12-28', NULL, false);
INSERT INTO public.issues VALUES (7, 1, 3, '2026-12-16', '2026-12-30', NULL, false);
INSERT INTO public.issues VALUES (8, 5, 4, '2026-11-09', '2026-11-23', NULL, false);
INSERT INTO public.issues VALUES (9, 6, 5, '2026-11-27', '2026-12-11', NULL, true);
INSERT INTO public.issues VALUES (10, 13, 1, '2026-12-19', '2027-01-02', '2026-12-20', false);
INSERT INTO public.issues VALUES (11, 11, 11, '2026-12-20', '2027-01-03', '2026-12-20', false);


--
-- Data for Name: members; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.members VALUES (2, 'Ali Raza', 'ali@example.com', '0301-2345678', '2026-12-19', NULL);
INSERT INTO public.members VALUES (3, 'Sara Khan', 'sara@example.com', '0302-3456789', '2026-12-19', NULL);
INSERT INTO public.members VALUES (4, 'Hamza Tariq', 'hamza@example.com', '0303-4567890', '2026-12-19', NULL);
INSERT INTO public.members VALUES (5, 'Fatima Noor', 'fatima@example.com', '0304-5678901', '2026-12-19', NULL);
INSERT INTO public.members VALUES (6, 'Usman Ghani', 'usman@example.com', '0305-6789012', '2026-12-19', NULL);
INSERT INTO public.members VALUES (1, 'Ahsan Khawar', 'ahsan@example.com', '0300-1234567', '2026-12-19', NULL);
INSERT INTO public.members VALUES (11, 'ash', NULL, '11122322', '2026-12-20', 'ash123');


--
-- Data for Name: users; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.users VALUES (1, 'librarypro', 'scrypt:32768:8:1$uMVFJOGf3nYMg8W1$3a0029ca375f0c783d5f5e7c7b4f35111a43f5896e030d97413873d1902e1a59dbfcd68912e8e366c55a1d4943e112c5f0259b08a862df28ac02aebc8776ffc8', 'admin', NULL);
INSERT INTO public.users VALUES (2, 'ali', 'scrypt:32768:8:1$feiJCYihuQF35zCm$2d0fb95f8f702e23a5882a82f28370bfbcd23c96bb6182c58be0627840811fe24a81b13f681f29afd78050751a1b3c1ab8ec3f7955af4435bbe271dc4cb8ed94', 'reader', 2);
INSERT INTO public.users VALUES (4, 'ash123', 'scrypt:32768:8:1$Exy9dPKC5xN5tsl5$2cb99c4bfd4b360a50ec22416fbe166e7d2acc1a8f8cf7e0e98270be566c2145094002a0a5e06f42576fb0c6ff257615eff52377bf34f5213696f70ee9be93d2', 'reader', 11);


--
-- Name: books_book_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.books_book_id_seq', 23, true);


--
-- Name: issues_issue_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.issues_issue_id_seq', 11, true);


--
-- Name: members_member_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.members_member_id_seq', 11, true);


--
-- Name: users_user_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.users_user_id_seq', 4, true);


--
-- Name: books books_isbn_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.books
    ADD CONSTRAINT books_isbn_key UNIQUE (isbn);


--
-- Name: books books_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.books
    ADD CONSTRAINT books_pkey PRIMARY KEY (book_id);


--
-- Name: issues issues_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.issues
    ADD CONSTRAINT issues_pkey PRIMARY KEY (issue_id);


--
-- Name: members members_email_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.members
    ADD CONSTRAINT members_email_key UNIQUE (email);


--
-- Name: members members_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.members
    ADD CONSTRAINT members_pkey PRIMARY KEY (member_id);


--
-- Name: members members_student_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.members
    ADD CONSTRAINT members_student_id_key UNIQUE (student_id);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (user_id);


--
-- Name: users users_username_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_username_key UNIQUE (username);


--
-- Name: issues issues_book_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.issues
    ADD CONSTRAINT issues_book_id_fkey FOREIGN KEY (book_id) REFERENCES public.books(book_id) ON DELETE CASCADE;


--
-- Name: issues issues_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.issues
    ADD CONSTRAINT issues_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(member_id) ON DELETE CASCADE;


--
-- Name: users users_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.members(member_id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--

\unrestrict ULC4vE5FNJMMbVa1NfRNskNFKP1dxh5uucitFtsQkdrrNMFaYgcjxv4YEPl3285

