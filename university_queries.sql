USE WAREHOUSE COMPUTE_WH;

CREATE DATABASE IF NOT EXISTS UNIVERSITY_DW;
USE DATABASE UNIVERSITY_DW;

CREATE SCHEMA IF NOT EXISTS UNIVERSITY_SCHEMA;
USE SCHEMA UNIVERSITY_SCHEMA;

CREATE OR REPLACE FILE FORMAT university_csv_format
TYPE = 'CSV'
FIELD_OPTIONALLY_ENCLOSED_BY = '"'
SKIP_HEADER = 1;

CREATE OR REPLACE STAGE university_stage
FILE_FORMAT = university_csv_format;

LIST @university_stage;
 CREATE OR REPLACE TABLE dim_student (
    student_id STRING PRIMARY KEY,
    student_name STRING,
    gender STRING,
    department STRING,
    student_metadata VARIANT
);

CREATE OR REPLACE TABLE dim_course (
    course_id STRING PRIMARY KEY,
    course_name STRING,
    credits INT
);

CREATE OR REPLACE TABLE dim_date (
    date_id STRING PRIMARY KEY,
    year INT,
    semester STRING
);

CREATE OR REPLACE TABLE fact_performance (
    student_id STRING,
    course_id STRING,
    date_id STRING,
    marks INT,
    grade STRING
);
COPY INTO dim_student (student_id, student_name, gender, department)
FROM @university_stage/students_unique_ids.csv
FILE_FORMAT = (TYPE = CSV SKIP_HEADER = 1);

COPY INTO dim_course
FROM @university_stage/courses.csv;

COPY INTO dim_date
FROM @university_stage/date.csv;

COPY INTO fact_performance
FROM @university_stage/performance.csv;

SELECT * FROM dim_student;
SELECT * FROM fact_performance;

WITH avg_student AS (
    SELECT student_id, AVG(marks) AS avg_marks
    FROM fact_performance
    GROUP BY student_id
)
SELECT * FROM avg_student;

SELECT 
    student_id,
    course_id,
    marks,
    RANK() OVER (PARTITION BY course_id ORDER BY marks DESC) AS course_rank
FROM fact_performance;

ALTER TABLE fact_performance
CLUSTER BY (course_id, student_id);
SELECT SYSTEM$CLUSTERING_INFORMATION('fact_performance');

SELECT * FROM fact_performance
AT (OFFSET => -60*5);

UPDATE dim_student
SET student_metadata = PARSE_JSON('{"hobby":"Cricket","city":"Delhi"}')
WHERE student_id = 'STU-CE6265';

SELECT student_metadata:hobby FROM dim_student;

CREATE ROLE analyst_role;

GRANT USAGE ON DATABASE UNIVERSITY_DW TO ROLE analyst_role;
GRANT USAGE ON SCHEMA UNIVERSITY_SCHEMA TO ROLE analyst_role;
GRANT SELECT ON ALL TABLES IN SCHEMA UNIVERSITY_SCHEMA TO ROLE analyst_role;

CREATE OR REPLACE MASKING POLICY mask_marks
AS (val INT) RETURNS INT ->
CASE
    WHEN CURRENT_ROLE() = 'ANALYST_ROLE' THEN val
    ELSE NULL
END;

ALTER TABLE fact_performance
MODIFY COLUMN marks
SET MASKING POLICY mask_marks;

CREATE OR REPLACE TABLE COURSE_AVERAGE (
    COURSE_ID STRING,
    MARKS FLOAT
);

SELECT *
FROM fact_performance
WHERE course_id = 'ECE230';
SELECT * FROM TABLE(INFORMATION_SCHEMA.QUERY_HISTORY())
ORDER BY START_TIME DESC;