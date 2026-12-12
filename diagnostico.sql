-- Ejecutar como ADMIN en Database Actions. Solo lectura.
WITH esperados (esquema, esperadas) AS (
 SELECT 'MP_CFG', 2 FROM dual UNION ALL
 SELECT 'MP_SOL', 7 FROM dual UNION ALL
 SELECT 'MP_SEG', 5 FROM dual
)
SELECT e.esquema, NVL(u.account_status,'NO EXISTE') estado,
       COUNT(t.table_name) tablas, e.esperadas,
       LISTAGG(t.table_name, ', ') WITHIN GROUP (ORDER BY t.table_name) nombres
FROM esperados e
LEFT JOIN dba_users u ON u.username=e.esquema
LEFT JOIN dba_tables t ON t.owner=u.username
GROUP BY e.esquema,u.account_status,e.esperadas
ORDER BY e.esquema;
