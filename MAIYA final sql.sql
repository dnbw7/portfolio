CREATE DATABASE Customers_transactions; 
USE customers_transactions;
SET SQL_SAFE_UPDATES = 0;
UPDATE customers SET Gender = NULL WHERE Gender ='';
UPDATE customers SET Age = NULL WHERE Age ='';
ALTER TABLE customers MODIFY AGE INT NULL;


CREATE TABLE Transactions (
    date_new DATE,
    Id_check INT,
    ID_client INT,
    Count_products DECIMAL(10,3),
    Sum_payment DECIMAL(10,2)
);


SELECT * FROM transactions;
SELECT * FROM customers;


LOAD DATA INFILE "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\transactions.csv"
INTO TABLE Transactions 
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

SHOW VARIABLES LIKE 'secure_file_priv';




USE customers_transactions;
SELECT * FROM transactions;
SELECT * FROM customers;


# 1. Клиенты с непрерывной историей за год

# проверяю строки; несколько ли строк за один чек
SELECT 
    Id_check,
    COUNT(*) AS rows_per_check
FROM transactions
GROUP BY Id_check
HAVING COUNT(*) > 1
LIMIT 20;

# 1
SELECT 
    ID_client,
    ROUND(SUM(Sum_payment) / COUNT(DISTINCT Id_check), 2) AS avg_check,
    ROUND(SUM(Sum_payment) / 12, 2) AS avg_monthly_payment,
    COUNT(DISTINCT Id_check) AS total_operations
FROM transactions
WHERE date_new >= '2015-06-01'
  AND date_new < '2016-06-01'
GROUP BY ID_client
HAVING COUNT(DISTINCT DATE_FORMAT(date_new, '%Y-%m')) = 12;

#2a-2d
WITH checks AS (
    SELECT
        DATE_FORMAT(date_new, '%Y-%m') AS month_,
        Id_check,
        ID_client,
        SUM(Sum_payment) AS check_sum
    FROM transactions
    WHERE date_new >= '2015-06-01'
      AND date_new < '2016-06-01'
    GROUP BY DATE_FORMAT(date_new, '%Y-%m'), Id_check, ID_client
),
monthly_stats AS (
    SELECT
        month_,
        ROUND(AVG(check_sum), 2) AS avg_check_month,
        COUNT(DISTINCT Id_check) AS operations_cnt,
        COUNT(DISTINCT ID_client) AS active_clients,
        SUM(check_sum) AS month_sum
    FROM checks
    GROUP BY month_
),
year_stats AS (
    SELECT
        COUNT(DISTINCT Id_check) AS total_operations_year,
        SUM(check_sum) AS total_sum_year
    FROM checks
)
SELECT
    m.month_,
    m.avg_check_month,
    m.operations_cnt,
    m.active_clients,
    ROUND(m.operations_cnt * 100.0 / y.total_operations_year, 2) AS pct_operations_of_year,
    ROUND(m.month_sum * 100.0 / y.total_sum_year, 2) AS pct_sum_of_year
FROM monthly_stats m
CROSS JOIN year_stats y
ORDER BY m.month_;


#2e
WITH base AS (
    SELECT
        DATE_FORMAT(t.date_new, '%Y-%m') AS month_,
        CASE
            WHEN c.Gender IS NULL OR TRIM(c.Gender) = '' THEN 'NA'
            WHEN UPPER(TRIM(c.Gender)) = 'M' THEN 'M'
            WHEN UPPER(TRIM(c.Gender)) = 'F' THEN 'F'
            ELSE 'NA'
        END AS gender_group,
        t.ID_client,
        t.Id_check,
        t.Sum_payment
    FROM transactions t
    LEFT JOIN customers c
        ON t.ID_client = c.Id_client
    WHERE t.date_new >= '2015-06-01'
      AND t.date_new < '2016-06-01'
),
gender_month AS (
    SELECT
        month_,
        gender_group,
        COUNT(DISTINCT ID_client) AS clients_cnt,
        COUNT(DISTINCT Id_check) AS operations_cnt,
        SUM(Sum_payment) AS amount_sum
    FROM base
    GROUP BY month_, gender_group
),
month_totals AS (
    SELECT
        month_,
        COUNT(DISTINCT ID_client) AS total_clients,
        SUM(Sum_payment) AS total_amount
    FROM base
    GROUP BY month_
)
SELECT
    g.month_,
    g.gender_group,
    g.clients_cnt,
    ROUND(g.clients_cnt * 100.0 / m.total_clients, 2) AS pct_clients,
    g.operations_cnt,
    ROUND(g.amount_sum, 2) AS amount_sum,
    ROUND(g.amount_sum * 100.0 / m.total_amount, 2) AS pct_amount
FROM gender_month g
JOIN month_totals m
    ON g.month_ = m.month_
ORDER BY g.month_, g.gender_group;


#3 на весь период
WITH age_base AS (
    SELECT
        t.ID_client,
        t.Id_check,
        t.Sum_payment,
        CASE
            WHEN c.AGE IS NULL THEN 'NA'
            ELSE CONCAT(FLOOR(c.AGE / 10) * 10, '-', FLOOR(c.AGE / 10) * 10 + 9)
        END AS age_group
    FROM transactions t
    LEFT JOIN customers c
        ON t.ID_client = c.Id_client
    WHERE t.date_new >= '2015-06-01'
      AND t.date_new < '2016-06-01'
)
SELECT
    age_group,
    ROUND(SUM(Sum_payment), 2) AS total_sum,
    COUNT(DISTINCT Id_check) AS total_operations,
    ROUND(SUM(Sum_payment) / COUNT(DISTINCT Id_check), 2) AS avg_check
FROM age_base
GROUP BY age_group
ORDER BY
    CASE
        WHEN age_group = 'NA' THEN 999
        ELSE CAST(SUBSTRING_INDEX(age_group, '-', 1) AS UNSIGNED)
    END;

# 3 квартально
WITH age_base AS (
    SELECT
        CONCAT(YEAR(t.date_new), '-Q', QUARTER(t.date_new)) AS quarter_,
        t.ID_client,
        t.Id_check,
        t.Sum_payment,
        CASE
            WHEN c.AGE IS NULL THEN 'NA'
            ELSE CONCAT(FLOOR(c.AGE / 10) * 10, '-', FLOOR(c.AGE / 10) * 10 + 9)
        END AS age_group
    FROM transactions t
    LEFT JOIN customers c
        ON t.ID_client = c.Id_client
    WHERE t.date_new >= '2015-06-01'
      AND t.date_new < '2016-06-01'
),
group_stats AS (
    SELECT
        quarter_,
        age_group,
        ROUND(SUM(Sum_payment), 2) AS total_sum,
        COUNT(DISTINCT Id_check) AS total_operations,
        ROUND(SUM(Sum_payment) / COUNT(DISTINCT Id_check), 2) AS avg_check
    FROM age_base
    GROUP BY quarter_, age_group
),
quarter_totals AS (
    SELECT
        quarter_,
        ROUND(SUM(Sum_payment), 2) AS quarter_sum,
        COUNT(DISTINCT Id_check) AS quarter_operations
    FROM age_base
    GROUP BY quarter_
)
SELECT
    g.quarter_,
    g.age_group,
    g.total_sum,
    g.total_operations,
    g.avg_check,
    ROUND(g.total_sum * 100.0 / q.quarter_sum, 2) AS pct_sum_in_quarter,
    ROUND(g.total_operations * 100.0 / q.quarter_operations, 2) AS pct_operations_in_quarter
FROM group_stats g
JOIN quarter_totals q
    ON g.quarter_ = q.quarter_
ORDER BY
    g.quarter_,
    CASE
        WHEN g.age_group = 'NA' THEN 999
        ELSE CAST(SUBSTRING_INDEX(g.age_group, '-', 1) AS UNSIGNED)
    END;

#проверка
SELECT COUNT(*)
FROM customers
WHERE AGE IS NULL;

SELECT
    CASE
        WHEN AGE IS NULL THEN 'NA'
        ELSE CONCAT(FLOOR(AGE / 10) * 10, '-', FLOOR(AGE / 10) * 10 + 9)
    END AS age_group,
    COUNT(*) AS clients_cnt
FROM customers
GROUP BY age_group
ORDER BY
    CASE
        WHEN age_group = 'NA' THEN 999
        ELSE CAST(SUBSTRING_INDEX(age_group, '-', 1) AS UNSIGNED)
    END;

