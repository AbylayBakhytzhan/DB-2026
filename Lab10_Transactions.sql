DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS accounts;

CREATE TABLE accounts (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    balance DECIMAL(10, 2) DEFAULT 0.00
);

CREATE TABLE products (
    id SERIAL PRIMARY KEY,
    shop VARCHAR(100) NOT NULL,
    product VARCHAR(100) NOT NULL,
    price DECIMAL(10, 2) NOT NULL
);

INSERT INTO accounts (name, balance) VALUES
    ('Alice', 1000.00),
    ('Bob', 500.00),
    ('Wally', 750.00);

INSERT INTO products (shop, product, price) VALUES
    ('Joe''s Shop', 'Coke', 2.50),
    ('Joe''s Shop', 'Pepsi', 3.00);

-- TASK 1
BEGIN;
UPDATE accounts SET balance = balance - 100.00 WHERE name = 'Alice';
UPDATE accounts SET balance = balance + 100.00 WHERE name = 'Bob';
COMMIT;
SELECT name, balance FROM accounts WHERE name IN ('Alice', 'Bob') ORDER BY name;

-- TASK 2
BEGIN;
UPDATE accounts SET balance = balance - 500.00 WHERE name = 'Alice';
SELECT * FROM accounts WHERE name = 'Alice';
ROLLBACK;
SELECT * FROM accounts WHERE name = 'Alice';

-- TASK 3
BEGIN;
UPDATE accounts SET balance = balance - 100.00 WHERE name = 'Alice';
SAVEPOINT my_savepoint;
UPDATE accounts SET balance = balance + 100.00 WHERE name = 'Bob';
ROLLBACK TO my_savepoint;
UPDATE accounts SET balance = balance + 100.00 WHERE name = 'Wally';
COMMIT;
SELECT name, balance FROM accounts ORDER BY id;

-- TASK 4A: READ COMMITTED
-- Terminal 1:
-- BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
-- SELECT * FROM products WHERE shop = 'Joe''s Shop';
-- Terminal 2:
-- BEGIN;
-- DELETE FROM products WHERE shop = 'Joe''s Shop';
-- INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Fanta', 3.50);
-- COMMIT;
-- Terminal 1:
-- SELECT * FROM products WHERE shop = 'Joe''s Shop';
-- COMMIT;

-- TASK 4B: SERIALIZABLE
-- Repeat Task 4A, but start Terminal 1 with:
-- BEGIN TRANSACTION ISOLATION LEVEL SERIALIZABLE;
-- Terminal 1 continues to see its original snapshot.

-- TASK 5: REPEATABLE READ
-- Terminal 1:
-- BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
-- SELECT MAX(price), MIN(price) FROM products WHERE shop = 'Joe''s Shop';
-- Terminal 2:
-- BEGIN;
-- INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Sprite', 4.00);
-- COMMIT;
-- Terminal 1:
-- SELECT MAX(price), MIN(price) FROM products WHERE shop = 'Joe''s Shop';
-- COMMIT;

-- TASK 6: READ UNCOMMITTED
-- Terminal 1:
-- BEGIN TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
-- SELECT * FROM products WHERE shop = 'Joe''s Shop';
-- Terminal 2:
-- BEGIN;
-- UPDATE products SET price = 99.99 WHERE product = 'Fanta';
-- ROLLBACK;
-- Terminal 1:
-- SELECT * FROM products WHERE shop = 'Joe''s Shop';
-- COMMIT;

-- INDEPENDENT EXERCISE 1
BEGIN;
DO $$
DECLARE
    bob_balance DECIMAL(10, 2);
BEGIN
    SELECT balance INTO bob_balance
    FROM accounts WHERE name = 'Bob' FOR UPDATE;

    IF bob_balance IS NULL OR bob_balance < 200.00 THEN
        RAISE EXCEPTION 'Insufficient funds in Bob account';
    END IF;

    UPDATE accounts SET balance = balance - 200.00 WHERE name = 'Bob';
    UPDATE accounts SET balance = balance + 200.00 WHERE name = 'Wally';
END;
$$;
COMMIT;
SELECT name, balance FROM accounts WHERE name IN ('Bob', 'Wally') ORDER BY name;

-- INDEPENDENT EXERCISE 2
BEGIN;
INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Juice', 2.75);
SAVEPOINT first_savepoint;
UPDATE products SET price = 4.25 WHERE shop = 'Joe''s Shop' AND product = 'Juice';
SAVEPOINT second_savepoint;
DELETE FROM products WHERE shop = 'Joe''s Shop' AND product = 'Juice';
ROLLBACK TO first_savepoint;
COMMIT;
SELECT * FROM products ORDER BY id;

-- INDEPENDENT EXERCISE 3
-- Run in two separate sessions:
-- SESSION 1:
-- BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
-- SELECT balance FROM accounts WHERE name = 'Wally' FOR UPDATE;
-- UPDATE accounts SET balance = balance - 600 WHERE name = 'Wally' AND balance >= 600;
-- COMMIT;
-- SESSION 2:
-- BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
-- SELECT balance FROM accounts WHERE name = 'Wally' FOR UPDATE;
-- UPDATE accounts SET balance = balance - 600 WHERE name = 'Wally' AND balance >= 600;
-- COMMIT;
-- The second withdrawal waits for the row lock; the balance condition prevents overdrawing.
-- SERIALIZABLE may abort one transaction with a serialization error, which must be retried.

-- INDEPENDENT EXERCISE 4
DROP TABLE IF EXISTS sells;
CREATE TABLE sells (
    shop VARCHAR(100) NOT NULL,
    product VARCHAR(100) NOT NULL,
    price DECIMAL(10, 2) NOT NULL
);
INSERT INTO sells VALUES ('Shop', 'A', 2.00), ('Shop', 'B', 8.00);
SELECT MAX(price) FROM sells WHERE shop = 'Shop';
SELECT MIN(price) FROM sells WHERE shop = 'Shop';
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT MAX(price) FROM sells WHERE shop = 'Shop';
SELECT MIN(price) FROM sells WHERE shop = 'Shop';
COMMIT;

-- SELF-ASSESSMENT
-- 1. Atomicity: all operations succeed or none do. Consistency: constraints remain valid.
--    Isolation: concurrent transactions do not interfere improperly. Durability: committed changes persist.
-- 2. COMMIT saves changes; ROLLBACK undoes uncommitted changes.
-- 3. SAVEPOINT undoes part of a transaction while preserving earlier changes.
-- 4. READ UNCOMMITTED permits dirty reads in the SQL standard; PostgreSQL treats it as READ COMMITTED.
--    READ COMMITTED sees committed data at each statement. REPEATABLE READ keeps a stable snapshot.
--    SERIALIZABLE provides the strongest isolation and may abort transactions that must be retried.
-- 5. A dirty read is reading another transaction's uncommitted data. PostgreSQL does not allow it.
-- 6. A non-repeatable read occurs when a later read returns a different value for the same row.
-- 7. A phantom read occurs when a repeated query returns new or missing rows. PostgreSQL REPEATABLE READ
--    prevents phantom visibility; SERIALIZABLE also prevents serialization anomalies.
-- 8. READ COMMITTED offers greater concurrency and fewer retries than SERIALIZABLE.
-- 9. Transactions preserve consistency by grouping changes and controlling concurrent access.
-- 10. Uncommitted changes are rolled back after a database crash.
