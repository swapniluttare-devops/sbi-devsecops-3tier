const express = require('express');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const cors = require('cors');
const { Pool } = require('pg');

const app = express();
const PORT = process.env.PORT || 5000;

app.use(helmet());
app.use(cors());
app.use(express.json({ limit: '10kb' }));

const limiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 100,
  message: { error: 'Too many requests. Please try again later.' }
});
app.use('/api/', limiter);

// PostgreSQL Pool with RDS TLS support (Zero hardcoded secrets)
const pool = new Pool({
  host: process.env.DB_HOST || 'db',
  port: process.env.DB_PORT || 5432,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  database: process.env.DB_NAME,
  ssl: process.env.DB_SSL === 'true' ? { rejectUnauthorized: false } : false
});

app.get('/health', async (req, res) => {
  try {
    await pool.query('SELECT 1');
    res.status(200).json({ status: 'UP', tier: 'backend', db: 'connected' });
  } catch (err) {
    res.status(503).json({ status: 'DOWN', error: 'Database unreachable' });
  }
});

app.get('/api/dashboard', async (req, res) => {
  try {
    const accRes = await pool.query('SELECT * FROM accounts LIMIT 1');
    const txnRes = await pool.query(
      'SELECT * FROM transactions ORDER BY created_at DESC LIMIT 8'
    );
    res.json({ account: accRes.rows[0], transactions: txnRes.rows });
  } catch (err) {
    console.error(err.message);
    res.status(500).json({ error: 'Internal Server Error' });
  }
});

app.post('/api/transfer', async (req, res) => {
  const { recipient, amount } = req.body;
  const numAmount = parseFloat(amount);

  if (!recipient || isNaN(numAmount) || numAmount <= 0) {
    return res.status(400).json({ error: 'Invalid recipient or amount' });
  }

  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const accRes = await client.query(
      'SELECT account_number, balance FROM accounts LIMIT 1 FOR UPDATE'
    );
    const account = accRes.rows[0];

    if (parseFloat(account.balance) < numAmount) {
      await client.query('ROLLBACK');
      return res.status(400).json({ error: 'Insufficient balance' });
    }

    await client.query(
      'UPDATE accounts SET balance = balance - $1 WHERE account_number = $2',
      [numAmount, account.account_number]
    );
    await client.query(
      'INSERT INTO transactions (account_number, recipient, txn_type, amount) VALUES ($1, $2, $3, $4)',
      [account.account_number, recipient.trim(), 'DEBIT', numAmount]
    );

    await client.query('COMMIT');
    res.status(201).json({ message: 'Transfer successful' });
  } catch (err) {
    await client.query('ROLLBACK');
    console.error(err.message);
    res.status(500).json({ error: 'Transaction failed' });
  } finally {
    client.release();
  }
});

app.listen(PORT, () => console.log(`SBI Backend running securely on port ${PORT}`));
