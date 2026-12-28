CREATE TABLE IF NOT EXISTS accounts (
    id SERIAL PRIMARY KEY,
    account_number VARCHAR(20) UNIQUE NOT NULL,
    holder_name VARCHAR(100) NOT NULL,
    account_type VARCHAR(30) NOT NULL,
    balance NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    ifsc_code VARCHAR(15) NOT NULL DEFAULT 'SBIN0001771'
);

CREATE TABLE IF NOT EXISTS transactions (
    id SERIAL PRIMARY KEY,
    account_number VARCHAR(20) NOT NULL,
    recipient VARCHAR(100) NOT NULL,
    txn_type VARCHAR(10) CHECK (txn_type IN ('CREDIT', 'DEBIT')),
    amount NUMERIC(12, 2) NOT NULL,
    status VARCHAR(20) DEFAULT 'SUCCESS',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO accounts (account_number, holder_name, account_type, balance)
VALUES ('30984512771', 'Swapnil Uttare', 'Savings Plus', 148500.00)
ON CONFLICT (account_number) DO NOTHING;

INSERT INTO transactions (account_number, recipient, txn_type, amount)
VALUES 
    ('30984512771', 'AWS Cloud Services', 'DEBIT', 2450.00),
    ('30984512771', 'Salary Credit - Tech Corp', 'CREDIT', 85000.00),
    ('30984512771', 'UPI / Swiggy Instamart', 'DEBIT', 640.00),
    ('30984512771', 'SIP - SBI Bluechip Fund', 'DEBIT', 5000.00);
