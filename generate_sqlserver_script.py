import sqlite3

conn = sqlite3.connect("sampleinsure_malaysia.db")
conn.row_factory = sqlite3.Row
cur = conn.cursor()

OUT = "sampleinsure_malaysia_sqlserver.sql"

schema = """
-- =========================================================
-- SampleInsure Malaysia — SQL Server (T-SQL) version
-- Fully fictional insurer, products, customers, premiums, claims.
-- Compatible with SQL Server 2016+, Azure SQL Database,
-- Azure Data Studio, and SSMS.
-- =========================================================

IF DB_ID('SampleInsureMalaysia') IS NULL
BEGIN
    CREATE DATABASE SampleInsureMalaysia;
END
GO

USE SampleInsureMalaysia;
GO

-- Drop tables if they exist (in FK-safe order)
IF OBJECT_ID('dbo.claims', 'U') IS NOT NULL DROP TABLE dbo.claims;
IF OBJECT_ID('dbo.premiums_paid', 'U') IS NOT NULL DROP TABLE dbo.premiums_paid;
IF OBJECT_ID('dbo.policies', 'U') IS NOT NULL DROP TABLE dbo.policies;
IF OBJECT_ID('dbo.customers', 'U') IS NOT NULL DROP TABLE dbo.customers;
IF OBJECT_ID('dbo.agents', 'U') IS NOT NULL DROP TABLE dbo.agents;
IF OBJECT_ID('dbo.branches', 'U') IS NOT NULL DROP TABLE dbo.branches;
IF OBJECT_ID('dbo.products', 'U') IS NOT NULL DROP TABLE dbo.products;
GO

CREATE TABLE dbo.branches (
    branch_id   INT IDENTITY(1,1) PRIMARY KEY,
    branch_name NVARCHAR(100) NOT NULL,
    state       NVARCHAR(50)  NOT NULL
);

CREATE TABLE dbo.products (
    product_id          INT IDENTITY(1,1) PRIMARY KEY,
    product_code        NVARCHAR(30)  NOT NULL,
    product_name        NVARCHAR(100) NOT NULL,
    product_category    NVARCHAR(50)  NOT NULL,
    base_annual_premium DECIMAL(10,2) NOT NULL
);

CREATE TABLE dbo.agents (
    agent_id   INT IDENTITY(1,1) PRIMARY KEY,
    agent_name NVARCHAR(100) NOT NULL,
    branch_id  INT NOT NULL,
    join_date  DATE NOT NULL,
    CONSTRAINT FK_agents_branch FOREIGN KEY (branch_id) REFERENCES dbo.branches(branch_id)
);

CREATE TABLE dbo.customers (
    customer_id   INT IDENTITY(1,1) PRIMARY KEY,
    customer_name NVARCHAR(100) NOT NULL,
    ic_number     NVARCHAR(20)  NOT NULL,
    date_of_birth DATE NOT NULL,
    state         NVARCHAR(50)  NOT NULL,
    occupation    NVARCHAR(50)  NOT NULL,
    signup_date   DATE NOT NULL
);

CREATE TABLE dbo.policies (
    policy_id          INT IDENTITY(1,1) PRIMARY KEY,
    policy_number      NVARCHAR(40) NOT NULL UNIQUE,
    customer_id        INT NOT NULL,
    product_id         INT NOT NULL,
    agent_id           INT NOT NULL,
    branch_id          INT NOT NULL,
    start_date         DATE NOT NULL,
    payment_frequency  NVARCHAR(20) NOT NULL,
    annual_premium     DECIMAL(10,2) NOT NULL,
    sum_assured        DECIMAL(12,2) NOT NULL,
    status             NVARCHAR(20) NOT NULL,
    CONSTRAINT FK_policies_customer FOREIGN KEY (customer_id) REFERENCES dbo.customers(customer_id),
    CONSTRAINT FK_policies_product  FOREIGN KEY (product_id)  REFERENCES dbo.products(product_id),
    CONSTRAINT FK_policies_agent    FOREIGN KEY (agent_id)    REFERENCES dbo.agents(agent_id),
    CONSTRAINT FK_policies_branch   FOREIGN KEY (branch_id)   REFERENCES dbo.branches(branch_id)
);

CREATE TABLE dbo.premiums_paid (
    payment_id     INT IDENTITY(1,1) PRIMARY KEY,
    policy_id      INT NOT NULL,
    due_date       DATE NOT NULL,
    payment_date   DATE NULL,
    amount_due     DECIMAL(10,2) NOT NULL,
    amount_paid    DECIMAL(10,2) NULL,
    payment_method NVARCHAR(30) NULL,
    CONSTRAINT FK_premiums_policy FOREIGN KEY (policy_id) REFERENCES dbo.policies(policy_id)
);

CREATE TABLE dbo.claims (
    claim_id         INT IDENTITY(1,1) PRIMARY KEY,
    policy_id        INT NOT NULL,
    claim_date       DATE NOT NULL,
    claim_type       NVARCHAR(30) NOT NULL,
    claim_amount     DECIMAL(12,2) NOT NULL,
    approved_amount  DECIMAL(12,2) NULL,
    claim_status     NVARCHAR(20) NOT NULL,
    processing_days  INT NULL,
    CONSTRAINT FK_claims_policy FOREIGN KEY (policy_id) REFERENCES dbo.policies(policy_id)
);
GO

"""

def esc(v):
    if v is None:
        return "NULL"
    if isinstance(v, (int,)):
        return str(v)
    if isinstance(v, float):
        return repr(v)
    s = str(v).replace("'", "''")
    return f"'{s}'"

def dump_table(table, columns, identity=True):
    cur.execute(f"SELECT {', '.join(columns)} FROM {table} ORDER BY 1")
    rows = cur.fetchall()
    lines = []
    if identity:
        lines.append(f"SET IDENTITY_INSERT dbo.{table} ON;")
    col_list = ", ".join(columns)
    batch = []
    for i, r in enumerate(rows, 1):
        vals = ", ".join(esc(r[c]) for c in columns)
        batch.append(f"({vals})")
        # batch insert 500 rows at a time (SQL Server row-constructor limit is 1000)
        if i % 500 == 0 or i == len(rows):
            lines.append(f"INSERT INTO dbo.{table} ({col_list}) VALUES")
            lines.append(",\n".join(batch) + ";")
            batch = []
    if identity:
        lines.append(f"SET IDENTITY_INSERT dbo.{table} OFF;")
    lines.append("GO\n")
    return "\n".join(lines)

with open(OUT, "w", encoding="utf-8") as f:
    f.write(schema)

    f.write("-- ===== branches =====\n")
    f.write(dump_table("branches", ["branch_id", "branch_name", "state"]))

    f.write("-- ===== products =====\n")
    f.write(dump_table("products", ["product_id", "product_code", "product_name", "product_category", "base_annual_premium"]))

    f.write("-- ===== agents =====\n")
    f.write(dump_table("agents", ["agent_id", "agent_name", "branch_id", "join_date"]))

    f.write("-- ===== customers =====\n")
    f.write(dump_table("customers", ["customer_id", "customer_name", "ic_number", "date_of_birth", "state", "occupation", "signup_date"]))

    f.write("-- ===== policies =====\n")
    f.write(dump_table("policies", ["policy_id", "policy_number", "customer_id", "product_id", "agent_id", "branch_id",
                                     "start_date", "payment_frequency", "annual_premium", "sum_assured", "status"]))

    f.write("-- ===== premiums_paid =====\n")
    f.write(dump_table("premiums_paid", ["payment_id", "policy_id", "due_date", "payment_date", "amount_due", "amount_paid", "payment_method"]))

    f.write("-- ===== claims =====\n")
    f.write(dump_table("claims", ["claim_id", "policy_id", "claim_date", "claim_type", "claim_amount", "approved_amount", "claim_status", "processing_days"]))

print("Written:", OUT)

# sanity counts
for tbl in ["branches","products","agents","customers","policies","premiums_paid","claims"]:
    cur.execute(f"SELECT COUNT(*) FROM {tbl}")
    print(tbl, cur.fetchone()[0])

conn.close()
