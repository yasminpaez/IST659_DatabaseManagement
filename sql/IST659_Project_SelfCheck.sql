/********************************************************************************************
   IST659_Project_SelfCheck.sql
   Prepared by Kelvin King. Created November 25, 2026.

   A read-only check of your team project database. It looks at your tables, data and
   objects, and changes nothing.

   Before you run it, make two edits:
     1. On the USE line below, type your project database's name.
     2. Under CHECK 7, type each view and procedure your shell names, one per line.
   Then press Ctrl+A, and Ctrl+Shift+E. You get seven results, one per check.
********************************************************************************************/

USE your_project_database;          -- type your project database's name here
GO

/* ---- CHECK 1: which database you are checking ------------------------------------------ */
SELECT 'CHECK 1: database' AS check_name,
       DB_NAME()           AS database_name,
       CASE
           WHEN DB_NAME() IN ('master', 'tempdb', 'model', 'msdb')
               THEN 'STOP: this is a system database. Type your project database on the USE line.'
           WHEN DB_NAME() IN ('ist659_careercompass', 'ist659_tutormatch', 'ist659_library',
                              'ist659_crewscheduler', 'ist659_portfoliotracker', 'ist659_notam')
               THEN 'LOOK: this name matches a class exercise database. Make sure your Up script creates every table you use.'
           ELSE 'OK'
       END AS result;
GO

/* ---- CHECK 2: every table, with its row count -------------------------------------------- */
SELECT 'CHECK 2: tables'   AS check_name,
       s.name              AS schema_name,
       t.name              AS table_name,
       SUM(p.rows)         AS row_count,
       CASE WHEN SUM(p.rows) = 0 THEN 'EMPTY: load data into it, or drop it' ELSE '' END AS result
FROM   sys.tables     AS t
JOIN   sys.schemas    AS s ON s.schema_id = t.schema_id
JOIN   sys.partitions AS p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
WHERE  t.is_ms_shipped = 0
GROUP  BY s.name, t.name
ORDER  BY row_count DESC, t.name;
GO

/* ---- CHECK 3: your largest table, against the 200-row minimum -------------------------- */
/*      The minimum applies to your largest transactional table. If an audit or lookup table
        tops this list, check the next one down in CHECK 2.                                  */
SELECT TOP (1)
       'CHECK 3: largest table' AS check_name,
       t.name                   AS table_name,
       SUM(p.rows)              AS row_count,
       CASE WHEN SUM(p.rows) >= 200 THEN 'OK: 200 rows or more'
            ELSE 'SHORT: your largest transactional table needs at least 200 rows' END AS result
FROM   sys.tables     AS t
JOIN   sys.partitions AS p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
WHERE  t.is_ms_shipped = 0
GROUP  BY t.name
ORDER  BY SUM(p.rows) DESC;
GO

/* ---- CHECK 4: keys: tables with no primary key, and every foreign key -------------------- */
SELECT 'CHECK 4: keys'                       AS check_name,
       t.name                                AS table_name,
       'NO PRIMARY KEY: every table needs one' AS result
FROM   sys.tables AS t
WHERE  t.is_ms_shipped = 0
  AND  NOT EXISTS (SELECT 1 FROM sys.key_constraints AS k
                   WHERE k.parent_object_id = t.object_id AND k.type = 'PK')
UNION ALL
SELECT 'CHECK 4: keys',
       OBJECT_NAME(fk.parent_object_id),
       'foreign key ' + fk.name + ' points to ' + OBJECT_NAME(fk.referenced_object_id)
FROM   sys.foreign_keys AS fk
ORDER  BY table_name, result;
GO

/* ---- CHECK 5: your views, procedures, functions and triggers ----------------------------- */
SELECT 'CHECK 5: objects'                          AS check_name,
       o.type_desc                                 AS object_type,
       SCHEMA_NAME(o.schema_id) + '.' + o.name     AS object_name,
       CASE WHEN o.type = 'TR' THEN OBJECT_NAME(o.parent_object_id) ELSE '' END AS trigger_on_table,
       o.modify_date                               AS last_changed
FROM   sys.objects AS o
WHERE  o.type IN ('V', 'P', 'FN', 'IF', 'TF', 'TR')
  AND  o.is_ms_shipped = 0
ORDER  BY o.type_desc, o.name;
GO

/* ---- CHECK 6: objects that name a table or column your database does not have ------------- */
/*      Each object is checked in turn. An object that refers to a missing table or column,
        for example one copied from a class exercise, is listed with SQL Server's message.  */
DECLARE @problems TABLE (object_name NVARCHAR(300), object_type NVARCHAR(60), problem NVARCHAR(4000));
DECLARE @name NVARCHAR(300), @type NVARCHAR(60), @n INT;

DECLARE objs CURSOR LOCAL FAST_FORWARD FOR
    SELECT QUOTENAME(SCHEMA_NAME(o.schema_id)) + '.' + QUOTENAME(o.name), o.type_desc
    FROM   sys.objects AS o
    WHERE  o.type IN ('V', 'P', 'FN', 'IF', 'TF', 'TR')
      AND  o.is_ms_shipped = 0;

OPEN objs;
FETCH NEXT FROM objs INTO @name, @type;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        SELECT @n = COUNT(*) FROM sys.dm_sql_referenced_entities(@name, 'OBJECT');
    END TRY
    BEGIN CATCH
        INSERT INTO @problems (object_name, object_type, problem)
        VALUES (@name, @type, ERROR_MESSAGE());
    END CATCH;
    FETCH NEXT FROM objs INTO @name, @type;
END;
CLOSE objs;
DEALLOCATE objs;

-- names an object refers to that do not exist in this database
INSERT INTO @problems (object_name, object_type, problem)
SELECT DISTINCT
       QUOTENAME(OBJECT_SCHEMA_NAME(d.referencing_id)) + '.' + QUOTENAME(OBJECT_NAME(d.referencing_id)),
       o.type_desc,
       'refers to ' + ISNULL(d.referenced_schema_name + '.', '') + d.referenced_entity_name
           + ', which does not exist in this database'
FROM   sys.sql_expression_dependencies AS d
JOIN   sys.objects AS o ON o.object_id = d.referencing_id
WHERE  d.referenced_id IS NULL
  AND  d.referenced_database_name IS NULL
  AND  d.referenced_server_name IS NULL
  AND  d.referenced_entity_name NOT LIKE '#%'
  AND  OBJECT_ID(ISNULL(d.referenced_schema_name, 'dbo') + '.' + d.referenced_entity_name) IS NULL
  AND  TYPE_ID(d.referenced_entity_name) IS NULL;

SELECT 'CHECK 6: broken references' AS check_name, object_name, object_type, problem
FROM   @problems
UNION ALL
SELECT 'CHECK 6: broken references', '', '', 'OK: every object refers only to tables and columns that exist'
WHERE  NOT EXISTS (SELECT 1 FROM @problems)
ORDER  BY object_name;
GO

/* ---- CHECK 7: every name in your shell's data contracts exists in this database ---------- */
/*      In your shell's HTML file, find each data-view and data-proc value, and type one per
        line between the quotes below. Leave unused lines empty. Add lines if you need more. */
SELECT 'CHECK 7: shell names' AS check_name,
       c.name_in_shell,
       CASE WHEN OBJECT_ID(c.name_in_shell) IS NULL
                THEN 'MISSING: no view or procedure with this name in this database'
            ELSE 'OK' END     AS result
FROM  (VALUES
        (''),
        (''),
        (''),
        (''),
        (''),
        (''),
        (''),
        (''),
        (''),
        (''),
        (''),
        ('')
      ) AS c (name_in_shell)
WHERE  LTRIM(RTRIM(c.name_in_shell)) <> ''
ORDER  BY result, c.name_in_shell;
GO

/*  What a "good" or "passed" project looks like: CHECK 1 says OK, CHECK 3 says OK, CHECK 4 lists no table without a
    primary key, CHECK 6 says OK, and every line in CHECK 7 says OK.                          */
