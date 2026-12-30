BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL lock_timeout = '2s';
SET LOCAL statement_timeout = '30s';
SELECT json_build_object('database',current_database(),'version',current_setting('server_version'),'time',now(),'readonly',current_setting('transaction_read_only'));
SELECT json_build_object('table',c.oid::regclass::text,'columns',(SELECT json_agg(json_build_array(a.attname,format_type(a.atttypid,a.atttypmod),a.attnotnull,a.attidentity,pg_get_expr(d.adbin,d.adrelid),a.attgenerated) ORDER BY a.attnum) FROM pg_attribute a LEFT JOIN pg_attrdef d ON d.adrelid=a.attrelid AND d.adnum=a.attnum WHERE a.attrelid=c.oid AND a.attnum>0 AND NOT a.attisdropped),'constraints',(SELECT json_agg(json_build_array(conname,contype,pg_get_constraintdef(oid),convalidated) ORDER BY conname) FROM pg_constraint WHERE conrelid=c.oid),'indexes',(SELECT json_agg(json_build_array(pg_get_indexdef(indexrelid),indisvalid) ORDER BY indexrelid) FROM pg_index WHERE indrelid=c.oid),'rls',relrowsecurity) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE relkind IN ('r','p') AND nspname !~ '^(pg_|information_schema)' ORDER BY 1::text,c.relname;
SELECT format('SELECT json_build_object(''count_for'',%L,''rows'',count(*)) FROM %s',c.oid::regclass::text,c.oid::regclass) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE relkind IN ('r','p') AND nspname !~ '^(pg_|information_schema)'
\gexec
COMMIT;
